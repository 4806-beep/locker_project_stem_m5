#include "LockerWifi.h"

#include <Preferences.h>
#include <WiFi.h>
#include <cstring>

namespace {

const IPAddress PORTAL_AP_IP(192, 168, 4, 1);
const IPAddress PORTAL_AP_GW(192, 168, 4, 1);
const IPAddress PORTAL_AP_SUBNET(255, 255, 255, 0);

void handleBlockedOta(WebServer* server) {
  if (server != nullptr) {
    server->send(403, "text/plain; charset=utf-8",
                 F("OTA upload via captive portal is disabled."));
  }
}

}  // namespace

const char* LockerWifi::resolveApPassword() const {
  const size_t pwLen = strlen(AP_PORTAL_PASSWORD);
  if (pwLen == 0) {
    return nullptr;
  }
  if (pwLen < 8 || pwLen > 63) {
    Serial.println(F("[WIFI][WARN] AP_PORTAL_PASSWORD must be 8-63 chars; falling back to open SoftAP."));
    return nullptr;
  }
  return AP_PORTAL_PASSWORD;
}

void LockerWifi::configureWiFiRadio() {
  // Ensure Wi-Fi driver is initialized before calling getWiFiIsSaved() or sleep settings.
  WiFi.mode(WIFI_STA);
  WiFi.setHostname(WIFI_HOSTNAME);
  WiFi.setSleep(false);
  WiFi.setScanMethod(WIFI_ALL_CHANNEL_SCAN);
  WiFi.setSortMethod(WIFI_CONNECT_AP_BY_SIGNAL);
  WiFi.setAutoReconnect(true);
}

void LockerWifi::configureManager() {
  // WM_DEBUG_VERBOSE logs disconnect reason codes without printing STA/AP passwords.
  _wm.setDebugOutput(true, WM_DEBUG_VERBOSE);
  _wm.setHostname(WIFI_HOSTNAME);
  _wm.setTitle(F("SmartLocker Wi-Fi Setup"));
  _wm.setAPStaticIPConfig(PORTAL_AP_IP, PORTAL_AP_GW, PORTAL_AP_SUBNET);

  _wm.setConfigPortalBlocking(false);
  _wm.setCleanConnect(true);
  _wm.setConnectRetries(WIFI_CONNECT_RETRIES);
  _wm.setConnectTimeout(WIFI_CONNECT_TIMEOUT_SEC);
  _wm.setSaveConnectTimeout(WIFI_SAVE_CONNECT_TIMEOUT_SEC);
  _wm.setConfigPortalTimeout(WIFI_PORTAL_TIMEOUT_MS / 1000UL);
  _wm.setBreakAfterConfig(false);
  _wm.setEnableConfigPortal(WIFI_PORTAL_AUTO_ON_NO_CREDS);
  _wm.setDisableConfigPortal(true);
  _wm.setWiFiAutoReconnect(true);
  _wm.setRestorePersistent(false);
  _wm.setRemoveDuplicateAPs(true);
  _wm.setMinimumSignalQuality(8);

  // Security: hide OTA menu item and block /update and /u endpoints on the setup AP.
  const char* portalMenu[] = {"wifi", "info", "exit"};
  _wm.setMenu(portalMenu, 3);
  _wm.setShowInfoUpdate(false);
  _wm.setWebServerCallback([this]() {
    WebServer* srv = _wm.server.get();
    if (srv == nullptr) {
      return;
    }
    srv->on("/update", HTTP_ANY, [srv]() { handleBlockedOta(srv); });
    srv->on("/u", HTTP_ANY, [srv]() { handleBlockedOta(srv); });
  });

  _wm.setAPCallback([this](::WiFiManager* mgr) {
    (void)mgr;
    _wasPortalActive = true;
    WiFi.setSleep(false);
    Serial.printf("[WIFI] Captive portal started: SSID='%s' IP=%s\n",
                  WIFI_AP_SSID, WiFi.softAPIP().toString().c_str());
    if (_onPortalStart) {
      _onPortalStart();
    }
  });

  _wm.setPreSaveConfigCallback([this]() {
    _saveAttemptPending = true;
  });

  _wm.setSaveConfigCallback([this]() {
    _hasCreds = true;
    Serial.println(F("[WIFI] Wi-Fi credentials saved and connected."));
  });

  _wm.setConfigPortalTimeoutCallback([this]() {
    Serial.println(F("[WIFI] Captive portal timed out; returning to background STA reconnect."));
  });
}

