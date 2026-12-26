#include "LockerManager.h"

#include <cstdio>
#include <cstring>
#include "esp_system.h"

namespace {
constexpr uint8_t NVS_REC_MAGIC = 0xA5;
constexpr uint8_t NVS_REC_VERSION = 1;
constexpr size_t NVS_REC_SIZE = 10;  // [magic, ver, state, hasOtp, otp[5], crc8]
}  // namespace

uint8_t LockerManager::computeCrc8(const uint8_t* data, size_t len) {
  uint8_t crc = 0x00;
  for (size_t i = 0; i < len; ++i) {
    crc ^= data[i];
    for (uint8_t b = 0; b < 8; ++b) {
      if (crc & 0x80) {
        crc = static_cast<uint8_t>((crc << 1) ^ 0x07);
      } else {
        crc = static_cast<uint8_t>(crc << 1);
      }
    }
  }
  return crc;
}

bool LockerManager::isFourDigits(const char* s) {
  if (s == nullptr) {
    return false;
  }
  for (size_t i = 0; i < 4; ++i) {
    if (s[i] < '0' || s[i] > '9') {
      return false;
    }
  }
  return s[4] == '\0';
}

bool LockerManager::constantTimeEquals4(const char* a, const char* b) {
  if (a == nullptr || b == nullptr) {
    return false;
  }
  uint8_t diff = 0;
  for (size_t i = 0; i < 4; ++i) {
    diff |= static_cast<uint8_t>(a[i] ^ b[i]);
  }
  diff |= static_cast<uint8_t>(a[4] ^ b[4]);
  return diff == 0;
}

const char* LockerManager::stateToString(LockerState st) {
  switch (st) {
    case LockerState::OPEN:               return "OPEN";
    case LockerState::LOCKED:             return "LOCKED";
    case LockerState::UNLOCKED_WAIT_OPEN: return "UNLOCKED_WAIT_OPEN";
    default:                              return "UNKNOWN";
  }
}

const char* LockerManager::stateToCloudString(LockerState st) {
  switch (st) {
    case LockerState::OPEN:               return "open";
    case LockerState::LOCKED:             return "locked";
    case LockerState::UNLOCKED_WAIT_OPEN: return "unlocked_wait_open";
    default:                              return "open";
  }
}

void LockerManager::emitStateChange(const LockerUnit& u) {
  if (_onStateChange) {
    _onStateChange(u.id, u.state, u.hasOtp ? u.otp : "");
  }
}

const char* LockerManager::servoActionToString(ServoAction act) {
  switch (act) {
    case ServoAction::IDLE:          return "IDLE(detached)";
    case ServoAction::MOVING_LOCK:   return "MOVING_LOCK";
    case ServoAction::MOVING_UNLOCK: return "MOVING_UNLOCK";
    case ServoAction::MOVING_TEST:   return "MOVING_TEST";
    case ServoAction::STOPPING:      return "STOPPING(brake)";
    default:                         return "UNKNOWN";
  }
}

void LockerManager::checkMasterPinFormat() {
  _masterPin[0] = '\0';
  _masterPinValid = false;
  if (MASTER_PIN[0] == '\0') {
    Serial.println(F("[AUTH] MASTER_PIN disabled (empty)."));
    return;
  }
  if (isFourDigits(MASTER_PIN)) {
    memcpy(_masterPin, MASTER_PIN, 5);
    _masterPinValid = true;
    Serial.println(F("[AUTH] MASTER_PIN configured (4-digit override enabled)."));
  } else {
    Serial.println(F("[AUTH][WARN] MASTER_PIN is invalid (must be 4 digits); disabled."));
  }
}

bool LockerManager::isMasterPinConfigured() const {
  return _masterPinValid;
}

