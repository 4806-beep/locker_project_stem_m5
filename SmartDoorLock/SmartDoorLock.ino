#include <Arduino.h>
#include <WiFi.h>
#include <Wire.h>
#include <cstdlib>
#include <cstring>

#include "config.h"
#include "KeypadDisplayUI.h"
#include "LockerManager.h"
#include "SupabaseSyncClient.h"
#include "LockerWifi.h"

namespace {

LockerWifi gWifi;
SupabaseSyncClient gCloud;
LockerManager gLockers;
KeypadDisplayUI gUi;

char gCliBuf[96]{};
size_t gCliLen = 0;
uint32_t gLastHeartbeatMs = 0;
bool gInitialHeartbeatSent = false;

void enqueueSnapshotHeartbeat(uint32_t nowMs) {
  char l1Otp[5]{};
  char l2Otp[5]{};
  gLockers.copyOtp(1, l1Otp);
  gLockers.copyOtp(2, l2Otp);

  const char* l1State = LockerManager::stateToCloudString(gLockers.getState(1));
  const char* l2State = LockerManager::stateToCloudString(gLockers.getState(2));
  const uint32_t lockoutSec = gUi.getLockoutRemainingSec(nowMs);
  const int32_t rssi = gWifi.isConnected() ? WiFi.RSSI() : 0;

  gCloud.enqueueHeartbeat(l1State, l1Otp, l2State, l2Otp, lockoutSec, rssi);
}

bool handleCloudCommand(const CloudCommand& cmd, const char*& outErrorCode) {
  const uint32_t now = millis();
  switch (cmd.type) {
    case CloudCommandType::UNLOCK: {
      if (!gLockers.unlockLockerById(cmd.lockerId, now, outErrorCode)) {
        return false;
      }
      gUi.showBanner(cmd.lockerId == 1 ? "oP-1" : "oP-2");
      return true;
    }
    case CloudCommandType::UNLOCK_ALL: {
      uint8_t mask = 0;
      if (!gLockers.unlockAllLocked(now, mask, outErrorCode)) {
        return false;
      }
      if (mask == 0x01) {
        gUi.showBanner("oP-1");
      } else if (mask == 0x02) {
        gUi.showBanner("oP-2");
      } else if (mask == 0x03) {
        gUi.showBanner("oP-A");
      }
      return true;
    }
    case CloudCommandType::CLEAR_LOCKOUT: {
      gUi.clearLockout();
      return true;
    }
    case CloudCommandType::SERVO_TEST: {
      if (cmd.lockerId < 1 || cmd.lockerId > LOCKER_COUNT ||
          cmd.pulseUs < SERVO_MIN_US || cmd.pulseUs > SERVO_MAX_US ||
          cmd.durationMs == 0 || cmd.durationMs > SERVO_MAX_TEST_MS) {
        outErrorCode = "INVALID_SERVO_PARAMS";
        return false;
      }
      if (!gLockers.pulseServo(cmd.lockerId, cmd.pulseUs, cmd.durationMs, now)) {
        outErrorCode = "SERVO_TEST_FAILED";
        return false;
      }
      return true;
    }
    case CloudCommandType::SERVO_STOP: {
      gLockers.stopAllServos(now);
      return true;
    }
    case CloudCommandType::SET_OTP: {
      return gLockers.setCloudOtp(cmd.lockerId, cmd.otp, cmd.ttlSec, now, outErrorCode);
    }
    default:
      outErrorCode = "UNKNOWN_COMMAND";
      return false;
  }
}

uint8_t scanI2cBus(bool verbose) {
  uint8_t foundAddr = 0;
  bool defaultFound = false;
  uint8_t count = 0;

  if (verbose) {
    Serial.println(F("[I2C] Scanning bus..."));
  }
  for (uint8_t addr = 0x08; addr <= 0x77; ++addr) {
    Wire.beginTransmission(addr);
    if (Wire.endTransmission() == 0) {
      count++;
      if (verbose) {
        Serial.printf("  - Found device at 0x%02X\n", addr);
      }
      if (addr == KEYPAD_I2C_ADDR_DEFAULT) {
        defaultFound = true;
        foundAddr = addr;
      } else if (!defaultFound && foundAddr == 0 &&
                 ((addr >= 0x20 && addr <= 0x27) || (addr >= 0x38 && addr <= 0x3F))) {
        foundAddr = addr;
      }
    }
  }
  if (verbose) {
    Serial.printf("[I2C] Scan complete: %u device(s) found.\n", count);
  }
  return defaultFound ? KEYPAD_I2C_ADDR_DEFAULT : foundAddr;
}

void printCliHelp() {
  Serial.println(F("=== SmartDoorLock Serial CLI (115200) ==="));
  Serial.println(F("  help                              Show this command list"));
  Serial.println(F("  locker status                     Show live/NVS state & lockout"));
  Serial.println(F("  locker clear <1|2|all>            Erase saved NVS state"));
  Serial.println(F("  servo status                      Show 360-deg servo FSM & calibration"));
  Serial.println(F("  servo stop                        Stop & detach both servos"));
  Serial.println(F("  servo test <1|2> <lock|unlock> [ms]"));
  Serial.println(F("  servo pulse <1|2> <us> <ms>       Raw calibration pulse (500-2500us)"));
  Serial.println(F("  wifi status                       Show Wi-Fi & portal status"));
  Serial.println(F("  wifi portal                       Start captive portal"));
  Serial.println(F("  wifi stop                         Stop captive portal"));
  Serial.println(F("  wifi clear                        Clear saved Wi-Fi credentials"));
  Serial.println(F("  cloud status                      Show Supabase sync queue & stats"));
  Serial.println(F("  cloud sync                        Enqueue state heartbeat & poll now"));
  Serial.println(F("  i2c scan                          Re-scan I2C bus"));
  Serial.println(F("  reboot                            Restart ESP32"));
}

void processCliLine(char* line) {
  while (*line == ' ' || *line == '\t') {
    line++;
  }
  size_t len = strlen(line);
  while (len > 0 && (line[len - 1] == ' ' || line[len - 1] == '\t')) {
    line[--len] = '\0';
  }
  if (len == 0) {
    return;
  }

  char* tokens[6]{};
  uint8_t argc = 0;
  char* tok = strtok(line, " \t");
  while (tok != nullptr && argc < 6) {
    tokens[argc++] = tok;
    tok = strtok(nullptr, " \t");
  }
  if (argc == 0) {
    return;
  }

  const uint32_t now = millis();

  if (strcasecmp(tokens[0], "help") == 0) {
    printCliHelp();
    return;
  }

  if (strcasecmp(tokens[0], "locker") == 0 && argc >= 2) {
    if (strcasecmp(tokens[1], "status") == 0) {
      gLockers.printStatus(SERIAL_LOG_OTP);
      gUi.printStatus(now);
      return;
    }
    if (strcasecmp(tokens[1], "clear") == 0 && argc >= 3) {
      if (strcasecmp(tokens[2], "all") == 0) {
        gLockers.clearPersistedState(0);
      } else if (strcmp(tokens[2], "1") == 0) {
        gLockers.clearPersistedState(1);
      } else if (strcmp(tokens[2], "2") == 0) {
        gLockers.clearPersistedState(2);
      } else {
        Serial.println(F("Usage: locker clear <1|2|all>"));
      }
      return;
    }
  }

  if (strcasecmp(tokens[0], "servo") == 0 && argc >= 2) {
    if (strcasecmp(tokens[1], "status") == 0) {
      gLockers.printServoStatus();
      return;
    }
    if (strcasecmp(tokens[1], "stop") == 0) {
      gLockers.stopAllServos(now);
      return;
    }
    if (strcasecmp(tokens[1], "test") == 0 && argc >= 4) {
      const uint8_t id = static_cast<uint8_t>(strtoul(tokens[2], nullptr, 10));
      const bool isLock = (strcasecmp(tokens[3], "lock") == 0);
      const bool isUnlock = (strcasecmp(tokens[3], "unlock") == 0);
      const uint32_t ms = (argc >= 5) ? static_cast<uint32_t>(strtoul(tokens[4], nullptr, 10)) : 0;
      if ((isLock || isUnlock) && gLockers.testServo(id, isLock, ms, now)) {
        return;
      }
      Serial.println(F("Usage: servo test <1|2> <lock|unlock> [ms]"));
      return;
    }
    if (strcasecmp(tokens[1], "pulse") == 0 && argc >= 5) {
      const uint8_t id = static_cast<uint8_t>(strtoul(tokens[2], nullptr, 10));
      const uint16_t us = static_cast<uint16_t>(strtoul(tokens[3], nullptr, 10));
      const uint32_t ms = static_cast<uint32_t>(strtoul(tokens[4], nullptr, 10));
      if (gLockers.pulseServo(id, us, ms, now)) {
        return;
      }
      Serial.printf("Usage: servo pulse <1|2> <%d-%d> <1-%lu>\n",
                    SERVO_MIN_US, SERVO_MAX_US, static_cast<unsigned long>(SERVO_MAX_TEST_MS));
      return;
    }
  }

  if (strcasecmp(tokens[0], "wifi") == 0 && argc >= 2) {
    if (strcasecmp(tokens[1], "status") == 0) {
      gWifi.printStatus();
      return;
    }
    if (strcasecmp(tokens[1], "portal") == 0) {
      gWifi.startPortal();
      return;
    }
    if (strcasecmp(tokens[1], "stop") == 0) {
      gWifi.stopPortal();
      return;
    }
    if (strcasecmp(tokens[1], "clear") == 0) {
      gWifi.clearCredentials();
      return;
    }
  }

  if (strcasecmp(tokens[0], "cloud") == 0 && argc >= 2) {
    if (strcasecmp(tokens[1], "status") == 0) {
      gCloud.printStatus();
      return;
    }
    if (strcasecmp(tokens[1], "sync") == 0) {
      enqueueSnapshotHeartbeat(now);
      gCloud.requestImmediateSync();
      Serial.println(F("[CLOUD] Requested immediate heartbeat & command poll."));
      return;
    }
  }

  if (strcasecmp(tokens[0], "i2c") == 0 && argc >= 2 && strcasecmp(tokens[1], "scan") == 0) {
    scanI2cBus(true);
    return;
  }

  if (strcasecmp(tokens[0], "reboot") == 0) {
    Serial.println(F("[SYS] Rebooting..."));
    Serial.flush();
    ESP.restart();
    return;
  }

  Serial.println(F("[CLI] Unknown command. Type 'help' for usage."));
}

void handleSerialCli() {
  while (Serial.available() > 0) {
    const char c = static_cast<char>(Serial.read());
    if (c == '\r' || c == '\n') {
      if (gCliLen > 0) {
        gCliBuf[gCliLen] = '\0';
        processCliLine(gCliBuf);
        gCliLen = 0;
      }
    } else if (gCliLen < sizeof(gCliBuf) - 1) {
      gCliBuf[gCliLen++] = c;
    }
  }
}

}  // namespace