bool LockerWifi::migrateOrSeedBootstrapCredentials(String& outSsid, String& outPass) {
  outSsid = "";
  outPass = "";

  // Priority 1: explicit bootstrap credentials in secrets.h
  if (WIFI_SSID[0] != '\0') {
    outSsid = WIFI_SSID;
    outPass = WIFI_PASSWORD;
    Serial.printf("[WIFI] Using bootstrap credentials from secrets.h (%s)\n", outSsid.c_str());
    return true;
  }

  // Priority 2: one-time migration from legacy NVS namespace "wifi_cfg"
  Preferences prefs;
  if (prefs.begin(WIFI_NVS_NAMESPACE, true)) {
    char legacySsid[33]{};
    const size_t n = prefs.getString("ssid", legacySsid, sizeof(legacySsid));
    if (n > 0 && legacySsid[0] != '\0') {
      char legacyPass[65]{};
      prefs.getString("pass", legacyPass, sizeof(legacyPass));
      outSsid = legacySsid;
      outPass = legacyPass;
      prefs.end();
      Serial.printf("[WIFI] Migrating legacy credentials from NVS '%s' (%s)\n",
                    WIFI_NVS_NAMESPACE, outSsid.c_str());
      return true;
    }
    prefs.end();
  }

  return false;
}

void LockerWifi::begin(PortalCallback onPortalStart) {
  _onPortalStart = std::move(onPortalStart);
  _initialized = true;
  _saveAttemptPending = false;
  _wasConnected = false;
  _wasPortalActive = false;

  configureWiFiRadio();
  configureManager();

  const bool hasSaved = _wm.getWiFiIsSaved();
  String bootSsid;
  String bootPass;
  const bool hasBootstrap = !hasSaved && migrateOrSeedBootstrapCredentials(bootSsid, bootPass);

  if (hasSaved || hasBootstrap) {
    _hasCreds = true;
    if (hasBootstrap) {
      _wm.preloadWiFi(bootSsid, bootPass);
    }

    Serial.printf("[WIFI] Auto-connecting (retries=%u, timeout=%lus)...\n",
                  WIFI_CONNECT_RETRIES, WIFI_CONNECT_TIMEOUT_SEC);
    const bool connected = _wm.autoConnect(WIFI_AP_SSID, resolveApPassword());

    if (hasBootstrap) {
      // Clear RAM preload so subsequent portal launches never overwrite user choices.
      _wm.preloadWiFi("", "");
    }

    _wasPortalActive = _wm.getConfigPortalActive();
    _wasConnected = connected && isConnected();

    // WiFiManager::autoConnect() toggles WIFI_OFF when hostname is set; re-apply radio tuning.
    if (_wasPortalActive) {
      WiFi.setSleep(false);
    } else {
      configureWiFiRadio();
      if (_wasConnected) {
        Serial.printf("[WIFI] Connected to '%s' IP=%s RSSI=%d dBm\n",
                      WiFi.SSID().c_str(), WiFi.localIP().toString().c_str(), WiFi.RSSI());
      } else {
        Serial.println(F("[WIFI] Initial auto-connect failed; will retry in background."));
      }
    }
  } else {
    _hasCreds = false;
    if (WIFI_PORTAL_AUTO_ON_NO_CREDS) {
      Serial.println(F("[WIFI] No saved credentials; starting WiFiManager captive portal."));
      startPortal();
    } else {
      Serial.println(F("[WIFI] No saved credentials; use 'wifi portal' or hold 'D' 5s."));
    }
  }

  _lastReconnectAttemptMs = millis();
}

void LockerWifi::startPortal() {
  if (_wm.getConfigPortalActive()) {
    Serial.println(F("[WIFI] Captive portal is already active."));
    return;
  }

  _saveAttemptPending = false;
  _wm.setConfigPortalTimeout(WIFI_PORTAL_TIMEOUT_MS / 1000UL);
  _wm.startConfigPortal(WIFI_AP_SSID, resolveApPassword());
  _wasPortalActive = _wm.getConfigPortalActive();
  if (!_wasPortalActive) {
    Serial.println(F("[WIFI] ERROR: Failed to start WiFiManager captive portal."));
  }
}

void LockerWifi::stopPortal() {
  if (!_wm.getConfigPortalActive()) {
    _wasPortalActive = false;
    return;
  }

  _wm.stopConfigPortal();
  _saveAttemptPending = false;
  _wasPortalActive = _wm.getConfigPortalActive();
  _lastReconnectAttemptMs = millis();
  if (!_wasPortalActive) {
    configureWiFiRadio();
    Serial.println(F("[WIFI] Captive portal stopped."));
  }
}