void LockerManager::initLockerConfigs() {
  _units[0].id = 1;
  _units[0].doorPin = DOOR1_PIN;
  _units[0].nvsKey = "l1_rec";
  _units[0].servoCfg = {SERVO1_PIN, SERVO1_STOP_US, SERVO1_LOCK_US,
                        SERVO1_UNLOCK_US, SERVO1_LOCK_MS, SERVO1_UNLOCK_MS};

  _units[1].id = 2;
  _units[1].doorPin = DOOR2_PIN;
  _units[1].nvsKey = "l2_rec";
  _units[1].servoCfg = {SERVO2_PIN, SERVO2_STOP_US, SERVO2_LOCK_US,
                        SERVO2_UNLOCK_US, SERVO2_LOCK_MS, SERVO2_UNLOCK_MS};
}

bool LockerManager::readDoorClosedRaw(uint8_t pin) const {
  const int level = digitalRead(pin);
  return DOOR_SWITCH_ACTIVE_LOW ? (level == LOW) : (level == HIGH);
}

PersistedLockerData LockerManager::loadRecord(const char* key) {
  PersistedLockerData out{};
  if (!_prefs.begin(LOCKER_NVS_NAMESPACE, true)) {
    return out;
  }
  if (!_prefs.isKey(key) || _prefs.getBytesLength(key) != NVS_REC_SIZE) {
    _prefs.end();
    return out;
  }

  uint8_t buf[NVS_REC_SIZE]{};
  const size_t n = _prefs.getBytes(key, buf, sizeof(buf));
  _prefs.end();
  if (n != NVS_REC_SIZE) {
    return out;
  }

  if (buf[0] != NVS_REC_MAGIC || buf[1] != NVS_REC_VERSION) {
    return out;
  }
  if (computeCrc8(buf, NVS_REC_SIZE - 1) != buf[NVS_REC_SIZE - 1]) {
    return out;
  }
  if (buf[2] > static_cast<uint8_t>(LockerState::UNLOCKED_WAIT_OPEN)) {
    return out;
  }
  if (buf[3] > 1) {
    return out;
  }

  out.state = static_cast<LockerState>(buf[2]);
  out.hasOtp = (buf[3] == 1);
  memcpy(out.otp, &buf[4], 5);
  out.otp[4] = '\0';

  if (out.hasOtp && !isFourDigits(out.otp)) {
    return PersistedLockerData{};
  }
  if (out.state != LockerState::LOCKED && out.hasOtp) {
    return PersistedLockerData{};
  }

  out.valid = true;
  return out;
}

bool LockerManager::persistIfChanged(LockerUnit& u) {
  const bool otpSame = (u.hasOtp == u.savedHasOtp) &&
                       (!u.hasOtp || strcmp(u.otp, u.savedOtp) == 0);
  if (u.hasSaved && u.state == u.savedState && otpSame) {
    return true;
  }

  uint8_t buf[NVS_REC_SIZE]{};
  buf[0] = NVS_REC_MAGIC;
  buf[1] = NVS_REC_VERSION;
  buf[2] = static_cast<uint8_t>(u.state);
  buf[3] = u.hasOtp ? 1 : 0;
  if (u.hasOtp) {
    memcpy(&buf[4], u.otp, 5);
  }
  buf[9] = computeCrc8(buf, NVS_REC_SIZE - 1);

  if (!_prefs.begin(LOCKER_NVS_NAMESPACE, false)) {
    Serial.printf("[NVS] ERROR: Failed to open '%s' for Locker %u\n",
                  LOCKER_NVS_NAMESPACE, u.id);
    return false;
  }
  const size_t written = _prefs.putBytes(u.nvsKey, buf, sizeof(buf));
  _prefs.end();

  if (written != sizeof(buf)) {
    Serial.printf("[NVS] ERROR: Write failed for Locker %u\n", u.id);
    return false;
  }

  u.hasSaved = true;
  u.savedState = u.state;
  u.savedHasOtp = u.hasOtp;
  memcpy(u.savedOtp, u.otp, sizeof(u.savedOtp));
  return true;
}

