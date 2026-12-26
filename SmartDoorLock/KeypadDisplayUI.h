#pragma once

#include <Arduino.h>
#include <I2CKeyPad.h>
#include <TM1637Display.h>
#include <functional>
#include "config.h"

class KeypadDisplayUI {
public:
  // Returns true if code unlocked compartment(s) or matched MASTER_PIN.
  // outUnlockedMask sets bit 0 for Locker 1, bit 1 for Locker 2.
  using CodeSubmitCallback = std::function<bool(const char* code, bool duringLockout, uint8_t& outUnlockedMask)>;
  using PortalHoldCallback = std::function<void()>;
  using LockoutCallback = std::function<void(uint8_t attempts, uint32_t lockoutSec)>;

  KeypadDisplayUI() = default;

  void begin(uint8_t keypadAddr,
             bool keypadPresent,
             CodeSubmitCallback onSubmit,
             PortalHoldCallback onPortalHold,
             LockoutCallback onLockout);

  void update(uint32_t nowMs);

  void showBanner(const char* tag4, uint32_t durationMs = UI_BANNER_MS, bool blink = false);
  void clearLockout();
  bool isLockedOut() const { return _lockoutActive; }
  uint32_t getLockoutRemainingSec(uint32_t nowMs) const;
  uint8_t getFailedAttempts() const { return _failedAttempts; }
  void printStatus(uint32_t nowMs) const;

private:
  void pollKeypad(uint32_t nowMs);
  void handleKeyDown(char key, uint32_t nowMs);
  void handleKeyRelease(char key, uint32_t nowMs);
  void submitCode(uint32_t nowMs);
  void clearBuffer();
  void renderInput();
  void renderCountdown(uint16_t sec);
  void renderText(const char text[5]);
  static uint8_t encodeChar(char c, TM1637Display& disp);

  TM1637Display _display{TM1637_CLK_PIN, TM1637_DIO_PIN};
  I2CKeyPad* _keypad = nullptr;
  char _keyMap[19] = KEYPAD_KEYMAP_DEFAULT;
  bool _keypadReady = false;
  uint8_t _keypadAddr = KEYPAD_I2C_ADDR_DEFAULT;

  CodeSubmitCallback _onSubmit;
  PortalHoldCallback _onPortalHold;
  LockoutCallback _onLockout;

  // Debounce & press/hold tracking
  uint32_t _lastPollMs = 0;
  uint8_t _lastRawKey = I2C_KEYPAD_NOKEY;
  uint8_t _stableRawKey = I2C_KEYPAD_NOKEY;
  uint32_t _rawChangedMs = 0;

  bool _dDown = false;
  bool _dHoldFired = false;
  uint32_t _dDownMs = 0;

  // Input buffer (4 digits + NUL)
  char _inputBuf[5]{};
  uint8_t _inputLen = 0;

  // Non-blocking banner override
  bool _bannerActive = false;
  bool _bannerBlink = false;
  bool _bannerBlinkOn = true;
  uint32_t _lastBlinkToggleMs = 0;
  uint32_t _bannerUntilMs = 0;
  char _bannerText[5]{};
  bool _pendingPortalBanner = false;

  // Non-blocking brute-force lockout (RAM-only to avoid NVS wear)
  uint8_t _failedAttempts = 0;
  bool _lockoutActive = false;
  uint32_t _lockoutUntilMs = 0;
  uint16_t _lastShownSec = 0xFFFF;
};