void LockerWifi::clearCredentials() {
  _wm.preloadWiFi("", "");
  _wm.resetSettings();

  Preferences prefs;
  if (prefs.begin(WIFI_NVS_NAMESPACE, false)) {
    prefs.clear();
    prefs.end();
  }

  _hasCreds = false;
  _wasConnected = false;
  _saveAttemptPending = false;
  _lastReconnectAttemptMs = millis();

  if (!_wm.getConfigPortalActive()) {
    configureWiFiRadio();
  }
  Serial.println(F("[WIFI] Cleared saved WiFiManager and legacy wifi_cfg credentials."));
}

void LockerWifi::update(uint32_t nowMs) {
  if (!_initialized) {
    return;
  }

  if (_wasPortalActive || _wm.getConfigPortalActive()) {
    const bool portalConnected = _wm.process();

    // WiFiManager v2.0.17 non-blocking mode leaves STA enabled after a failed Save.
    // Disable STA again so the SoftAP stays stable for retrying credentials.
    if (_saveAttemptPending) {
      _saveAttemptPending = false;
      if (!portalConnected && _wm.getConfigPortalActive() && !isConnected()) {
        if ((WiFi.getMode() & WIFI_STA) != 0) {
          WiFi.disconnect(false, false);
          WiFi.enableSTA(false);
        }
        Serial.printf("[WIFI] Save connect failed (%s); STA disabled to keep portal AP stable.\n",
                      _wm.getWLStatusString(_wm.getLastConxResult()).c_str());
      }
    }

    const bool portalNow = _wm.getConfigPortalActive();
    if (_wasPortalActive && !portalNow) {
      _wasPortalActive = false;
      _lastReconnectAttemptMs = nowMs;
      if (isConnected()) {
        WiFi.mode(WIFI_STA);
        WiFi.setSleep(false);
        WiFi.setAutoReconnect(true);
      } else {
        configureWiFiRadio();
      }
    } else {
      _wasPortalActive = portalNow;
    }
  }

  const bool connectedNow = isConnected();
  if (connectedNow && !_wasConnected) {
    _wasConnected = true;
    _hasCreds = true;
    Serial.printf("[WIFI] Connected to '%s' IP=%s RSSI=%d dBm\n",
                  WiFi.SSID().c_str(), WiFi.localIP().toString().c_str(), WiFi.RSSI());
  } else if (!connectedNow && _wasConnected) {
    _wasConnected = false;
    _lastReconnectAttemptMs = nowMs;
    Serial.println(F("[WIFI] Disconnected; waiting to reconnect."));
  }

  if (!connectedNow && !_wasPortalActive && _hasCreds &&
      static_cast<uint32_t>(nowMs - _lastReconnectAttemptMs) >= WIFI_RECONNECT_INTERVAL_MS) {
    _lastReconnectAttemptMs = nowMs;
    Serial.println(F("[WIFI] Reconnecting to saved network..."));
    WiFi.reconnect();
  }
}

bool LockerWifi::isConnected() const {
  return _initialized && (WiFi.status() == WL_CONNECTED);
}

void LockerWifi::printStatus() {
  const String savedSsid = _wm.getWiFiSSID(true);
  const bool hasSaved = savedSsid.length() > 0;
  const bool connected = isConnected();

  Serial.println(F("--- Wi-Fi Status (WiFiManager) ---"));
  Serial.printf("  Creds     : %s%s%s\n",
                hasSaved ? "saved (" : "none",
                hasSaved ? savedSsid.c_str() : "",
                hasSaved ? ")" : "");
  Serial.printf("  Connected : %s\n", connected ? "YES" : "NO");
  if (connected) {
    Serial.printf("  SSID      : %s\n", WiFi.SSID().c_str());
    Serial.printf("  IP        : %s\n", WiFi.localIP().toString().c_str());
    Serial.printf("  RSSI      : %d dBm\n", WiFi.RSSI());
  }
  Serial.printf("  LastRes   : %s\n", _wm.getWLStatusString(_wm.getLastConxResult()).c_str());
  Serial.printf("  Portal    : %s\n", _wm.getConfigPortalActive() ? "ACTIVE" : "inactive");
  if (_wm.getConfigPortalActive()) {
    Serial.printf("  Portal IP : %s (SSID: %s)\n",
                  WiFi.softAPIP().toString().c_str(), WIFI_AP_SSID);
  }
}