void LockerManager::clearOtp(LockerUnit& u) {
  u.hasOtp = false;
  u.hasOtpExpiry = false;
  u.otpExpiresAtMs = 0;
  memset(u.otp, 0, sizeof(u.otp));
}

void LockerManager::emitTamperAlertIfAllowed(LockerUnit& u, bool onBoot, uint32_t nowMs) {
  const bool inCooldown = u.hasSentTamper &&
                          (static_cast<uint32_t>(nowMs - u.lastTamperMs) < TAMPER_ALERT_COOLDOWN_MS);
  if (inCooldown) {
    Serial.printf("[TAMPER][COOLDOWN] Locker %u alert suppressed (%lums window)\n",
                  u.id, static_cast<unsigned long>(TAMPER_ALERT_COOLDOWN_MS));
    return;
  }
  u.hasSentTamper = true;
  u.lastTamperMs = nowMs;
  if (_onTamper) {
    _onTamper(u.id, onBoot);
  }
}

void LockerManager::begin(OtpCallback onOtp,
                          TamperCallback onTamper,
                          StateCallback onStateChange,
                          OtpExpiredCallback onOtpExpired) {
  _onOtp = std::move(onOtp);
  _onTamper = std::move(onTamper);
  _onStateChange = std::move(onStateChange);
  _onOtpExpired = std::move(onOtpExpired);

  initLockerConfigs();
  checkMasterPinFormat();

  const uint32_t now = millis();
  for (uint8_t i = 0; i < LOCKER_COUNT; ++i) {
    LockerUnit& u = _units[i];
    pinMode(u.doorPin, INPUT_PULLUP);
    u.rawClosed = readDoorClosedRaw(u.doorPin);
    u.debouncedClosed = u.rawClosed;
    u.rawChangedMs = now;
    u.bootResolved = false;

    // Leave 360-degree servos completely detached on boot (no blind sweep).
    u.servoAction = ServoAction::IDLE;
    u.currentPulseUs = u.servoCfg.stopUs;

    const PersistedLockerData rec = loadRecord(u.nvsKey);
    if (rec.valid) {
      u.hasSaved = true;
      u.savedState = rec.state;
      u.savedHasOtp = rec.hasOtp;
      memcpy(u.savedOtp, rec.otp, sizeof(u.savedOtp));
      u.state = rec.state;
      u.hasOtp = rec.hasOtp;
      memcpy(u.otp, rec.otp, sizeof(u.otp));
    } else {
      u.hasSaved = false;
      u.state = LockerState::OPEN;
      clearOtp(u);
    }
  }

  Serial.printf("[LOCKER] Initialized (non-blocking boot debounce: %lums, LOCK_ON_BOOT_IF_CLOSED=%s)\n",
                static_cast<unsigned long>(DOOR_DEBOUNCE_MS),
                LOCK_ON_BOOT_IF_CLOSED ? "true" : "false");
}

bool LockerManager::isBootReady() const {
  for (uint8_t i = 0; i < LOCKER_COUNT; ++i) {
    if (!_units[i].bootResolved) {
      return false;
    }
  }
  return true;
}

