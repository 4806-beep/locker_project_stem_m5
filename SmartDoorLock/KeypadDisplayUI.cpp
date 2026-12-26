#include "KeypadDisplayUI.h"

#include <cstring>

static_assert(KEYPAD_AUTO_SUBMIT_4_DIGITS, "# is backspace-only; auto-submit must stay enabled");

uint8_t KeypadDisplayUI::encodeChar(char c, TM1637Display& disp) {
  if (c >= '0' && c <= '9') {
    return disp.encodeDigit(static_cast<uint8_t>(c - '0'));
  }
  switch (c) {
    case '-': return SEG_G;
    case ' ': return 0;
    case 'L': return SEG_D | SEG_E | SEG_F;
    case 'E': return SEG_A | SEG_D | SEG_E | SEG_F | SEG_G;
    case 'r': return SEG_E | SEG_G;
    case 'O': return SEG_A | SEG_B | SEG_C | SEG_D | SEG_E | SEG_F;
    case 'o': return SEG_C | SEG_D | SEG_E | SEG_G;
    case 'P': return SEG_A | SEG_B | SEG_E | SEG_F | SEG_G;
    case 'n': return SEG_C | SEG_E | SEG_G;
    case 'A': return SEG_A | SEG_B | SEG_C | SEG_E | SEG_F | SEG_G;
    case 'C': return SEG_A | SEG_D | SEG_E | SEG_F;
    case 'F': return SEG_A | SEG_E | SEG_F | SEG_G;
    case 'S': return SEG_A | SEG_C | SEG_D | SEG_F | SEG_G;
    case 'U': return SEG_B | SEG_C | SEG_D | SEG_E | SEG_F;
    case 't': return SEG_D | SEG_E | SEG_F | SEG_G;
    default:  return 0;
  }
}

void KeypadDisplayUI::renderText(const char text[5]) {
  uint8_t segs[4]{};
  for (uint8_t i = 0; i < 4; ++i) {
    segs[i] = encodeChar(text[i], _display);
  }
  _display.setSegments(segs, 4, 0);
}

void KeypadDisplayUI::renderInput() {
  char out[5] = {'-', '-', '-', '-', '\0'};
  for (uint8_t i = 0; i < _inputLen && i < 4; ++i) {
    out[i] = KEYPAD_MASK_ECHO ? 'o' : _inputBuf[i];
  }
  renderText(out);
}

void KeypadDisplayUI::renderCountdown(uint16_t sec) {
  const uint16_t clamped = (sec > 99) ? 99 : sec;
  char out[5];
  out[0] = 'L';
  out[1] = '-';
  out[2] = static_cast<char>('0' + (clamped / 10));
  out[3] = static_cast<char>('0' + (clamped % 10));
  out[4] = '\0';
  renderText(out);
}

void KeypadDisplayUI::showBanner(const char* tag4, uint32_t durationMs, bool blink) {
  if (_lockoutActive) {
    if (tag4 != nullptr && strcmp(tag4, "ConF") == 0) {
      _pendingPortalBanner = true;
    }
    return;  // Keep countdown visible during lockout.
  }
  char padded[5] = {' ', ' ', ' ', ' ', '\0'};
  if (tag4 != nullptr) {
    for (uint8_t i = 0; i < 4 && tag4[i] != '\0'; ++i) {
      padded[i] = tag4[i];
    }
  }
  const uint32_t now = millis();
  memcpy(_bannerText, padded, 5);
  _bannerActive = true;
  _bannerBlink = blink;
  _bannerBlinkOn = true;
  _lastBlinkToggleMs = now;
  _bannerUntilMs = now + durationMs;
  renderText(_bannerText);
}

void KeypadDisplayUI::clearLockout() {
  if (!_lockoutActive && _failedAttempts == 0) {
    return;
  }
  _lockoutActive = false;
  _failedAttempts = 0;
  _lastShownSec = 0xFFFF;
  _bannerActive = false;
  _bannerBlink = false;
  clearBuffer();
  Serial.println(F("[LOCKOUT] Cleared."));
  if (_pendingPortalBanner) {
    _pendingPortalBanner = false;
    showBanner("ConF");
  } else {
    renderText("----");
  }
}

void KeypadDisplayUI::clearBuffer() {
  _inputLen = 0;
  memset(_inputBuf, 0, sizeof(_inputBuf));
}

