-- SmartDoorLock Notification Preferences Realtime & Profile Backfill Migration
-- Fixes frozen notification toggle switches by adding public.notification_preferences
-- to the supabase_realtime publication and ensuring existing auth.users have matching
-- public.profiles and public.notification_preferences rows.

do $$
begin
  if not exists (
    select 1
    from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'notification_preferences'
  ) then
    alter publication supabase_realtime add table public.notification_preferences;
  end if;
end $$;

-- Backfill any pre-existing auth.users missing a public.profiles row
insert into public.profiles (id, email, display_name, role, assigned_locker_id, is_active)
select
  u.id,
  coalesce(u.email, ''),
  coalesce(
    nullif(trim(u.raw_user_meta_data ->> 'full_name'), ''),
    nullif(trim(u.raw_user_meta_data ->> 'name'), ''),
    nullif(split_part(coalesce(u.email, ''), '@', 1), ''),
    'ผู้ใช้ใหม่'
  ),
  'user',
  null,
  true
from auth.users u
where not exists (
  select 1 from public.profiles p where p.id = u.id
)
on conflict (id) do nothing;

-- Backfill any profiles missing a notification_preferences row
insert into public.notification_preferences (user_id, show_otp_on_lock_screen)
select p.id, false
from public.profiles p
where not exists (
  select 1 from public.notification_preferences np where np.user_id = p.id
)
on conflict (user_id) do nothing;