void LockerManager::resolveBootRecovery(LockerUnit& u, uint32_t nowMs) {
  const bool doorClosed = u.debouncedClosed;
  u.bootResolved = true;

  if (u.hasSaved) {
    if (u.savedState == LockerState::LOCKED) {
      if (doorClosed) {
        u.state = LockerState::LOCKED;
        u.hasOtp = u.savedHasOtp;
        memcpy(u.otp, u.savedOtp, sizeof(u.otp));
        if (u.hasOtp) {
          u.hasOtpExpiry = true;
          u.otpExpiresAtMs = nowMs + (DEFAULT_CLOUD_OTP_TTL_SEC * 1000UL);
        }
        Serial.printf("[NVS] Locker %u restored LOCKED (OTP: %s, no servo motion on boot)\n",
                      u.id, u.hasOtp ? (SERIAL_LOG_OTP ? u.otp : "****") : "none");
        emitStateChange(u);
      } else {
        // Door physically opened during power loss -> tamper!
        clearOtp(u);
        u.state = LockerState::OPEN;
        persistIfChanged(u);
        Serial.printf("[TAMPER][BOOT] Locker %u found OPEN after reboot while LOCKED (OTP cleared)\n",
                      u.id);
        emitTamperAlertIfAllowed(u, true, nowMs);
      }
      return;
    }

    if (u.savedState == LockerState::UNLOCKED_WAIT_OPEN) {
      if (doorClosed) {
        clearOtp(u);
        u.state = LockerState::UNLOCKED_WAIT_OPEN;
        Serial.printf("[NVS] Locker %u restored UNLOCKED_WAIT_OPEN\n", u.id);
        emitStateChange(u);
      } else {
        clearOtp(u);
        u.state = LockerState::OPEN;
        persistIfChanged(u);
        Serial.printf("[NVS] Locker %u UNLOCKED_WAIT_OPEN -> OPEN on boot\n", u.id);
        emitStateChange(u);
      }
      return;
    }

    // Saved OPEN
    if (!doorClosed) {
      clearOtp(u);
      u.state = LockerState::OPEN;
      Serial.printf("[NVS] Locker %u restored OPEN\n", u.id);
      emitStateChange(u);
    } else if (LOCK_ON_BOOT_IF_CLOSED) {
      u.state = LockerState::OPEN;
      clearOtp(u);
      lockWithoutOtp(u, nowMs);
      Serial.printf("[NVS] Locker %u saved OPEN + door closed -> LOCKED (LOCK_ON_BOOT_IF_CLOSED=true)\n",
                    u.id);
    } else {
      // Safe default: avoid locking immediately on next loop() tick.
      clearOtp(u);
      u.state = LockerState::UNLOCKED_WAIT_OPEN;
      persistIfChanged(u);
      Serial.printf("[NVS] Locker %u saved OPEN + door closed -> UNLOCKED_WAIT_OPEN (LOCK_ON_BOOT_IF_CLOSED=false)\n",
                    u.id);
      emitStateChange(u);
    }
    return;
  }

  // Missing or corrupt NVS record (first boot / cleared NVS).
  if (!doorClosed) {
    clearOtp(u);
    u.state = LockerState::OPEN;
    persistIfChanged(u);
    Serial.printf("[NVS] Locker %u no valid record, door OPEN\n", u.id);
    emitStateChange(u);
  } else if (LOCK_ON_BOOT_IF_CLOSED) {
    clearOtp(u);
    u.state = LockerState::OPEN;
    lockWithoutOtp(u, nowMs);
    Serial.printf("[NVS] Locker %u no valid record + door closed -> LOCKED (LOCK_ON_BOOT_IF_CLOSED=true)\n",
                  u.id);
  } else {
    // Safe default: set UNLOCKED_WAIT_OPEN so next loop() tick does not auto-lock.
    clearOtp(u);
    u.state = LockerState::UNLOCKED_WAIT_OPEN;
    persistIfChanged(u);
    Serial.printf("[NVS] Locker %u no valid record + door closed -> UNLOCKED_WAIT_OPEN (safe boot)\n",
                  u.id);
    emitStateChange(u);
  }
}

void LockerManager::lockWithoutOtp(LockerUnit& u, uint32_t nowMs) {
  clearOtp(u);
  u.state = LockerState::LOCKED;
  persistIfChanged(u);

  startServoPulse(u, u.servoCfg.lockUs, u.servoCfg.lockMs, ServoAction::MOVING_LOCK, nowMs);
  Serial.printf("[LOCKER] Locker %u LOCKED (awaiting app-generated single-use PIN)\n", u.id);
  emitStateChange(u);
}

