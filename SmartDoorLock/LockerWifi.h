#pragma once

#include <Arduino.h>
#include <WiFiManager.h>
#include <functional>
#include "config.h"

// Thin non-blocking wrapper around tzapu/WiFiManager (v2.0.17+).
// Named LockerWifi (not WifiManager) so Windows case-insensitive lookup never
// shadows #include <WiFiManager.h> from the third-party library.
class LockerWifi {
public:
  using PortalCallback = std::function<void()>;

  LockerWifi() = default;

  void begin(PortalCallback onPortalStart = nullptr);
  void update(uint32_t nowMs);

  bool isConnected() const;
  bool isPortalActive() const { return _wasPortalActive; }

  void startPortal();
  void stopPortal();
  void clearCredentials();
  void printStatus();

private:
  void configureWiFiRadio();
  void configureManager();
  bool migrateOrSeedBootstrapCredentials(String& outSsid, String& outPass);
  const char* resolveApPassword() const;

  ::WiFiManager _wm;
  PortalCallback _onPortalStart;
  bool _initialized = false;
  bool _hasCreds = false;
  bool _wasConnected = false;
  bool _wasPortalActive = false;
  bool _saveAttemptPending = false;
  uint32_t _lastReconnectAttemptMs = 0;
};
