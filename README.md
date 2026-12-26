# SmartDoorLock — 2-Compartment ESP32 Smart Locker

Modular, non-blocking (zero-`delay()`) Arduino IDE firmware for a 2-compartment ESP32 Dev Module Smart Locker featuring Core 0 Supabase Cloud Sync (`SupabaseSyncClient`), NVS state/OTP persistence across power loss, tamper & brute-force lockout telemetry, timed 360° continuous-rotation servo control, a `tzapu/WiFiManager` (`v2.0.17`) captive portal (`LockerWifi`), and a Supabase-backed Flutter mobile app with Email/Password & Google Sign-In.

---

## Hardware BOM & Safe ESP32 Pinout

| Component | Qty | ESP32 GPIO | Notes |
| --- | --- | --- | --- |
| ESP32 Dev Module | 1 | — | Target FQBN: `esp32:esp32:esp32` |
| MC-38 Reed Switch (Locker 1) | 1 | `GPIO 25` → GND | Default NC with `INPUT_PULLUP` (`LOW` = closed) |
| MC-38 Reed Switch (Locker 2) | 1 | `GPIO 26` → GND | Configurable via `DOOR_SWITCH_ACTIVE_LOW` |
| MG996R **360°** Servo (Locker 1) | 1 | `GPIO 18` (PWM) | Continuous-rotation (no angle feedback) |
| MG996R **360°** Servo (Locker 2) | 1 | `GPIO 19` (PWM) | Continuous-rotation (no angle feedback) |
| 4×4 Keypad + PCF8574 I2C | 1 | `SDA=21`, `SCL=22` | Default `0x20`; auto-scanned on boot (`0x20–0x27`, `0x38–0x3F`) |
| 4-Digit 7-Segment TM1637 | 1 | `CLK=32`, `DIO=33` | 3.3V logic recommended |

> **Servo Power Safety (Critical):** Do **NOT** power MG996R servos from the ESP32 `5V`/`VIN` pin. Use an external **5V–6V DC power supply rated >= 3A** for both servos, and connect the external supply's **`GND`** to the ESP32 **`GND`** (Common Ground).

> **Reed Switch Polarity:** Default configuration assumes **NC (Normally Closed)** MC-38 switches (`DOOR_SWITCH_ACTIVE_LOW = true`, `INPUT_PULLUP`, `LOW` when magnet is near/closed). For NO switches, set `DOOR_SWITCH_ACTIVE_LOW = false` in `SmartDoorLock/config.h`. Door debounce is `DOOR_DEBOUNCE_MS = 500` ms to ignore physical door swing/bounce.

---

## 360° Servo Calibration

Because MG996R **360° continuous-rotation** servos have no internal angle feedback, position is controlled by calibrated **pulse width (µs)** and **duration (ms)**, followed by a `50 ms` neutral brake pulse and `detach()`. Default run duration starts conservatively at **`350 ms`**.

1. Detach mechanical linkage horn first so an uncalibrated spin cannot bind the latch.
2. Open Serial Monitor at **`115200` baud** and run:
   - `servo pulse 1 1500 500` — confirm servo stays still (adjust `SERVO1_STOP_US` if it creeps).
   - `servo pulse 1 1700 350` — verify lock rotation direction and travel.
   - `servo pulse 1 1300 350` — verify unlock rotation direction and travel.
   - `servo test 1 lock 350` / `servo test 1 unlock 350` — test calibrated defaults.
   - Repeat for Locker `2`.
3. Update `SERVO*_STOP_US`, `SERVO*_LOCK_US`, `SERVO*_UNLOCK_US`, `SERVO*_LOCK_MS`, and `SERVO*_UNLOCK_MS` in `SmartDoorLock/config.h`.
4. Type `servo stop` anytime to immediately send neutral stop and detach both servos.

---

## Setup: Credentials (`secrets.h`), Wi-Fi & Supabase Cloud Sync

Copy `SmartDoorLock/secrets.h.example` to `SmartDoorLock/secrets.h` (ignored by `.gitignore`) and fill in:

| Macro | Purpose |
| --- | --- |
| `WIFI_SSID` / `WIFI_PASSWORD` | Optional bootstrap Wi-Fi credentials used only when ESP32 Wi-Fi NVS has no saved SSID yet |
| `AP_PORTAL_PASSWORD` | Optional WPA2 password (>= 8 chars) for the setup SoftAP; `""` = open AP |
| `MASTER_PIN` | Optional 4-digit override PIN (`""` disables). Unlocks all currently `LOCKED` compartments |
| `SUPABASE_EDGE_BASE_URL` | Base URL for Edge Functions (`https://<SUPABASE_PROJECT_REF>.supabase.co/functions/v1`) |
| `DEVICE_ID` | Device identifier registered in `public.devices` (default `"locker-unit-01"`) |
| `DEVICE_SECRET` | Per-device secret matched via SHA-256 against `public.devices.secret_hash` (never use `service_role`) |

> **Migrating an existing local `secrets.h`:** Remove any legacy `TELEGRAM_BOT_TOKEN`, `TELEGRAM_CHAT_ID`, `TELEGRAM_CHAT_ID_LOCKER1`, `TELEGRAM_CHAT_ID_LOCKER2`, and `TELEGRAM_ADMIN_CHAT_ID` lines, and add `SUPABASE_EDGE_BASE_URL`, `DEVICE_ID`, and `DEVICE_SECRET` from `SmartDoorLock/secrets.h.example`.