void LockerManager::unlockLocker(LockerUnit& u, uint32_t nowMs) {
  clearOtp(u);
  u.state = LockerState::UNLOCKED_WAIT_OPEN;
  persistIfChanged(u);

  startServoPulse(u, u.servoCfg.unlockUs, u.servoCfg.unlockMs, ServoAction::MOVING_UNLOCK, nowMs);
  Serial.printf("[LOCKER] Locker %u UNLOCKED -> UNLOCKED_WAIT_OPEN\n", u.id);
  emitStateChange(u);
}

void LockerManager::handleDoorTransition(LockerUnit& u, bool closed, uint32_t nowMs) {
  if (!closed) {
    // Door physically opened.
    if (u.state == LockerState::LOCKED) {
      clearOtp(u);
      u.state = LockerState::OPEN;
      persistIfChanged(u);

      // Do NOT trigger a blind 360-degree servo sweep on tamper.
      // If a lock sweep was still running, stop and detach immediately.
      if (u.servoAction == ServoAction::MOVING_LOCK ||
          u.servoAction == ServoAction::MOVING_UNLOCK ||
          u.servoAction == ServoAction::MOVING_TEST) {
        abortServoToStop(u, nowMs);
      }

      Serial.printf("[TAMPER] Locker %u opened while LOCKED (OTP invalidated)\n", u.id);
      emitTamperAlertIfAllowed(u, false, nowMs);
    } else if (u.state == LockerState::UNLOCKED_WAIT_OPEN) {
      clearOtp(u);
      u.state = LockerState::OPEN;
      persistIfChanged(u);
      Serial.printf("[LOCKER] Locker %u opened (re-armed for next close)\n", u.id);
      emitStateChange(u);
    }
    return;
  }

  // Door physically closed.
  if (u.state == LockerState::OPEN) {
    lockWithoutOtp(u, nowMs);
  }
  // If UNLOCKED_WAIT_OPEN, stay UNLOCKED_WAIT_OPEN until user opens & re-closes.
}

void LockerManager::startServoPulse(LockerUnit& u, uint16_t pulseUs, uint32_t durationMs,
                                    ServoAction action, uint32_t nowMs) {
  const uint16_t safeUs = static_cast<uint16_t>(constrain(pulseUs, SERVO_MIN_US, SERVO_MAX_US));
  const uint32_t safeMs = (durationMs == 0) ? 1UL :
                          ((durationMs > SERVO_MAX_TEST_MS) ? SERVO_MAX_TEST_MS : durationMs);

  if (!u.servo.attached()) {
    u.servo.setPeriodHertz(SERVO_PWM_HZ);
    u.servo.attach(u.servoCfg.pin, SERVO_MIN_US, SERVO_MAX_US);
  }
  u.servo.writeMicroseconds(safeUs);
  u.currentPulseUs = safeUs;
  u.servoAction = action;
  u.servoUntilMs = nowMs + safeMs;
}

void LockerManager::abortServoToStop(LockerUnit& u, uint32_t nowMs) {
  if (u.servoAction == ServoAction::IDLE) {
    return;
  }
  if (u.servo.attached()) {
    u.servo.writeMicroseconds(u.servoCfg.stopUs);
  }
  u.currentPulseUs = u.servoCfg.stopUs;
  u.servoAction = ServoAction::STOPPING;
  u.servoUntilMs = nowMs + SERVO_STOP_SETTLE_MS;
}

void LockerManager::updateServo(LockerUnit& u, uint32_t nowMs) {
  if (u.servoAction == ServoAction::IDLE) {
    return;
  }
  if (static_cast<int32_t>(nowMs - u.servoUntilMs) < 0) {
    return;
  }
  if (u.servoAction == ServoAction::STOPPING) {
    if (u.servo.attached()) {
      u.servo.detach();
    }
    u.servoAction = ServoAction::IDLE;
    u.currentPulseUs = u.servoCfg.stopUs;
    return;
  }
  // Movement pulse elapsed -> send active neutral brake before detach().
  abortServoToStop(u, nowMs);
}