void KeypadDisplayUI::begin(uint8_t keypadAddr,
                            bool keypadPresent,
                            CodeSubmitCallback onSubmit,
                            PortalHoldCallback onPortalHold,
                            LockoutCallback onLockout) {
  _keypadAddr = keypadAddr;
  _onSubmit = std::move(onSubmit);
  _onPortalHold = std::move(onPortalHold);
  _onLockout = std::move(onLockout);

  _display.setBrightness(TM1637_BRIGHTNESS, true);
  renderText("----");

  if (keypadPresent) {
    if (_keypad != nullptr) {
      delete _keypad;
    }
    _keypad = new I2CKeyPad(_keypadAddr);
    if (_keypad->begin() && _keypad->isConnected()) {
      // Manage debounce in our press/release state machine so 'D' 5s hold is rock-solid.
      _keypad->setDebounceThreshold(0);
      _keypad->loadKeyMap(_keyMap);
      _keypadReady = true;
      Serial.printf("[UI] I2CKeyPad ready at 0x%02X ('*'=clear, '#'=backspace, hold 'D' %lus=portal)\n",
                    _keypadAddr, static_cast<unsigned long>(WIFI_PORTAL_HOLD_MS / 1000UL));
    } else {
      _keypadReady = false;
      Serial.printf("[UI][WARN] I2CKeyPad failed to initialize at 0x%02X\n", _keypadAddr);
    }
  } else {
    _keypadReady = false;
    Serial.println(F("[UI][WARN] No PCF8574 keypad detected on I2C; keypad polling disabled."));
  }
}

uint32_t KeypadDisplayUI::getLockoutRemainingSec(uint32_t nowMs) const {
  if (!_lockoutActive) {
    return 0;
  }
  if (static_cast<int32_t>(nowMs - _lockoutUntilMs) >= 0) {
    return 0;
  }
  const uint32_t remMs = _lockoutUntilMs - nowMs;
  return (remMs + 999UL) / 1000UL;
}

void KeypadDisplayUI::submitCode(uint32_t nowMs) {
  if (_inputLen != 4) {
    return;
  }
  char codeCopy[5];
  memcpy(codeCopy, _inputBuf, 5);
  clearBuffer();

  if (_lockoutActive) {
    if (ALLOW_MASTER_PIN_DURING_LOCKOUT && _onSubmit) {
      uint8_t mask = 0;
      if (_onSubmit(codeCopy, true, mask)) {
        _lockoutActive = false;
        _failedAttempts = 0;
        _lastShownSec = 0xFFFF;
        _pendingPortalBanner = false;
        if (mask == 0x01) {
          showBanner("oP-1");
        } else if (mask == 0x02) {
          showBanner("oP-2");
        } else if (mask == 0x03) {
          showBanner("oP-A");
        } else {
          renderText("----");
        }
        return;
      }
    }
    // Never extend/reset lockout timer on extra keypresses.
    Serial.printf("[LOCKOUT] Code rejected (%lus remaining)\n",
                  static_cast<unsigned long>(getLockoutRemainingSec(nowMs)));
    return;
  }

  uint8_t unlockedMask = 0;
  const bool accepted = _onSubmit ? _onSubmit(codeCopy, false, unlockedMask) : false;
  if (accepted) {
    _failedAttempts = 0;
    if (unlockedMask == 0x01) {
      showBanner("oP-1");
    } else if (unlockedMask == 0x02) {
      showBanner("oP-2");
    } else if (unlockedMask == 0x03) {
      showBanner("oP-A");
    } else {
      // MASTER_PIN matched when no locker was LOCKED: stay on "----" so user doesn't think a door unlocked.
      renderText("----");
    }
    return;
  }

  _failedAttempts++;
  if (_failedAttempts >= KEYPAD_MAX_FAILED_ATTEMPTS) {
    _lockoutActive = true;
    _lockoutUntilMs = nowMs + KEYPAD_LOCKOUT_MS;
    _bannerActive = false;
    _bannerBlink = false;
    _lastShownSec = 0xFFFF;
    const uint32_t lockoutSec = (KEYPAD_LOCKOUT_MS + 999UL) / 1000UL;
    Serial.printf("[LOCKOUT] Active for %lus after %u failed attempts\n",
                  static_cast<unsigned long>(lockoutSec), _failedAttempts);
    renderCountdown(static_cast<uint16_t>(lockoutSec));
    _lastShownSec = static_cast<uint16_t>(lockoutSec);
    if (_onLockout) {
      _onLockout(_failedAttempts, lockoutSec);
    }
  } else {
    Serial.printf("[UI] Invalid code (attempt %u/%u)\n",
                  _failedAttempts, KEYPAD_MAX_FAILED_ATTEMPTS);
    showBanner("Err ", UI_BANNER_MS, true);
  }
}

