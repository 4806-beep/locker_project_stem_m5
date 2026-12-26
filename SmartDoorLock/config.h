#pragma once

#include <Arduino.h>

// ============================================================================
// Secrets & Cloud Credentials Fallback
// ============================================================================
#if __has_include("secrets.h")
  #include "secrets.h"
#else
  #warning "SmartDoorLock/secrets.h not found; compiling with empty credential placeholders"
#endif

#ifndef WIFI_SSID
  #define WIFI_SSID ""
#endif
#ifndef WIFI_PASSWORD
  #define WIFI_PASSWORD ""
#endif
#ifndef AP_PORTAL_PASSWORD
  #define AP_PORTAL_PASSWORD ""
#endif
#ifndef MASTER_PIN
  #define MASTER_PIN ""
#endif

#ifndef SUPABASE_EDGE_BASE_URL
  #define SUPABASE_EDGE_BASE_URL "https://<SUPABASE_PROJECT_REF>.supabase.co/functions/v1"
#endif
#ifndef DEVICE_ID
  #define DEVICE_ID "locker-unit-01"
#endif
#ifndef DEVICE_SECRET
  #define DEVICE_SECRET ""
#endif

#define FW_VERSION "2.0.0"

// ============================================================================
// Hardware Pinout (ESP32 Dev Module)
// ============================================================================
constexpr uint8_t LOCKER_COUNT = 2;

// MC-38 magnetic reed switches (wired between GPIO and GND)
// Default: NC (Normally Closed) with INPUT_PULLUP => LOW means door closed.
// Set DOOR_SWITCH_ACTIVE_LOW to false if using NO (Normally Open) switches.
constexpr uint8_t DOOR1_PIN = 25;
constexpr uint8_t DOOR2_PIN = 26;
constexpr bool DOOR_SWITCH_ACTIVE_LOW = true;
constexpr uint32_t DOOR_DEBOUNCE_MS = 500UL;

// MG996R 360-degree continuous-rotation servos
// Power from external 5V-6V DC supply (>= 3A) with Common GND to ESP32 GND.
constexpr uint8_t SERVO1_PIN = 18;
constexpr uint8_t SERVO2_PIN = 19;

// 4x4 matrix keypad via PCF8574 I2C backpack (3.3V logic recommended)
constexpr uint8_t I2C_SDA_PIN = 21;
constexpr uint8_t I2C_SCL_PIN = 22;
constexpr uint8_t KEYPAD_I2C_ADDR_DEFAULT = 0x20;
constexpr bool KEYPAD_AUTO_SCAN = true;

// 4-digit 7-segment TM1637-compatible display (3.3V logic recommended)
constexpr uint8_t TM1637_CLK_PIN = 32;
constexpr uint8_t TM1637_DIO_PIN = 33;

// ============================================================================
// Keypad & TM1637 UI
// ============================================================================
// I2CKeyPad expects 19 bytes: 16 keys + 'N' (no key, idx 16) + 'F' (fail, idx 17) + '\0'.
#define KEYPAD_KEYMAP_DEFAULT "123A456B789C*0#DNF"

constexpr uint32_t KEYPAD_POLL_MS = 20UL;
constexpr uint16_t KEYPAD_DEBOUNCE_MS = 40;
constexpr uint32_t WIFI_PORTAL_HOLD_MS = 5000UL;  // Hold 'D' for 5s (empty buffer) to launch portal

constexpr uint8_t TM1637_BRIGHTNESS = 5;          // 0 (dimmest) .. 7 (brightest)
constexpr uint32_t UI_BANNER_MS = 1800UL;
constexpr uint32_t UI_ERR_BLINK_MS = 250UL;       // Non-blocking blink period for "Err "
constexpr bool KEYPAD_MASK_ECHO = false;          // false: "12--" (bench), true: "oo--"
constexpr bool KEYPAD_AUTO_SUBMIT_4_DIGITS = true;

// ============================================================================
// 360-Degree Continuous-Rotation Servo Calibration Defaults
// ============================================================================
// No internal angle feedback: tune stopUs (deadband center), lock/unlock pulses,
// and run durations via Serial CLI: "servo pulse <1|2> <us> <ms>" & "servo test".
constexpr int SERVO_PWM_HZ = 50;
constexpr int SERVO_MIN_US = 500;
constexpr int SERVO_MAX_US = 2500;

constexpr uint16_t SERVO1_STOP_US = 1500;
constexpr uint16_t SERVO1_LOCK_US = 1700;
constexpr uint16_t SERVO1_UNLOCK_US = 1300;
constexpr uint32_t SERVO1_LOCK_MS = 350UL;
constexpr uint32_t SERVO1_UNLOCK_MS = 350UL;

constexpr uint16_t SERVO2_STOP_US = 1500;
constexpr uint16_t SERVO2_LOCK_US = 1700;
constexpr uint16_t SERVO2_UNLOCK_US = 1300;
constexpr uint32_t SERVO2_LOCK_MS = 350UL;
constexpr uint32_t SERVO2_UNLOCK_MS = 350UL;