void LockerManager::update(uint32_t nowMs) {
  for (uint8_t i = 0; i < LOCKER_COUNT; ++i) {
    LockerUnit& u = _units[i];
    updateServo(u, nowMs);

    if (u.state == LockerState::LOCKED && u.hasOtp && u.hasOtpExpiry &&
        static_cast<int32_t>(nowMs - u.otpExpiresAtMs) >= 0) {
      clearOtp(u);
      persistIfChanged(u);
      Serial.printf("[LOCKER] Locker %u single-use PIN expired\n", u.id);
      if (_onOtpExpired) {
        _onOtpExpired(u.id);
      }
    }

    const bool rawClosed = readDoorClosedRaw(u.doorPin);
    if (rawClosed != u.rawClosed) {
      u.rawClosed = rawClosed;
      u.rawChangedMs = nowMs;
    }

    if (static_cast<uint32_t>(nowMs - u.rawChangedMs) >= DOOR_DEBOUNCE_MS) {
      if (!u.bootResolved) {
        u.debouncedClosed = u.rawClosed;
        resolveBootRecovery(u, nowMs);
      } else if (u.rawClosed != u.debouncedClosed) {
        u.debouncedClosed = u.rawClosed;
        handleDoorTransition(u, u.debouncedClosed, nowMs);
      }
    }
  }
}

bool LockerManager::validateCode(const char* code, bool allowMasterPin,
                                 uint8_t& outUnlockedMask, uint32_t nowMs) {
  outUnlockedMask = 0;
  if (!isFourDigits(code) || !isBootReady()) {
    return false;
  }

  // Check active single-use OTPs on LOCKED compartments first.
  for (uint8_t i = 0; i < LOCKER_COUNT; ++i) {
    LockerUnit& u = _units[i];
    if (u.state == LockerState::LOCKED && u.hasOtp && constantTimeEquals4(code, u.otp)) {
      unlockLocker(u, nowMs);
      outUnlockedMask |= static_cast<uint8_t>(1U << i);
      return true;
    }
  }

  // Optional MASTER_PIN unlocks all currently LOCKED compartments.
  if (allowMasterPin && _masterPinValid && constantTimeEquals4(code, _masterPin)) {
    for (uint8_t i = 0; i < LOCKER_COUNT; ++i) {
      if (_units[i].state == LockerState::LOCKED) {
        unlockLocker(_units[i], nowMs);
        outUnlockedMask |= static_cast<uint8_t>(1U << i);
      }
    }
    Serial.printf("[AUTH] MASTER_PIN accepted (unlocked mask=0x%02X)\n", outUnlockedMask);
    return true;
  }

  return false;
}

bool LockerManager::unlockLockerById(uint8_t lockerId, uint32_t nowMs, const char*& outErrorCode) {
  outErrorCode = nullptr;
  if (!isBootReady()) {
    outErrorCode = "BOOT_NOT_READY";
    return false;
  }
  if (lockerId < 1 || lockerId > LOCKER_COUNT) {
    outErrorCode = "INVALID_LOCKER_ID";
    return false;
  }
  LockerUnit& u = _units[lockerId - 1];
  if (u.state != LockerState::LOCKED) {
    outErrorCode = "LOCKER_NOT_LOCKED";
    return false;
  }
  unlockLocker(u, nowMs);
  return true;
}

bool LockerManager::unlockAllLocked(uint32_t nowMs, uint8_t& outUnlockedMask, const char*& outErrorCode) {
  outUnlockedMask = 0;
  outErrorCode = nullptr;
  if (!isBootReady()) {
    outErrorCode = "BOOT_NOT_READY";
    return false;
  }
  for (uint8_t i = 0; i < LOCKER_COUNT; ++i) {
    if (_units[i].state == LockerState::LOCKED) {
      unlockLocker(_units[i], nowMs);
      outUnlockedMask |= static_cast<uint8_t>(1U << i);
    }
  }
  return true;
}