void setup() {
  Serial.begin(115200);
  Serial.println();
  Serial.println(F("========================================"));
  Serial.println(F("  SmartDoorLock — 2-Compartment Locker"));
  Serial.println(F("========================================"));
  if (SERIAL_LOG_OTP) {
    Serial.println(F("[WARN] SERIAL_LOG_OTP=true (bench testing). Set false for deployment!"));
  }

  Wire.begin(I2C_SDA_PIN, I2C_SCL_PIN);
  const uint8_t scannedAddr = KEYPAD_AUTO_SCAN ? scanI2cBus(true) : KEYPAD_I2C_ADDR_DEFAULT;
  const bool keypadPresent = (scannedAddr != 0);
  const uint8_t keypadAddr = keypadPresent ? scannedAddr : KEYPAD_I2C_ADDR_DEFAULT;

  gCloud.begin([]() -> bool { return gWifi.isConnected(); });

  gLockers.begin(
      [](uint8_t lockerId, const char* otp) {
        gCloud.enqueueOtpCreated(lockerId, otp);
      },
      [](uint8_t lockerId, bool onBoot) {
        gCloud.enqueueTamperAlert(lockerId, onBoot);
      },
      [](uint8_t lockerId, LockerState state, const char* otp) {
        gCloud.enqueueLockerState(
            lockerId,
            LockerManager::stateToCloudString(state),
            (state == LockerState::LOCKED) ? otp : "");
      },
      [](uint8_t lockerId) {
        gCloud.enqueueOtpExpired(lockerId);
      });

  gUi.begin(
      keypadAddr,
      keypadPresent,
      [](const char* code, bool duringLockout, uint8_t& outUnlockedMask) -> bool {
        if (!gLockers.isBootReady()) {
          Serial.println(F("[UI] Boot door-switch debounce pending; try again shortly."));
          return false;
        }
        const bool allowMaster = !duringLockout || ALLOW_MASTER_PIN_DURING_LOCKOUT;
        return gLockers.validateCode(code, allowMaster, outUnlockedMask, millis());
      },
      []() {
        gWifi.startPortal();
      },
      [](uint8_t attempts, uint32_t lockoutSec) {
        if (KEYPAD_LOCKOUT_ALERT_CLOUD) {
          gCloud.enqueueLockoutAlert(attempts, lockoutSec);
        }
      });

  gWifi.begin([]() {
    gUi.showBanner("ConF");
  });

  Serial.println(F("[SYS] Ready. Type 'help' for Serial CLI commands."));
}

void loop() {
  const uint32_t now = millis();
  gLockers.update(now);
  gUi.update(now);
  if (!gLockers.isAnyServoActive()) {
    gWifi.update(now);
  }
  gCloud.processPendingCommands(handleCloudCommand);

  if (gLockers.isBootReady() && gWifi.isConnected()) {
    if (!gInitialHeartbeatSent ||
        static_cast<uint32_t>(now - gLastHeartbeatMs) >= CLOUD_HEARTBEAT_INTERVAL_MS) {
      gInitialHeartbeatSent = true;
      gLastHeartbeatMs = now;
      enqueueSnapshotHeartbeat(now);
    }
  }

  handleSerialCli();
}
