# Phase 2 Backend Design: Supabase Auth (Email/Password + Google OAuth), Postgres RLS & Realtime

This document specifies the production Supabase backend replacing the Phase 1 mock repositories while preserving clean Flutter repository contracts (`AuthRepository`, `LockerRepository`).

> **Security Baseline:** Zero `service_role` keys in Flutter or ESP32 firmware. All client queries run as `authenticated` under Row-Level Security (RLS). Admin privileges are read from `auth.jwt() -> 'app_metadata' ->> 'role'` (never `user_metadata`) **and** live-verified against `public.profiles.is_active = true`.

---

## 1. Authentication & Google OAuth Sign-Up / Sign-In

Users authenticate via **Supabase Email/Password** or **Google OAuth** (`signInWithIdToken` natively on Android/iOS via `google_sign_in`, or `signInWithOAuth(OAuthProvider.google)` on Web):

- **Safe onboarding trigger (`handle_new_user()`):** Every new Google or Email account is automatically inserted into `public.profiles` strictly with **`role = 'user'`, `assigned_locker_id = NULL`, `is_active = true`** and default `notification_preferences` (`show_otp_on_lock_screen = false`). Client metadata can never self-assign `'admin'` or a compartment.
- **Unassigned `user` isolation:** Accounts with `role = 'user'` or `assigned_locker_id IS NULL` see **zero rows** on `lockers`, `locker_otps`, `locker_events`, and `locker_commands`, and are routed to the **รอผู้ดูแลระบบกำหนดตู้** (`PendingAssignmentScreen`).
- **Admin assignment (`admin-manage-user`):** Verified admins view signed-up users, assign Locker `1` or `2` (`owner`), promote/demote roles, or toggle `is_active`, syncing both `auth.users.app_metadata` and `public.profiles`.
- **Column-protection trigger (`protect_profile_privileged_columns`):** Blocks authenticated non-admins from updating `role`, `assigned_locker_id`, `is_active`, or `email`, while permitting `service_role` and SQL Editor (`postgres`) administrative updates.

---

## 2. Core Tables & RLS Summary

Schema is defined across [`migrations/001_init.sql`](../backend/supabase/migrations/001_init.sql), [`migrations/002_cardless_otp.sql`](../backend/supabase/migrations/002_cardless_otp.sql), and [`migrations/003_locker_presence.sql`](../backend/supabase/migrations/003_locker_presence.sql):

- `public.profiles`: `id`, `email`, `display_name`, `role` (`'user'|'owner'|'admin'`), `assigned_locker_id` (`1|2|null`), `is_active`.
- `public.devices`: `device_id`, `secret_hash` (SHA-256 hex), `fw_version`, `rssi`, `last_seen_at`, `is_active` (zero authenticated policies; connectivity exposed read-only via `SECURITY DEFINER` RPC `public.get_locker_presence()` scoped to caller locker permissions).
- `public.lockers`: `id` (`1|2`), `device_id`, `label`, `status` (`locked|open|unlocked_wait_open|tamper`), `lockout_remaining_sec`, `updated_at`.
- `public.locker_otps`: active 4-digit single-use PIN (`expires_at` 60s for `SET_OTP`), strictly visible under RLS to the assigned active `owner` or active `admin`; deleted immediately on `open`, `unlocked_wait_open`, `TAMPER_ALERT`, or `OTP_EXPIRED`. *(Trade-off documented: enables in-app PIN viewing/copying while DB service_role retains access.)*
- `public.locker_events`: Thai-localized events (`OTP_CREATED`, `OTP_EXPIRED`, `LOCKER_STATE`, `TAMPER_ALERT`, `LOCKOUT_ALERT`, `HEARTBEAT`, `COMMAND_ACK`) with `(device_id, client_event_id)` unique partial index for retry idempotency; `LOCKOUT_ALERT` and `HEARTBEAT` excluded from `owner` RLS.
- `public.locker_commands`: remote command queue (`SET_OTP`, `UNLOCK`, `UNLOCK_ALL`, `CLEAR_LOCKOUT`, `SERVO_TEST`, `SERVO_STOP`; statuses `pending -> acknowledged -> executed | failed | expired`), inserted only through `send-command` Edge Function after ownership/role validation and `SERVO_TEST` bounds checks (`pulse_us` `500..2500`, `duration_ms` `1..3000`).
- `public.notification_preferences`: `show_otp_on_lock_screen` defaults to `false`.
- `public.device_push_tokens`: stores per-user device tokens for future FCM HTTP v1 / APNs background push wiring.

---

## 3. ESP32 ↔ Edge Function Lifecycle (`0% → 50% → 100%`)

1. Flutter invokes `send-command` → inserts `locker_commands` (`status = 'pending'`) → UI shows **`0%` กำลังส่งคำสั่ง**.
2. ESP32 Core 0 (`SupabaseSyncClient`) syncs UTC clock via SNTP before TLS, polls `/device-poll` every `CLOUD_POLL_INTERVAL_MS` (default `6000 ms`) with `x-device-secret`, updates `devices.last_seen_at`/`rssi`/`fw_version`, and claims the oldest command (`status = 'acknowledged'`) → Realtime updates Flutter to **`50%` รอการตอบรับจากตู้**.
3. Core 1 executes via `LockerManager` / `KeypadDisplayUI` and enqueues `COMMAND_ACK` (`executed` or `failed`) to `/device-event` → Realtime updates Flutter to **`100%` ปลดล็อคตู้เรียบร้อยแล้ว** (or `15 s` timeout/retry).
4. **Realtime vs Background Push:** Supabase Realtime delivers live updates while the app is open; background FCM HTTP v1 / APNs push notifications will be wired in a later step.