bool LockerManager::setCloudOtp(uint8_t lockerId, const char* otp, uint32_t ttlSec,
                                uint32_t nowMs, const char*& outErrorCode) {
  outErrorCode = nullptr;
  if (!isBootReady()) {
    outErrorCode = "BOOT_NOT_READY";
    return false;
  }
  if (lockerId < 1 || lockerId > LOCKER_COUNT) {
    outErrorCode = "INVALID_LOCKER_ID";
    return false;
  }
  if (!isFourDigits(otp)) {
    outErrorCode = "INVALID_OTP";
    return false;
  }
  if (_masterPinValid && constantTimeEquals4(otp, _masterPin)) {
    outErrorCode = "INVALID_OTP";
    return false;
  }

  LockerUnit& u = _units[lockerId - 1];
  if (u.state != LockerState::LOCKED) {
    outErrorCode = "LOCKER_NOT_LOCKED";
    return false;
  }

  for (uint8_t i = 0; i < LOCKER_COUNT; ++i) {
    if (i != (lockerId - 1) && _units[i].hasOtp && constantTimeEquals4(otp, _units[i].otp)) {
      outErrorCode = "OTP_COLLISION";
      return false;
    }
  }

  const uint32_t effectiveTtlSec = (ttlSec == 0 || ttlSec > 3600UL) ? DEFAULT_CLOUD_OTP_TTL_SEC : ttlSec;
  memcpy(u.otp, otp, 5);
  u.hasOtp = true;
  u.hasOtpExpiry = true;
  u.otpExpiresAtMs = nowMs + (effectiveTtlSec * 1000UL);
  persistIfChanged(u);

  Serial.printf("[LOCKER] Locker %u cloud single-use PIN set (OTP: %s, ttl=%lus)\n",
                u.id, SERIAL_LOG_OTP ? u.otp : "****",
                static_cast<unsigned long>(effectiveTtlSec));
  return true;
}

LockerState LockerManager::getState(uint8_t lockerId) const {
  if (lockerId < 1 || lockerId > LOCKER_COUNT) {
    return LockerState::OPEN;
  }
  return _units[lockerId - 1].state;
}

void LockerManager::copyOtp(uint8_t lockerId, char outOtp[5]) const {
  if (outOtp == nullptr) {
    return;
  }
  if (lockerId < 1 || lockerId > LOCKER_COUNT) {
    outOtp[0] = '\0';
    return;
  }
  const LockerUnit& u = _units[lockerId - 1];
  if (u.hasOtp) {
    memcpy(outOtp, u.otp, 5);
  } else {
    outOtp[0] = '\0';
  }
}

bool LockerManager::isAnyServoActive() const {
  for (uint8_t i = 0; i < LOCKER_COUNT; ++i) {
    if (_units[i].servoAction != ServoAction::IDLE) {
      return true;
    }
  }
  return false;
}

void LockerManager::stopAllServos(uint32_t nowMs) {
  for (uint8_t i = 0; i < LOCKER_COUNT; ++i) {
    abortServoToStop(_units[i], nowMs);
  }
  Serial.println(F("[SERVO] Stop issued for all compartments."));
}

bool LockerManager::testServo(uint8_t lockerId, bool lockDir, uint32_t durationMs, uint32_t nowMs) {
  if (lockerId < 1 || lockerId > LOCKER_COUNT) {
    return false;
  }
  LockerUnit& u = _units[lockerId - 1];
  const uint16_t pulseUs = lockDir ? u.servoCfg.lockUs : u.servoCfg.unlockUs;
  const uint32_t dur = (durationMs == 0)
                           ? (lockDir ? u.servoCfg.lockMs : u.servoCfg.unlockMs)
                           : durationMs;
  startServoPulse(u, pulseUs, dur, ServoAction::MOVING_TEST, nowMs);
  Serial.printf("[SERVO] Test L%u %s: %uus for %lums\n",
                lockerId, lockDir ? "LOCK" : "UNLOCK", pulseUs,
                static_cast<unsigned long>((dur > SERVO_MAX_TEST_MS) ? SERVO_MAX_TEST_MS : dur));
  return true;
}