// Active brake/neutral pulse time before detach() (non-blocking)
constexpr uint32_t SERVO_STOP_SETTLE_MS = 50UL;
// Safety cap for manual CLI / remote test/pulse durations
constexpr uint32_t SERVO_MAX_TEST_MS = 3000UL;

// Safe boot default for 360-degree servos: do NOT auto-sweep on boot if door is closed.
// When false, closed doors with saved OPEN or missing/corrupt NVS start as UNLOCKED_WAIT_OPEN.
constexpr bool LOCK_ON_BOOT_IF_CLOSED = false;

// ============================================================================
// NVS Namespaces (max 15 chars each)
// ============================================================================
#define LOCKER_NVS_NAMESPACE "locker_state"
#define WIFI_NVS_NAMESPACE "wifi_cfg"

// ============================================================================
// Security, Tamper Alerts, Lockout & Serial Debug
// ============================================================================
constexpr uint32_t TAMPER_ALERT_COOLDOWN_MS = 10000UL;
constexpr uint8_t KEYPAD_MAX_FAILED_ATTEMPTS = 5;
constexpr uint32_t KEYPAD_LOCKOUT_MS = 30000UL;
constexpr uint32_t DEFAULT_CLOUD_OTP_TTL_SEC = 60UL;      // Cardless-OTP single-use lifetime (1 minute)
constexpr bool KEYPAD_LOCKOUT_ALERT_CLOUD = true;
constexpr bool ALLOW_MASTER_PIN_DURING_LOCKOUT = false;

// Bench testing: true prints active OTPs to Serial Monitor.
// DEPLOYMENT: set to false so OTPs are masked as "****" in Serial logs!
constexpr bool SERIAL_LOG_OTP = true;

// ============================================================================
// Wi-Fi STA / WiFiManager Captive Portal
// ============================================================================
#define WIFI_AP_SSID "SmartLocker-Setup"
#define WIFI_HOSTNAME "smart-locker"
constexpr uint32_t WIFI_RECONNECT_INTERVAL_MS = 20000UL;
constexpr uint32_t WIFI_CONNECT_TIMEOUT_MS = 15000UL;
constexpr uint8_t  WIFI_CONNECT_RETRIES = 3;
constexpr unsigned long WIFI_CONNECT_TIMEOUT_SEC = 12UL;
constexpr unsigned long WIFI_SAVE_CONNECT_TIMEOUT_SEC = 15UL;
constexpr uint32_t WIFI_PORTAL_TIMEOUT_MS = 300000UL;  // 5 minutes
constexpr bool WIFI_PORTAL_AUTO_ON_NO_CREDS = true;

// ============================================================================
// Supabase Core 0 Sync Worker, SNTP & TLS
// ============================================================================
constexpr uint8_t CLOUD_OUT_QUEUE_CAPACITY = 16;
constexpr uint8_t CLOUD_IN_QUEUE_CAPACITY = 6;
constexpr uint32_t CLOUD_TASK_STACK_SIZE = 16384;
constexpr UBaseType_t CLOUD_TASK_PRIORITY = 1;

constexpr uint16_t CLOUD_HTTP_TIMEOUT_MS = 8000;
constexpr int32_t CLOUD_CONNECT_TIMEOUT_MS = 6000;
constexpr unsigned long CLOUD_HANDSHAKE_TIMEOUT_S = 8;

// Quota-friendly cloud polling & heartbeat intervals (ms)
// Note: /device-poll updates last_seen_at, rssi, and fw_version on each poll.
constexpr uint32_t CLOUD_POLL_INTERVAL_MS = 6000UL;
constexpr uint32_t CLOUD_HEARTBEAT_INTERVAL_MS = 300000UL;  // 5 min periodic full state sync
constexpr uint32_t CLOUD_WIFI_RETRY_MS = 5000UL;
constexpr uint32_t CLOUD_RETRY_BASE_MS = 2000UL;
constexpr uint32_t CLOUD_RETRY_MAX_MS = 30000UL;

// SNTP clock sync required before TLS certificate validity checks (mode 0 or 1)
#define CLOUD_NTP_SERVER_1 "pool.ntp.org"
#define CLOUD_NTP_SERVER_2 "time.nist.gov"
constexpr time_t CLOUD_VALID_EPOCH_MIN = 1700000000;        // Nov 2023+

// TLS verification mode:
//   0 = Pin SUPABASE_ROOT_CA via setCACert() (replace placeholder PEM below)
//   1 = Use ESP32 core built-in Mozilla CA bundle via useBuiltinCACertBundle() (default)
//   2 = setInsecure() (DEBUG ONLY - skips certificate verification!)
#ifndef CLOUD_TLS_MODE
  #define CLOUD_TLS_MODE 1
#endif

// Placeholder Root CA PEM for CLOUD_TLS_MODE == 0.
// Replace with the Root CA certificate serving https://<SUPABASE_PROJECT_REF>.supabase.co
// (for example, extracted via `openssl s_client -showcerts -connect <ref>.supabase.co:443`).
static const char SUPABASE_ROOT_CA[] = R"EOF(
-----BEGIN CERTIFICATE-----
REPLACE_WITH_YOUR_SUPABASE_ROOT_CA_CERTIFICATE_PEM
-----END CERTIFICATE-----
)EOF";
