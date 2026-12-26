-- SmartDoorLock Device Presence RPC Migration
-- Allows authenticated active owners/admins to read true 6-second ESP32 connectivity
-- (devices.last_seen_at) without exposing public.devices.secret_hash or triggering
-- redundant Supabase Realtime broadcasts on public.lockers.
-- Run in Supabase Dashboard -> SQL Editor (after 001_init.sql and 002_cardless_otp.sql).

create or replace function public.get_locker_presence()
returns table (
  locker_id smallint,
  is_online boolean,
  last_seen_at timestamptz
)
language sql
stable
security definer
set search_path = ''
as $$
  select
    l.id as locker_id,
    (
      d.is_active = true
      and d.last_seen_at is not null
      and d.last_seen_at > (now() - interval '60 seconds')
    ) as is_online,
    d.last_seen_at
  from public.lockers l
  join public.devices d on d.device_id = l.device_id
  where public.is_admin()
     or exists (
       select 1
       from public.profiles p
       where p.id = (select auth.uid())
         and p.is_active = true
         and p.role = 'owner'
         and p.assigned_locker_id = l.id
     )
  order by l.id asc;
$$;

revoke all on function public.get_locker_presence() from public, anon;
grant execute on function public.get_locker_presence() to authenticated, service_role;
