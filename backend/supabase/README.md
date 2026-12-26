# SmartDoorLock Supabase Backend Setup

This directory contains the SQL schema, RLS policies, and Deno Edge Functions for the 2-compartment ESP32 Smart Locker and its Flutter companion app (`C:\Projects\SmartDoorLockApp\mobile_app`).

> **Scope note on push notifications:** Supabase Realtime streams live locker status, active OTPs, events, and command progress while the Flutter app is open. Background FCM HTTP v1 (Android) and APNs (iOS) push notification dispatch is left as a scaffolded hook (`maybeDispatchPushPreview` in `device-event`) to be wired in a later step once Firebase / Apple Developer keys are configured.

---

## 1. Run Database Migrations

1. Open your Supabase Dashboard → **SQL Editor**.
2. Execute [`migrations/001_init.sql`](migrations/001_init.sql), followed by [`migrations/002_cardless_otp.sql`](migrations/002_cardless_otp.sql) and [`migrations/003_locker_presence.sql`](migrations/003_locker_presence.sql).
3. Replace the placeholder device secret hash with the SHA-256 hex digest of your `<DEVICE_SECRET>` (matching `SmartDoorLock/secrets.h`):

```sql
update public.devices
set secret_hash = encode(sha256('<DEVICE_SECRET>'::bytea), 'hex'),
    is_active = true
where device_id = 'locker-unit-01';
```

> Never store the Supabase `service_role` key in ESP32 firmware or the Flutter app. The ESP32 authenticates exclusively with `x-device-secret` verified in constant time against `public.devices.secret_hash` (with `is_active = true` enforced).

---

## 2. Configure Google Cloud Console OAuth Client IDs

1. Open **Google Cloud Console** → **APIs & Services** → **OAuth consent screen** and configure External/Internal app details and authorized domains (`<SUPABASE_PROJECT_REF>.supabase.co`).
2. Under **Credentials → Create Credentials → OAuth client ID**, create:
   - **Web application** (`<GOOGLE_WEB_CLIENT_ID>`):
     - Authorized redirect URI: `https://<SUPABASE_PROJECT_REF>.supabase.co/auth/v1/callback`
     - Copy both the **Client ID** (`<GOOGLE_WEB_CLIENT_ID>`) and **Client Secret**.
   - **Android** (for native Android Google Sign-In):
     - **Package name MUST match `applicationId` in `android/app/build.gradle.kts` (`com.smartlocker.smart_locker`)**.
     - **SHA-1 certificate fingerprint**: add your debug keystore SHA-1 (`keytool -list -v ...`) and release keystore SHA-1.
   - **iOS** (`<GOOGLE_IOS_CLIENT_ID>`, when building on macOS + Xcode):
     - **Bundle ID MUST match `PRODUCT_BUNDLE_IDENTIFIER` in `ios/Runner.xcodeproj/project.pbxproj` (`com.smartlocker.smartLocker`)**.
     - Copy the generated **iOS URL scheme** (`<REVERSED_IOS_CLIENT_ID>`, e.g., `com.googleusercontent.apps.12345-abc`) into `ios/Runner/Info.plist` (`CFBundleURLTypes`).

---

## 3. Configure Supabase Auth (Email/Password + Google OAuth)

1. In Supabase Dashboard → **Authentication → Providers → Email**:
   - Enable Email provider (adjust email confirmation depending on whether you want verification emails on email/password sign-up).
2. In **Authentication → Providers → Google**:
   - Enable Google provider.
   - Paste `<GOOGLE_WEB_CLIENT_ID>` (and under Authorized Client IDs add `<GOOGLE_IOS_CLIENT_ID>` / Android client ID if using native `signInWithIdToken` across platforms) and Web Client Secret.
3. In **Authentication → URL Configuration → Redirect URLs**, add:
   - `com.smartlocker.app://login-callback/`
   - Your Flutter web preview URL (e.g., `http://localhost:*/` or your hosted web origin).

---

## 4. Deploy Edge Functions

Install or invoke the Supabase CLI (`npx supabase` works if not installed globally), log in, link your project (`supabase link --project-ref <SUPABASE_PROJECT_REF>`), and deploy from `D:\Tatthep\backend`:

```powershell
# ESP32 endpoints verify x-device-secret inside the function (disable Supabase user-JWT gateway check)
supabase functions deploy device-event --no-verify-jwt
supabase functions deploy device-poll --no-verify-jwt

# App endpoints require a valid Supabase user JWT
supabase functions deploy send-command
supabase functions deploy admin-manage-user
```

(`SUPABASE_URL`, `SUPABASE_ANON_KEY`, and `SUPABASE_SERVICE_ROLE_KEY` are injected automatically by Supabase Edge Runtime.)

---

## 5. Promote the First Admin Account

Every new Google or Email sign-up is automatically created by `handle_new_user()` strictly as `role = 'user'`, `assigned_locker_id = NULL`, `is_active = true` (isolated on the **รอผู้ดูแลระบบกำหนดตู้** screen).

To promote the first Admin:
1. Sign up or sign in once with your Admin Google/Email account in the Flutter app.
2. Run in Supabase **SQL Editor**:

```sql
update auth.users
set raw_app_meta_data = coalesce(raw_app_meta_data, '{}'::jsonb)
  || '{"role":"admin","assigned_locker_id":null}'::jsonb
where email = '<ADMIN_EMAIL>';

update public.profiles
set role = 'admin',
    assigned_locker_id = null,
    is_active = true
where email = '<ADMIN_EMAIL>';
```

3. Sign out and sign back in inside the Flutter app so your refreshed JWT carries `app_metadata.role = "admin"`. From there, use the **ผู้ดูแล → จัดการผู้ใช้** screen to assign Compartment `1` or `2` (`owner`) or suspend accounts.