bool LockerManager::pulseServo(uint8_t lockerId, uint16_t pulseUs, uint32_t durationMs, uint32_t nowMs) {
  if (lockerId < 1 || lockerId > LOCKER_COUNT) {
    return false;
  }
  if (pulseUs < SERVO_MIN_US || pulseUs > SERVO_MAX_US || durationMs == 0) {
    return false;
  }
  LockerUnit& u = _units[lockerId - 1];
  const uint32_t clamped = (durationMs > SERVO_MAX_TEST_MS) ? SERVO_MAX_TEST_MS : durationMs;
  startServoPulse(u, pulseUs, clamped, ServoAction::MOVING_TEST, nowMs);
  Serial.printf("[SERVO] Pulse L%u: %uus for %lums\n",
                lockerId, pulseUs, static_cast<unsigned long>(clamped));
  return true;
}

void LockerManager::printServoStatus() const {
  Serial.println(F("--- 360-deg Servo Status ---"));
  for (uint8_t i = 0; i < LOCKER_COUNT; ++i) {
    const LockerUnit& u = _units[i];
    Serial.printf("  L%u (GPIO %u): %s pulse=%uus | stop=%u lock=%u(%lums) unlock=%u(%lums)\n",
                  u.id, u.servoCfg.pin, servoActionToString(u.servoAction), u.currentPulseUs,
                  u.servoCfg.stopUs, u.servoCfg.lockUs, static_cast<unsigned long>(u.servoCfg.lockMs),
                  u.servoCfg.unlockUs, static_cast<unsigned long>(u.servoCfg.unlockMs));
  }
}

bool LockerManager::clearPersistedState(uint8_t target) {
  if (target > LOCKER_COUNT) {
    return false;
  }
  if (!_prefs.begin(LOCKER_NVS_NAMESPACE, false)) {
    Serial.println(F("[NVS] ERROR: Failed to open locker_state for clear"));
    return false;
  }
  bool ok = true;
  for (uint8_t i = 0; i < LOCKER_COUNT; ++i) {
    if (target == 0 || target == _units[i].id) {
      if (_prefs.isKey(_units[i].nvsKey)) {
        ok = _prefs.remove(_units[i].nvsKey) && ok;
      }
      _units[i].hasSaved = false;
      _units[i].savedHasOtp = false;
      memset(_units[i].savedOtp, 0, sizeof(_units[i].savedOtp));
      Serial.printf("[NVS] Cleared saved state for Locker %u\n", _units[i].id);
    }
  }
  _prefs.end();
  Serial.println(F("[NVS] Note: reboot to re-run boot recovery from cleared NVS."));
  return ok;
}

void LockerManager::printStatus(bool revealOtp) const {
  Serial.println(F("--- Locker Status ---"));
  Serial.printf("  Boot Ready : %s | MASTER_PIN: %s\n",
                isBootReady() ? "YES" : "PENDING(debounce)",
                _masterPinValid ? "enabled" : "disabled");
  for (uint8_t i = 0; i < LOCKER_COUNT; ++i) {
    const LockerUnit& u = _units[i];
    const PersistedLockerData nvs = const_cast<LockerManager*>(this)->loadRecord(u.nvsKey);
    const char* otpText = u.hasOtp ? (revealOtp ? u.otp : "****") : "none";
    const char* nvsOtpText = (nvs.valid && nvs.hasOtp) ? (revealOtp ? nvs.otp : "****") : "none";

    Serial.printf("  L%u: live=%s door=%s otp=%s | nvs=%s nvsOtp=%s | servo=%s\n",
                  u.id,
                  stateToString(u.state),
                  u.debouncedClosed ? "CLOSED" : "OPEN",
                  otpText,
                  nvs.valid ? stateToString(nvs.state) : "NONE",
                  nvsOtpText,
                  servoActionToString(u.servoAction));
  }
}