### Cloud Sync Architecture (`Core 0` Worker + Quota-Safe Polling)
- **Non-blocking queues:** `SupabaseSyncClient` runs on Core 0 (`stack = 16384`) using fixed-size `char` queues (`CLOUD_OUT_QUEUE_CAPACITY = 16`, `CLOUD_IN_QUEUE_CAPACITY = 6`, zero `String` across tasks). Core 1 calls `xQueueSend(..., 0)` only.
- **SNTP before TLS:** On Wi-Fi connection, Core 0 starts non-blocking SNTP (`configTime(...)`) and waits for a valid epoch (`>= 1700000000`) before attempting TLS handshakes (`CLOUD_TLS_MODE` `0` or `1`).
- **Outbound Events (`/device-event`):** `OTP_CREATED`, `OTP_EXPIRED`, `LOCKER_STATE`, `TAMPER_ALERT` (live and `[TAMPER][BOOT]`), `LOCKOUT_ALERT`, `HEARTBEAT` (`CLOUD_HEARTBEAT_INTERVAL_MS = 300000` ms), and `COMMAND_ACK`. Each event carries an `event_id` for idempotent retries with capped exponential backoff (`2 s → 30 s`) while offline or during transient errors.
- **Inbound Commands (`/device-poll`):** Polls every `CLOUD_POLL_INTERVAL_MS` (default `6000` ms; updates `last_seen_at`, `rssi`, and `fw_version` on each poll) for `SET_OTP` (4-digit 60 s single-use PIN), `UNLOCK`, `UNLOCK_ALL`, `CLEAR_LOCKOUT`, `SERVO_TEST` (bounds-checked), and `SERVO_STOP`.
- **`CLOUD_TLS_MODE`** in `SmartDoorLock/config.h`:
  - `1` *(default)*: uses ESP32 core built-in Mozilla CA bundle (`useBuiltinCACertBundle()`).
  - `0`: pins `SUPABASE_ROOT_CA` PEM (replace the placeholder PEM in `config.h` with your Supabase endpoint's Root CA).
  - `2`: `setInsecure()` — **debug only**; emits a Serial `[WARN]`.

### Wi-Fi Captive Portal (`LockerWifi` + `tzapu/WiFiManager`)
- Uses **`tzapu/WiFiManager` (`v2.0.17`)** wrapped in `SmartDoorLock/LockerWifi.h/.cpp` (renamed to avoid Windows case-insensitive collision with `#include <WiFiManager.h>`) in **non-blocking mode** (`setConfigPortalBlocking(false)`), with `WiFi.setSleep(false)`, `WIFI_ALL_CHANNEL_SCAN`, `WIFI_CONNECT_AP_BY_SIGNAL`, `setCleanConnect(true)`, and `3` connect retries.
- Automatically starts SoftAP **`SmartLocker-Setup`** (`192.168.4.1`) if no saved Wi-Fi credentials exist (or if `autoConnect()` fails) when `WIFI_PORTAL_AUTO_ON_NO_CREDS` is `true`. Existing credentials saved in legacy NVS `"wifi_cfg"` are migrated once on boot when ESP32 Wi-Fi NVS is empty.
- Can also be triggered manually anytime by **holding `D` for 5 seconds (only when the input buffer is empty)** on the keypad, or via Serial CLI `wifi portal`. During active lockout (`L-30`..`L-01`), the portal starts in the background while `L-XX` remains visible until lockout expires, then displays `ConF`.
- OTA upload endpoints (`/update` and `/u`) are hidden and blocked (`HTTP 403`) on the setup AP. The portal auto-closes after connecting or after `5 minutes` timeout (and returns to background STA reconnect every `20 s`). In `loop()`, `gWifi.update(now)` is deferred while any 360° servo is active.

### Deployment Security Reminders
- **`SERIAL_LOG_OTP`**: set to **`true`** for bench testing. **Before deploying, flip `SERIAL_LOG_OTP` to `false`** so Serial Monitor masks OTPs as `****`.
- **`KEYPAD_MASK_ECHO`**: set to `false` (`12--`) for bench testing; flip to `true` (`oo--`) in deployment to resist shoulder-surfing.

---

## NVS Persistence & Boot Recovery

`LockerManager` uses ESP32 `Preferences` under dedicated namespace **`"locker_state"`** (separate from ESP32 Wi-Fi NVS managed by `LockerWifi` / `WiFiManager`). Each locker stores an atomic 10-byte record (`l1_rec`, `l2_rec`) with magic byte, version, state, `hasOtp`, `otp[5]`, and CRC-8. Writes occur **only on state/OTP transitions**, never inside `loop()`.

On boot, recovery waits non-blockingly for `DOOR_DEBOUNCE_MS` (`500 ms`) so MC-38 readings stabilize before evaluating:

| Saved NVS State | Debounced Door | Resulting State | OTP Action | 360° Servo | Log & Cloud Event |
| --- | --- | --- | --- | --- | --- |
| `LOCKED` | Closed | `LOCKED` | Restore saved OTP | None (safe boot) | `[NVS] Locker <id> restored LOCKED` + `LOCKER_STATE` |
| `LOCKED` | Open | `OPEN` | Clear & persist `OPEN` | None | `[TAMPER][BOOT]` + `TAMPER_ALERT` |
| `UNLOCKED_WAIT_OPEN` | Closed | `UNLOCKED_WAIT_OPEN` | Keep cleared | None | `[NVS] Locker <id> restored UNLOCKED_WAIT_OPEN` + `LOCKER_STATE` |
| `UNLOCKED_WAIT_OPEN` | Open | `OPEN` | Clear & persist `OPEN` | None | `[NVS] Locker <id> UNLOCKED_WAIT_OPEN -> OPEN` + `LOCKER_STATE` |
| `OPEN` | Open | `OPEN` | Keep cleared | None | `[NVS] Locker <id> restored OPEN` + `LOCKER_STATE` |
| `OPEN` | Closed | `UNLOCKED_WAIT_OPEN` *(default `LOCK_ON_BOOT_IF_CLOSED=false`)* | None | None | Waits for open → close before locking |
| Missing / corrupt | Closed | `UNLOCKED_WAIT_OPEN` *(default `LOCK_ON_BOOT_IF_CLOSED=false`)* | None | None | Waits for open → close before locking |
| Missing / corrupt | Open | `OPEN` | Clear | None | `[NVS] Locker <id> no valid record, door OPEN` + `LOCKER_STATE` |

---

## Tamper Alerts & Keypad Brute-Force Lockout

- **Live Tamper (`LOCKED → OPEN`):** Debounced door open without a valid OTP or `MASTER_PIN` immediately clears the OTP, persists `OPEN` to NVS, aborts any active servo motion to neutral + `detach()` (**no blind servo sweep**), logs `[TAMPER] Locker <id> opened while LOCKED`, and enqueues `TAMPER_ALERT` with per-locker cooldown **`TAMPER_ALERT_COOLDOWN_MS = 10000` ms**.
- **Brute-Force Lockout (`KeypadDisplayUI`):**
  - `KEYPAD_MAX_FAILED_ATTEMPTS = 5` consecutive invalid 4-digit entries trigger a **`KEYPAD_LOCKOUT_MS = 30000` ms** (30 s) non-blocking lockout.
  - Failed-attempt counter lives **in RAM only** to avoid NVS flash wear.
  - During lockout, TM1637 counts down **`L-30` → `L-01`** once per second. Extra keypresses (and `MASTER_PIN`, since `ALLOW_MASTER_PIN_DURING_LOCKOUT = false`) are rejected without extending the timer.
  - Door switches, servo timers, `LockerWifi` (including holding `D` for 5 s to open the portal), Serial CLI, and `SupabaseSyncClient` stay responsive.
- **Keypad Shortcuts:**
  - `0–9`: enter digit (immediately dismisses any non-lockout banner; auto-submits on the 4th digit).
  - `*`: clear entire buffer (`----`).
  - `#`: backspace one digit.
  - Hold **`D`** for `5000 ms` *(only when buffer is empty)*: start Wi-Fi captive portal (`ConF`).

### Standardized TM1637 Display Codes

| Code | Meaning | Behavior |
| --- | --- | --- |
| `----` | Ready / empty buffer / `MASTER_PIN` with no locked compartment | Static |
| `12--` / `oo--` | Digits entered (`KEYPAD_MASK_ECHO=false` / `true`) | Live echo |
| `oP-1` | Locker 1 unlocked | `1800 ms` banner |
| `oP-2` | Locker 2 unlocked | `1800 ms` banner |
| `oP-A` | Both lockers unlocked (`MASTER_PIN` / `UNLOCK_ALL`) | `1800 ms` banner |
| `Err ` | Invalid 4-digit code | **Blinking** `1800 ms` (`250 ms` toggle); dismissed on digit press |
| `L-30`..`L-01` | Brute-force lockout countdown | Updates 1×/s for 30 s (non-blocking) |
| `ConF` | Wi-Fi Captive Portal active (`SmartLocker-Setup`) | Banner on portal start (deferred until lockout ends if triggered during lockout) |

---

## Serial Monitor CLI (`115200` baud)

| Command | Description |
| --- | --- |
| `help` | List all commands |
| `locker status` | Live state, door switch, saved NVS state, OTP (masked if `SERIAL_LOG_OTP=false`), servo state |
| `locker clear <1\|2\|all>` | Erase saved NVS record(s) for testing |
| `servo status` | Print current servo FSM state & calibration parameters |
| `servo stop` | Immediately stop and detach both servos |
| `servo test <1\|2> <lock\|unlock> [ms]` | Run calibrated lock/unlock pulse (capped at `SERVO_MAX_TEST_MS`) |
| `servo pulse <1\|2> <us> <ms>` | Raw calibration pulse (500–2500 µs) |
| `wifi status` | Mode, SSID, IP, RSSI, portal status |
| `wifi portal` / `wifi stop` | Start or stop the provisioning captive portal |
| `wifi clear` | Erase saved `WiFiManager` and legacy `"wifi_cfg"` credentials |
| `cloud status` | Show Supabase sync config, SNTP clock, queue depth, sent/failed/dropped & poll counts |
| `cloud sync` | Enqueue an immediate state snapshot heartbeat & trigger `/device-poll` |
| `i2c scan` | Scan I2C bus and report detected addresses |
| `reboot` | Restart the ESP32 |

---

## Build Command (Arduino CLI)

Required libraries (`C:\Users\Peela\Documents\Arduino\libraries`): `ESP32Servo`, `TM1637` (`TM1637Display.h`), `I2CKeyPad`, `ArduinoJson` (v7), and `WiFiManager` (`tzapu/WiFiManager` v2.0.17).

Specify an ASCII `--build-path` when compiling with Arduino CLI:

```powershell
& "C:\Users\Peela\AppData\Local\Programs\arduino-cli\arduino-cli.exe" compile `
  --config-file "C:\Users\Peela\.arduinoIDE\arduino-cli.yaml" `
  --fqbn esp32:esp32:esp32 `
  --clean --warnings all `
  --build-path "C:\Users\Peela\AppData\Local\Temp\SmartDoorLock_build" `
  "D:\Tatthep\SmartDoorLock"
```

---

## Wiring Diagram, Supabase Backend & Flutter App

- **Wiring Diagram:** [wiring_diagram.drawio](wiring_diagram.drawio) (ESP32 pinout & external 5V–6V ≥ 3A common-ground power safety).
- **Supabase Backend:** [backend/supabase/README.md](backend/supabase/README.md) & [docs/supabase_rls_design.md](docs/supabase_rls_design.md) (`001_init.sql`, `002_cardless_otp.sql`, `003_locker_presence.sql` + Edge Functions `device-event`, `device-poll`, `send-command`, `admin-manage-user`).
- **Flutter Companion App:** `C:\Projects\SmartDoorLockApp\mobile_app` (pure ASCII path for Gradle/NDK; CI workflow in `.github/workflows/build_mobile.yml`).
  - Supports **Supabase Email/Password Login**, **Google Email Sign-Up / Sign-In (Google OAuth)**, **Pending Assignment (`รอผู้ดูแลระบบกำหนดตู้`)** isolation for newly signed-up accounts, Cardless-ATM single-use 4-digit PIN generation (`60 s` TTL), Admin remote unlock & dual-locker 360° servo tuning, real-time locker telemetry (`0% → 50% → 100%`), `uses-material-design: false`, 100% `CustomPainter` graphics, formal Thai copy, and bundled **Google Sans 17pt** (SIL OFL 1.1).
  - **Realtime vs Push Note:** Supabase Realtime delivers live updates while the app is open; background FCM HTTP v1 (Android) & APNs (iOS) push dispatch will be wired in a follow-up phase.
  - **Platform Limits:** Compiling/signing Android `.apk`/`.aab` requires Android SDK + JDK (not yet installed locally); compiling/signing iOS apps and APNs push require **macOS + Xcode** (or GitHub Actions `macos-latest` CI) + an Apple Developer account for signed `.ipa`.

---

## Verification Checklist

1. **Cloud OTP & State Sync:** Close Locker 1 and Locker 2 separately → confirm `/device-event` records `OTP_CREATED` (`locked`) and updates `locker_otps` + Realtime updates in the assigned `owner` and `admin` Flutter views.
2. **Power-cycle preservation (`LOCKED`):** Lock Locker 1, reset/power-cycle with door closed → confirm `[NVS] Locker 1 restored LOCKED`, no servo sweep on boot, and `LOCKER_STATE` syncs to Supabase.
3. **Power-cycle tamper (`[TAMPER][BOOT]`):** Lock Locker 1, power off, open door, power on → confirm OTP cleared (`locker_otps` deleted), `OPEN` persisted, `[TAMPER][BOOT]` logged, and `TAMPER_ALERT` delivered once Wi-Fi + SNTP reconnect.
4. **Live tamper + cooldown + servo safety:** Lock Locker 1, open door without OTP/`MASTER_PIN` → confirm OTP cleared, `OPEN` persisted, `TAMPER_ALERT` idempotently recorded, and no blind servo sweep fires.
5. **Brute-force lockout & remote command:** Enter 5 wrong 4-digit codes → confirm non-blocking `L-30` → `L-01` countdown, `LOCKOUT_ALERT` visible to Admin only, and `CLEAR_LOCKOUT` / `UNLOCK` command completes `0% → 50% → 100%`.
# locker_project_stem_m5