void KeypadDisplayUI::handleKeyDown(char key, uint32_t nowMs) {
  if (key == 'D') {
    // Only arm Wi-Fi portal hold when input buffer is empty.
    if (_inputLen == 0) {
      _dDown = true;
      _dHoldFired = false;
      _dDownMs = nowMs;
    }
    return;
  }

  if (key == '*') {
    if (!_lockoutActive) {
      _bannerActive = false;
      _bannerBlink = false;
      clearBuffer();
      renderText("----");
    }
    return;
  }

  if (key == '#') {
    if (!_lockoutActive && _inputLen > 0) {
      _bannerActive = false;
      _bannerBlink = false;
      _inputBuf[--_inputLen] = '\0';
      renderInput();
    }
    return;
  }

  if (key >= '0' && key <= '9') {
    if (_lockoutActive && !ALLOW_MASTER_PIN_DURING_LOCKOUT) {
      Serial.printf("[LOCKOUT] Ignored keypress (%lus remaining)\n",
                    static_cast<unsigned long>(getLockoutRemainingSec(nowMs)));
      return;
    }
    if (_bannerActive) {
      _bannerActive = false;
      _bannerBlink = false;
    }
    if (_inputLen < 4) {
      _inputBuf[_inputLen++] = key;
      _inputBuf[_inputLen] = '\0';
      if (!_lockoutActive) {
        renderInput();
      }
    }
    if (KEYPAD_AUTO_SUBMIT_4_DIGITS && _inputLen == 4) {
      submitCode(nowMs);
    }
    return;
  }
}

void KeypadDisplayUI::handleKeyRelease(char key, uint32_t nowMs) {
  (void)nowMs;
  if (key == 'D') {
    _dDown = false;
    _dHoldFired = false;
  }
}

void KeypadDisplayUI::pollKeypad(uint32_t nowMs) {
  if (!_keypadReady || _keypad == nullptr) {
    return;
  }
  if (static_cast<uint32_t>(nowMs - _lastPollMs) < KEYPAD_POLL_MS) {
    return;
  }
  _lastPollMs = nowMs;

  const uint8_t raw = _keypad->getKey();
  // Ignore transient threshold or I2C read failure without corrupting hold state.
  if (raw == I2C_KEYPAD_THRESHOLD || raw == I2C_KEYPAD_FAIL) {
    return;
  }

  if (raw != _lastRawKey) {
    _lastRawKey = raw;
    _rawChangedMs = nowMs;
  }

  if (raw != _stableRawKey && static_cast<uint32_t>(nowMs - _rawChangedMs) >= KEYPAD_DEBOUNCE_MS) {
    const uint8_t prev = _stableRawKey;
    _stableRawKey = raw;

    if (prev < 16) {
      handleKeyRelease(_keyMap[prev], nowMs);
    }
    if (_stableRawKey < 16) {
      handleKeyDown(_keyMap[_stableRawKey], nowMs);
    }
  }

  // Long-press 'D' (with empty buffer) triggers Wi-Fi captive portal.
  // During active lockout, portal starts in background while L-XX remains visible until expiry.
  if (_dDown && !_dHoldFired && _inputLen == 0 &&
      static_cast<uint32_t>(nowMs - _dDownMs) >= WIFI_PORTAL_HOLD_MS) {
    _dHoldFired = true;
    Serial.println(F("[UI] 'D' held 5s -> starting Wi-Fi captive portal"));
    if (_lockoutActive) {
      _pendingPortalBanner = true;
    } else {
      showBanner("ConF");
    }
    if (_onPortalHold) {
      _onPortalHold();
    }
  }
}

void KeypadDisplayUI::update(uint32_t nowMs) {
  pollKeypad(nowMs);

  if (_lockoutActive) {
    if (static_cast<int32_t>(nowMs - _lockoutUntilMs) >= 0) {
      _lockoutActive = false;
      _failedAttempts = 0;
      _lastShownSec = 0xFFFF;
      clearBuffer();
      _bannerActive = false;
      _bannerBlink = false;
      Serial.println(F("[LOCKOUT] Expired; keypad unlocked."));
      if (_pendingPortalBanner) {
        _pendingPortalBanner = false;
        showBanner("ConF");
      } else {
        renderText("----");
      }
    } else {
      const uint16_t sec = static_cast<uint16_t>(getLockoutRemainingSec(nowMs));
      if (sec != _lastShownSec) {
        _lastShownSec = sec;
        renderCountdown(sec);
      }
    }
    return;
  }

  if (_bannerActive) {
    if (static_cast<int32_t>(nowMs - _bannerUntilMs) >= 0) {
      _bannerActive = false;
      _bannerBlink = false;
      renderInput();
    } else if (_bannerBlink &&
               static_cast<uint32_t>(nowMs - _lastBlinkToggleMs) >= UI_ERR_BLINK_MS) {
      _lastBlinkToggleMs = nowMs;
      _bannerBlinkOn = !_bannerBlinkOn;
      renderText(_bannerBlinkOn ? _bannerText : "    ");
    }
  }
}

void KeypadDisplayUI::printStatus(uint32_t nowMs) const {
  Serial.printf("  Keypad: %s (0x%02X) | failed=%u/%u | lockout=%s (%lus left)\n",
                _keypadReady ? "ready" : "missing",
                _keypadAddr,
                _failedAttempts,
                KEYPAD_MAX_FAILED_ATTEMPTS,
                _lockoutActive ? "ACTIVE" : "inactive",
                static_cast<unsigned long>(getLockoutRemainingSec(nowMs)));
}
