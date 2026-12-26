-- SmartDoorLock 2-Compartment Smart Locker — Initial Schema, Triggers & Strict RLS
-- Run in Supabase SQL Editor or via `supabase db push`

create extension if not exists pgcrypto;

-- ----------------------------------------------------------------------------
-- 1. Tables & Indexes
-- ----------------------------------------------------------------------------

create table if not exists public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  email text not null,
  display_name text not null default '',
  role text not null default 'user' check (role in ('user', 'owner', 'admin')),
  assigned_locker_id smallint null check (assigned_locker_id in (1, 2)),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists profiles_role_idx
  on public.profiles (role);

create index if not exists profiles_assigned_locker_idx
  on public.profiles (assigned_locker_id)
  where assigned_locker_id is not null;

create table if not exists public.devices (
  device_id text primary key,
  secret_hash text not null,
  fw_version text null,
  rssi smallint null,
  last_seen_at timestamptz null,
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

create table if not exists public.lockers (
  id smallint primary key check (id in (1, 2)),
  device_id text not null references public.devices (device_id) on delete cascade,
  label text not null,
  status text not null default 'open' check (status in ('locked', 'open', 'unlocked_wait_open', 'tamper')),
  lockout_remaining_sec integer not null default 0 check (lockout_remaining_sec >= 0),
  updated_at timestamptz not null default now()
);

create index if not exists lockers_device_id_idx
  on public.lockers (device_id);

-- Active 4-digit OTP table separated under strict owner/admin RLS.
-- Trade-off: allows authenticated assigned owners/admins to view & copy the active OTP
-- inside the app while rows are deleted immediately on unlock or tamper.
create table if not exists public.locker_otps (
  locker_id smallint primary key references public.lockers (id) on delete cascade,
  otp_code text not null check (otp_code ~ '^[0-9]{4}$'),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.locker_events (
  id uuid primary key default gen_random_uuid(),
  device_id text not null references public.devices (device_id) on delete cascade,
  client_event_id text null,
  locker_id smallint null references public.lockers (id) on delete set null,
  event_type text not null check (
    event_type in ('OTP_CREATED', 'LOCKER_STATE', 'TAMPER_ALERT', 'LOCKOUT_ALERT', 'HEARTBEAT', 'COMMAND_ACK')
  ),
  severity text not null default 'info' check (severity in ('info', 'warning', 'critical')),
  title_th text not null,
  description_th text not null,
  next_step_th text null,
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create unique index if not exists locker_events_device_client_event_uidx
  on public.locker_events (device_id, client_event_id)
  where client_event_id is not null;

create index if not exists locker_events_locker_created_idx
  on public.locker_events (locker_id, created_at desc);

create index if not exists locker_events_type_created_idx
  on public.locker_events (event_type, created_at desc);

create table if not exists public.locker_commands (
  id uuid primary key default gen_random_uuid(),
  device_id text not null references public.devices (device_id) on delete cascade,
  locker_id smallint null references public.lockers (id) on delete cascade,
  command_type text not null check (
    command_type in ('UNLOCK', 'UNLOCK_ALL', 'CLEAR_LOCKOUT', 'SERVO_TEST', 'SERVO_STOP')
  ),
  payload jsonb not null default '{}'::jsonb,
  status text not null default 'pending' check (
    status in ('pending', 'acknowledged', 'executed', 'failed', 'expired')
  ),
  requested_by uuid not null references public.profiles (id) on delete cascade,
  error_code text null,
  created_at timestamptz not null default now(),
  acked_at timestamptz null,
  executed_at timestamptz null,
  expires_at timestamptz not null default (now() + interval '30 seconds')
);

create index if not exists locker_commands_poll_idx
  on public.locker_commands (device_id, status, created_at);

create index if not exists locker_commands_requested_by_idx
  on public.locker_commands (requested_by, created_at desc);

create index if not exists locker_commands_locker_id_idx
  on public.locker_commands (locker_id);

create table if not exists public.notification_preferences (
  user_id uuid primary key references public.profiles (id) on delete cascade,
  push_enabled boolean not null default true,
  tamper_alerts boolean not null default true,
  lockout_alerts boolean not null default true,
  show_otp_on_lock_screen boolean not null default false,
  updated_at timestamptz not null default now()
);

create table if not exists public.device_push_tokens (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  platform text not null check (platform in ('android', 'ios', 'web')),
  token text not null unique,
  updated_at timestamptz not null default now()
);

create index if not exists device_push_tokens_user_id_idx
  on public.device_push_tokens (user_id);

-- ----------------------------------------------------------------------------
-- 2. Helper Functions & Security Triggers
-- ----------------------------------------------------------------------------

-- Admin check uses JWT app_metadata (never user_metadata) AND verifies live active profile.
create or replace function public.is_admin()
returns boolean
language sql
stable
security invoker
set search_path = ''
as $$
  select
    coalesce((select auth.jwt() -> 'app_metadata' ->> 'role') = 'admin', false)
    and exists (
      select 1
      from public.profiles p
      where p.id = (select auth.uid())
        and p.is_active = true
        and p.role = 'admin'
    );
$$;

-- Safe new-user trigger: all self/Google sign-ups default strictly to unassigned 'user'.
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_email text;
  v_name text;
begin
  v_email := coalesce(new.email, '');
  v_name := coalesce(
    nullif(trim(new.raw_user_meta_data ->> 'full_name'), ''),
    nullif(trim(new.raw_user_meta_data ->> 'name'), ''),
    nullif(split_part(v_email, '@', 1), ''),
    'ผู้ใช้ใหม่'
  );

  insert into public.profiles (id, email, display_name, role, assigned_locker_id, is_active)
  values (new.id, v_email, v_name, 'user', null, true)
  on conflict (id) do nothing;

  insert into public.notification_preferences (user_id, show_otp_on_lock_screen)
  values (new.id, false)
  on conflict (user_id) do nothing;

  return new;
end;
$$;

revoke all on function public.handle_new_user() from public;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row
  execute function public.handle_new_user();

-- Column-protection trigger: blocks authenticated non-admins from elevating privileges.
-- Explicitly permits service_role (Edge Functions) and SQL Editor/db-owner roles.
create or replace function public.protect_profile_privileged_columns()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
begin
  new.updated_at := now();

  if current_setting('role', true) in ('service_role', 'postgres', 'supabase_admin')
     or (select auth.uid()) is null then
    return new;
  end if;

  if not public.is_admin() then
    if new.role is distinct from old.role
       or new.assigned_locker_id is distinct from old.assigned_locker_id
       or new.is_active is distinct from old.is_active
       or new.email is distinct from old.email then
      raise exception 'Only administrators may modify role, locker assignment, active status, or email'
        using errcode = '42501';
    end if;
  end if;

  return new;
end;
$$;

drop trigger if exists trg_protect_profile_privileged_columns on public.profiles;
create trigger trg_protect_profile_privileged_columns
  before update on public.profiles
  for each row
  execute function public.protect_profile_privileged_columns();

-- Atomically expire stale commands & claim oldest pending command for a device.
create or replace function public.claim_next_device_command(p_device_id text)
returns table (
  id uuid,
  command_type text,
  locker_id smallint,
  payload jsonb
)
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_cmd_id uuid;
begin
  update public.locker_commands lc
  set status = 'expired'
  where lc.device_id = p_device_id
    and lc.status = 'pending'
    and lc.expires_at <= now();

  select lc.id
  into v_cmd_id
  from public.locker_commands lc
  where lc.device_id = p_device_id
    and lc.status = 'pending'
    and lc.expires_at > now()
  order by lc.created_at asc
  limit 1
  for update skip locked;

  if v_cmd_id is null then
    return;
  end if;

  return query
  update public.locker_commands lc
  set status = 'acknowledged',
      acked_at = now()
  where lc.id = v_cmd_id
  returning lc.id, lc.command_type, lc.locker_id, lc.payload;
end;
$$;

revoke all on function public.claim_next_device_command(text) from public, anon, authenticated;
grant execute on function public.claim_next_device_command(text) to service_role;

-- ----------------------------------------------------------------------------
-- 3. Row-Level Security (RLS)
-- ----------------------------------------------------------------------------

alter table public.profiles enable row level security;
alter table public.devices enable row level security;
alter table public.lockers enable row level security;
alter table public.locker_otps enable row level security;
alter table public.locker_events enable row level security;
alter table public.locker_commands enable row level security;
alter table public.notification_preferences enable row level security;
alter table public.device_push_tokens enable row level security;

-- profiles: users read/edit own display_name; admin reads/manages all
drop policy if exists profiles_select on public.profiles;
create policy profiles_select
  on public.profiles for select
  to authenticated
  using ((select auth.uid()) = id or public.is_admin());

drop policy if exists profiles_update on public.profiles;
create policy profiles_update
  on public.profiles for update
  to authenticated
  using (((select auth.uid()) = id and is_active = true) or public.is_admin())
  with check (((select auth.uid()) = id and is_active = true) or public.is_admin());

-- devices: no authenticated/anon policies (Edge Functions with service_role only)

-- lockers: active assigned owner sees only assigned compartment; active admin sees both; unassigned 'user' sees zero rows
drop policy if exists lockers_select on public.lockers;
create policy lockers_select
  on public.lockers for select
  to authenticated
  using (
    public.is_admin()
    or exists (
      select 1
      from public.profiles p
      where p.id = (select auth.uid())
        and p.is_active = true
        and p.role = 'owner'
        and p.assigned_locker_id = lockers.id
    )
  );

-- locker_otps: strict isolation to active assigned owner or active admin
drop policy if exists locker_otps_select on public.locker_otps;
create policy locker_otps_select
  on public.locker_otps for select
  to authenticated
  using (
    public.is_admin()
    or exists (
      select 1
      from public.profiles p
      where p.id = (select auth.uid())
        and p.is_active = true
        and p.role = 'owner'
        and p.assigned_locker_id = locker_otps.locker_id
    )
  );

-- locker_events: owners see only their locker events, excluding admin-only LOCKOUT_ALERT & HEARTBEAT
drop policy if exists locker_events_select on public.locker_events;
create policy locker_events_select
  on public.locker_events for select
  to authenticated
  using (
    public.is_admin()
    or (
      event_type not in ('LOCKOUT_ALERT', 'HEARTBEAT')
      and exists (
        select 1
        from public.profiles p
        where p.id = (select auth.uid())
          and p.is_active = true
          and p.role = 'owner'
          and p.assigned_locker_id = locker_events.locker_id
      )
    )
  );

-- locker_commands: inserts happen via Edge Function `send-command`; authenticated reads own/admin
drop policy if exists locker_commands_select on public.locker_commands;
create policy locker_commands_select
  on public.locker_commands for select
  to authenticated
  using (
    public.is_admin()
    or (
      requested_by = (select auth.uid())
      and exists (
        select 1
        from public.profiles p
        where p.id = (select auth.uid())
          and p.is_active = true
          and p.role = 'owner'
          and p.assigned_locker_id = locker_commands.locker_id
      )
    )
  );

-- notification_preferences: active authenticated users manage own row
drop policy if exists notification_preferences_select on public.notification_preferences;
create policy notification_preferences_select
  on public.notification_preferences for select
  to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists notification_preferences_insert on public.notification_preferences;
create policy notification_preferences_insert
  on public.notification_preferences for insert
  to authenticated
  with check (
    (select auth.uid()) = user_id
    and exists (
      select 1 from public.profiles p
      where p.id = (select auth.uid()) and p.is_active = true
    )
  );

drop policy if exists notification_preferences_update on public.notification_preferences;
create policy notification_preferences_update
  on public.notification_preferences for update
  to authenticated
  using (
    (select auth.uid()) = user_id
    and exists (
      select 1 from public.profiles p
      where p.id = (select auth.uid()) and p.is_active = true
    )
  )
  with check (
    (select auth.uid()) = user_id
    and exists (
      select 1 from public.profiles p
      where p.id = (select auth.uid()) and p.is_active = true
    )
  );

-- device_push_tokens: active authenticated users manage own tokens
drop policy if exists device_push_tokens_all on public.device_push_tokens;
create policy device_push_tokens_all
  on public.device_push_tokens for all
  to authenticated
  using (
    (select auth.uid()) = user_id
    and exists (
      select 1 from public.profiles p
      where p.id = (select auth.uid()) and p.is_active = true
    )
  )
  with check (
    (select auth.uid()) = user_id
    and exists (
      select 1 from public.profiles p
      where p.id = (select auth.uid()) and p.is_active = true
    )
  );

-- ----------------------------------------------------------------------------
-- 4. Seed Initial Device & Compartments + Enable Realtime
-- ----------------------------------------------------------------------------

insert into public.devices (device_id, secret_hash, is_active)
values ('locker-unit-01', 'REPLACE_WITH_SHA256_HEX_OF_DEVICE_SECRET', true)
on conflict (device_id) do nothing;

insert into public.lockers (id, device_id, label, status)
values
  (1, 'locker-unit-01', 'ตู้ที่ 1', 'open'),
  (2, 'locker-unit-01', 'ตู้ที่ 2', 'open')
on conflict (id) do nothing;

do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'lockers'
  ) then
    alter publication supabase_realtime add table public.lockers;
  end if;

  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'locker_otps'
  ) then
    alter publication supabase_realtime add table public.locker_otps;
  end if;

  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'locker_events'
  ) then
    alter publication supabase_realtime add table public.locker_events;
  end if;

  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'locker_commands'
  ) then
    alter publication supabase_realtime add table public.locker_commands;
  end if;

  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'profiles'
  ) then
    alter publication supabase_realtime add table public.profiles;
  end if;
end $$;
