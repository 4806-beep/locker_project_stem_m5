#pragma once

#include <Arduino.h>
#include <ESP32Servo.h>
#include <Preferences.h>
#include <functional>
#include "config.h"

enum class LockerState : uint8_t {
  OPEN = 0,
  LOCKED = 1,
  UNLOCKED_WAIT_OPEN = 2,
};

enum class ServoAction : uint8_t {
  IDLE = 0,
  MOVING_LOCK,
  MOVING_UNLOCK,
  MOVING_TEST,
  STOPPING,
};

struct ServoConfig {
  uint8_t pin;
  uint16_t stopUs;
  uint16_t lockUs;
  uint16_t unlockUs;
  uint32_t lockMs;
  uint32_t unlockMs;
};

struct PersistedLockerData {
  bool valid = false;
  LockerState state = LockerState::OPEN;
  bool hasOtp = false;
  char otp[5]{};
};

class LockerManager {
public:
  using OtpCallback = std::function<void(uint8_t lockerId, const char* otp)>;
  using TamperCallback = std::function<void(uint8_t lockerId, bool onBoot)>;
  using StateCallback = std::function<void(uint8_t lockerId, LockerState state, const char* otp)>;
  using OtpExpiredCallback = std::function<void(uint8_t lockerId)>;

  LockerManager() = default;

  void begin(OtpCallback onOtp,
             TamperCallback onTamper,
             StateCallback onStateChange = nullptr,
             OtpExpiredCallback onOtpExpired = nullptr);
  void update(uint32_t nowMs);

  bool isBootReady() const;

  // Validates a 4-digit code against active LOCKED OTPs (and MASTER_PIN if enabled & allowed).
  // outUnlockedMask sets bit 0 for Locker 1 and bit 1 for Locker 2.
  // Returns true if an OTP unlocked a compartment OR MASTER_PIN matched.
  bool validateCode(const char* code, bool allowMasterPin, uint8_t& outUnlockedMask, uint32_t nowMs);

  // Remote cloud unlock & on-demand single-use PIN provisioning.
  bool unlockLockerById(uint8_t lockerId, uint32_t nowMs, const char*& outErrorCode);
  bool unlockAllLocked(uint32_t nowMs, uint8_t& outUnlockedMask, const char*& outErrorCode);
  bool setCloudOtp(uint8_t lockerId, const char* otp, uint32_t ttlSec,
                   uint32_t nowMs, const char*& outErrorCode);

  // Snapshot helpers for periodic cloud heartbeat / status sync.
  LockerState getState(uint8_t lockerId) const;
  void copyOtp(uint8_t lockerId, char outOtp[5]) const;
  static const char* stateToCloudString(LockerState st);

  // Manual 360-degree servo controls (CLI calibration & emergency stop).
  bool isAnyServoActive() const;
  void stopAllServos(uint32_t nowMs);
  bool testServo(uint8_t lockerId, bool lockDir, uint32_t durationMs, uint32_t nowMs);
  bool pulseServo(uint8_t lockerId, uint16_t pulseUs, uint32_t durationMs, uint32_t nowMs);
  void printServoStatus() const;

  // NVS & status CLI helpers.
  void printStatus(bool revealOtp) const;
  bool clearPersistedState(uint8_t target);  // 1, 2, or 0 for all

private:
  struct LockerUnit {
    uint8_t id = 0;
    uint8_t doorPin = 0;
    const char* nvsKey = nullptr;
    ServoConfig servoCfg{};
    Servo servo;

    // Door debounce
    bool rawClosed = false;
    bool debouncedClosed = false;
    uint32_t rawChangedMs = 0;
    bool bootResolved = false;

    // FSM & OTP
    LockerState state = LockerState::OPEN;
    bool hasOtp = false;
    char otp[5]{};
    bool hasOtpExpiry = false;
    uint32_t otpExpiresAtMs = 0;

    // Cached NVS state (to write only on transitions)
    bool hasSaved = false;
    LockerState savedState = LockerState::OPEN;
    bool savedHasOtp = false;
    char savedOtp[5]{};

    // Tamper cooldown
    bool hasSentTamper = false;
    uint32_t lastTamperMs = 0;

    // 360-degree servo FSM
    ServoAction servoAction = ServoAction::IDLE;
    uint16_t currentPulseUs = 1500;
    uint32_t servoUntilMs = 0;
  };

  void initLockerConfigs();
  bool readDoorClosedRaw(uint8_t pin) const;
  void resolveBootRecovery(LockerUnit& u, uint32_t nowMs);
  void handleDoorTransition(LockerUnit& u, bool closed, uint32_t nowMs);
  void lockWithoutOtp(LockerUnit& u, uint32_t nowMs);
  void unlockLocker(LockerUnit& u, uint32_t nowMs);
  void clearOtp(LockerUnit& u);
  bool isMasterPinConfigured() const;
  void checkMasterPinFormat();
  static bool constantTimeEquals4(const char* a, const char* b);
  static bool isFourDigits(const char* s);
  static uint8_t computeCrc8(const uint8_t* data, size_t len);
  PersistedLockerData loadRecord(const char* key);
  bool persistIfChanged(LockerUnit& u);
  void startServoPulse(LockerUnit& u, uint16_t pulseUs, uint32_t durationMs,
                       ServoAction action, uint32_t nowMs);
  void abortServoToStop(LockerUnit& u, uint32_t nowMs);
  void updateServo(LockerUnit& u, uint32_t nowMs);
  void emitTamperAlertIfAllowed(LockerUnit& u, bool onBoot, uint32_t nowMs);
  void emitStateChange(const LockerUnit& u);

  static const char* stateToString(LockerState st);
  static const char* servoActionToString(ServoAction act);

  LockerUnit _units[LOCKER_COUNT]{};
  Preferences _prefs;
  OtpCallback _onOtp;
  TamperCallback _onTamper;
  StateCallback _onStateChange;
  OtpExpiredCallback _onOtpExpired;
  char _masterPin[5]{};
  bool _masterPinValid = false;
};
