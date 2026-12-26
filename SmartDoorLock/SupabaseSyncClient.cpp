#include "SupabaseSyncClient.h"

#include <ArduinoJson.h>
#include <HTTPClient.h>
#include <WiFi.h>
#include <WiFiClientSecure.h>
#include <cstdio>
#include <cstring>
#include <ctime>
#include "esp_system.h"

namespace {

bool isNonEmpty(const char* s) {
  return (s != nullptr) && (s[0] != '\0');
}

bool containsPlaceholder(const char* s) {
  return (s == nullptr) || (strstr(s, "<SUPABASE_PROJECT_REF>") != nullptr);
}

void configureTls(WiFiClientSecure& client) {
#if CLOUD_TLS_MODE == 0
  client.setCACert(SUPABASE_ROOT_CA);
#elif CLOUD_TLS_MODE == 1
  client.useBuiltinCACertBundle();
#elif CLOUD_TLS_MODE == 2
  client.setInsecure();
#else
  #error "Invalid CLOUD_TLS_MODE (expected 0, 1, or 2)"
#endif
  client.setHandshakeTimeout(CLOUD_HANDSHAKE_TIMEOUT_S);
}

}  // namespace

void SupabaseSyncClient::copyTrunc(char* dst, size_t dstSize, const char* src) {
  if (dst == nullptr || dstSize == 0) {
    return;
  }
  if (src == nullptr) {
    dst[0] = '\0';
    return;
  }
  size_t len = strlen(src);
  if (len >= dstSize) {
    len = dstSize - 1;
  }
  memcpy(dst, src, len);
  dst[len] = '\0';
}

const char* SupabaseSyncClient::eventTypeToString(CloudEventType type) {
  switch (type) {
    case CloudEventType::OTP_CREATED:   return "OTP_CREATED";
    case CloudEventType::LOCKER_STATE:  return "LOCKER_STATE";
    case CloudEventType::TAMPER_ALERT:  return "TAMPER_ALERT";
    case CloudEventType::LOCKOUT_ALERT: return "LOCKOUT_ALERT";
    case CloudEventType::HEARTBEAT:     return "HEARTBEAT";
    case CloudEventType::COMMAND_ACK:   return "COMMAND_ACK";
    case CloudEventType::OTP_EXPIRED:   return "OTP_EXPIRED";
    default:                            return "UNKNOWN";
  }
}

const char* SupabaseSyncClient::commandTypeToString(CloudCommandType type) {
  switch (type) {
    case CloudCommandType::UNLOCK:        return "UNLOCK";
    case CloudCommandType::UNLOCK_ALL:    return "UNLOCK_ALL";
    case CloudCommandType::CLEAR_LOCKOUT: return "CLEAR_LOCKOUT";
    case CloudCommandType::SERVO_TEST:    return "SERVO_TEST";
    case CloudCommandType::SERVO_STOP:    return "SERVO_STOP";
    case CloudCommandType::SET_OTP:       return "SET_OTP";
    default:                              return "UNKNOWN";
  }
}

bool SupabaseSyncClient::isCloudConfigured() const {
  return isNonEmpty(SUPABASE_EDGE_BASE_URL) &&
         !containsPlaceholder(SUPABASE_EDGE_BASE_URL) &&
         isNonEmpty(DEVICE_ID) &&
         isNonEmpty(DEVICE_SECRET);
}

void SupabaseSyncClient::buildNextEventId(char outId[28]) {
  const uint32_t seq = _eventSeq.fetch_add(1, std::memory_order_relaxed) + 1U;
  snprintf(outId, 28, "%08lx-%lu",
           static_cast<unsigned long>(_bootToken),
           static_cast<unsigned long>(seq));
}

bool SupabaseSyncClient::begin(WifiReadyFn wifiReadyFn) {
  _wifiReadyFn = std::move(wifiReadyFn);
  _bootToken = esp_random();

  if (_outQueue == nullptr) {
    _outQueue = xQueueCreate(CLOUD_OUT_QUEUE_CAPACITY, sizeof(CloudEvent));
    if (_outQueue == nullptr) {
      Serial.println(F("[CLOUD] ERROR: Failed to create outgoing queue"));
      return false;
    }
  }
  if (_inQueue == nullptr) {
    _inQueue = xQueueCreate(CLOUD_IN_QUEUE_CAPACITY, sizeof(CloudCommand));
    if (_inQueue == nullptr) {
      Serial.println(F("[CLOUD] ERROR: Failed to create incoming command queue"));
      return false;
    }
  }

  if (_taskHandle == nullptr) {
    const BaseType_t ok = xTaskCreatePinnedToCore(
        workerEntry,
        "cloud_worker",
        CLOUD_TASK_STACK_SIZE,
        this,
        CLOUD_TASK_PRIORITY,
        &_taskHandle,
        0  // Core 0
    );
    if (ok != pdPASS) {
      Serial.println(F("[CLOUD] ERROR: Failed to spawn Core 0 sync task"));
      return false;
    }
  }

#if CLOUD_TLS_MODE == 2
  Serial.println(F("[CLOUD][WARN] CLOUD_TLS_MODE=2 (setInsecure, debug only!)"));
#endif

  if (!isCloudConfigured()) {
    _unconfiguredWarned = true;
    Serial.println(F("[CLOUD] Credentials not configured; set SUPABASE_EDGE_BASE_URL & DEVICE_SECRET in secrets.h"));
  }
  return true;
}

bool SupabaseSyncClient::enqueueEvent(CloudEvent& ev, bool allowDropWhenLowSpace) {
  if (_outQueue == nullptr) {
    _eventsDropped.fetch_add(1, std::memory_order_relaxed);
    return false;
  }
  if (allowDropWhenLowSpace && uxQueueSpacesAvailable(_outQueue) <= 4) {
    return false;
  }
  buildNextEventId(ev.eventId);
  if (xQueueSend(_outQueue, &ev, 0) != pdTRUE) {
    _eventsDropped.fetch_add(1, std::memory_order_relaxed);
    Serial.printf("[CLOUD] WARN: Queue full, dropped %s (locker %u)\n",
                  eventTypeToString(ev.type), ev.lockerId);
    return false;
  }
  return true;
}

bool SupabaseSyncClient::enqueueOtpCreated(uint8_t lockerId, const char* otp) {
  if (otp == nullptr) {
    return false;
  }
  CloudEvent ev{};
  ev.type = CloudEventType::OTP_CREATED;
  ev.lockerId = lockerId;
  copyTrunc(ev.lockerState, sizeof(ev.lockerState), "locked");
  copyTrunc(ev.otp, sizeof(ev.otp), otp);
  return enqueueEvent(ev);
}

bool SupabaseSyncClient::enqueueOtpExpired(uint8_t lockerId) {
  CloudEvent ev{};
  ev.type = CloudEventType::OTP_EXPIRED;
  ev.lockerId = lockerId;
  copyTrunc(ev.lockerState, sizeof(ev.lockerState), "locked");
  return enqueueEvent(ev);
}

bool SupabaseSyncClient::enqueueLockerState(uint8_t lockerId, const char* stateStr, const char* otpIfLocked) {
  CloudEvent ev{};
  ev.type = CloudEventType::LOCKER_STATE;
  ev.lockerId = lockerId;
  copyTrunc(ev.lockerState, sizeof(ev.lockerState), stateStr);
  if (otpIfLocked != nullptr && otpIfLocked[0] != '\0') {
    copyTrunc(ev.otp, sizeof(ev.otp), otpIfLocked);
  }
  return enqueueEvent(ev);
}

bool SupabaseSyncClient::enqueueTamperAlert(uint8_t lockerId, bool onBoot) {
  CloudEvent ev{};
  ev.type = CloudEventType::TAMPER_ALERT;
  ev.lockerId = lockerId;
  ev.onBoot = onBoot;
  copyTrunc(ev.lockerState, sizeof(ev.lockerState), "open");
  return enqueueEvent(ev);
}

bool SupabaseSyncClient::enqueueLockoutAlert(uint8_t attempts, uint32_t lockoutSec) {
  CloudEvent ev{};
  ev.type = CloudEventType::LOCKOUT_ALERT;
  ev.lockerId = 0;
  ev.attempts = attempts;
  ev.lockoutSec = lockoutSec;
  return enqueueEvent(ev);
}

bool SupabaseSyncClient::enqueueHeartbeat(const char* l1State, const char* l1Otp,
                                          const char* l2State, const char* l2Otp,
                                          uint32_t lockoutRemainingSec, int32_t rssi) {
  CloudEvent ev{};
  ev.type = CloudEventType::HEARTBEAT;
  ev.lockerId = 0;
  copyTrunc(ev.l1State, sizeof(ev.l1State), l1State);
  copyTrunc(ev.l1Otp, sizeof(ev.l1Otp), l1Otp);
  copyTrunc(ev.l2State, sizeof(ev.l2State), l2State);
  copyTrunc(ev.l2Otp, sizeof(ev.l2Otp), l2Otp);
  ev.lockoutSec = lockoutRemainingSec;
  ev.rssi = rssi;
  return enqueueEvent(ev, true);
}

bool SupabaseSyncClient::enqueueCommandAck(const char* commandId, const char* ackStatus, const char* errorCode) {
  if (!isNonEmpty(commandId)) {
    return false;
  }
  CloudEvent ev{};
  ev.type = CloudEventType::COMMAND_ACK;
  copyTrunc(ev.commandId, sizeof(ev.commandId), commandId);
  copyTrunc(ev.ackStatus, sizeof(ev.ackStatus), ackStatus);
  if (isNonEmpty(errorCode)) {
    copyTrunc(ev.errorCode, sizeof(ev.errorCode), errorCode);
  }
  return enqueueEvent(ev);
}

void SupabaseSyncClient::processPendingCommands(const CommandHandlerFn& handler) {
  if (_inQueue == nullptr || !handler) {
    return;
  }
  CloudCommand cmd{};
  while (xQueueReceive(_inQueue, &cmd, 0) == pdTRUE) {
    const char* errCode = nullptr;
    const bool ok = handler(cmd, errCode);
    enqueueCommandAck(cmd.commandId, ok ? "executed" : "failed", ok ? nullptr : errCode);
  }
}

void SupabaseSyncClient::requestImmediateSync() {
  _forceSync.store(true, std::memory_order_relaxed);
}

bool SupabaseSyncClient::ensureSntpSynced() {
  if (!_sntpStarted) {
    configTime(0, 0, CLOUD_NTP_SERVER_1, CLOUD_NTP_SERVER_2);
    _sntpStarted = true;
    _lastSntpLogMs = millis();
    Serial.println(F("[CLOUD] SNTP sync started..."));
  }

  const time_t nowEpoch = time(nullptr);
  if (nowEpoch >= CLOUD_VALID_EPOCH_MIN) {
    if (!_sntpSynced) {
      _sntpSynced = true;
      Serial.printf("[CLOUD] SNTP clock synced (epoch=%ld)\n", static_cast<long>(nowEpoch));
    }
    return true;
  }

#if CLOUD_TLS_MODE == 2
  return true;  // Debug insecure mode does not validate cert expiry
#else
  const uint32_t nowMs = millis();
  if (static_cast<uint32_t>(nowMs - _lastSntpLogMs) >= 15000UL) {
    _lastSntpLogMs = nowMs;
    Serial.println(F("[CLOUD] Waiting for valid SNTP clock before TLS handshake..."));
  }
  return false;
#endif
}

void SupabaseSyncClient::workerEntry(void* arg) {
  static_cast<SupabaseSyncClient*>(arg)->workerLoop();
}

void SupabaseSyncClient::workerLoop() {
  CloudEvent pending{};
  bool hasPending = false;
  uint8_t retryShift = 0;
  uint32_t nextEventRetryMs = 0;
  uint32_t lastPollMs = 0;

  for (;;) {
    const uint32_t nowMs = millis();

    if (!isCloudConfigured()) {
      if (hasPending) {
        _eventsFailed.fetch_add(1, std::memory_order_relaxed);
        hasPending = false;
      }
      // Drain queue gracefully if unconfigured so memory/slots don't stall.
      CloudEvent discard{};
      while (xQueueReceive(_outQueue, &discard, 0) == pdTRUE) {
        _eventsFailed.fetch_add(1, std::memory_order_relaxed);
      }
      vTaskDelay(pdMS_TO_TICKS(2000));
      continue;
    }

    if (_wifiReadyFn == nullptr || !_wifiReadyFn()) {
      vTaskDelay(pdMS_TO_TICKS(CLOUD_WIFI_RETRY_MS));
      continue;
    }

    if (!ensureSntpSynced()) {
      vTaskDelay(pdMS_TO_TICKS(500));
      continue;
    }

    if (!hasPending) {
      if (xQueueReceive(_outQueue, &pending, pdMS_TO_TICKS(250)) == pdTRUE) {
        hasPending = true;
        retryShift = 0;
        nextEventRetryMs = nowMs;
      }
    }

    if (hasPending && static_cast<int32_t>(nowMs - nextEventRetryMs) >= 0) {
      const HttpOutcome outcome = postDeviceEvent(pending);
      if (outcome == HttpOutcome::OK) {
        _eventsSent.fetch_add(1, std::memory_order_relaxed);
        Serial.printf("[CLOUD] Event sent: %s (locker %u, id=%s)\n",
                      eventTypeToString(pending.type), pending.lockerId, pending.eventId);
        hasPending = false;
        retryShift = 0;
      } else if (outcome == HttpOutcome::PERMANENT_ERROR) {
        _eventsFailed.fetch_add(1, std::memory_order_relaxed);
        Serial.printf("[CLOUD] ERROR: Event rejected permanently (%s, id=%s)\n",
                      eventTypeToString(pending.type), pending.eventId);
        hasPending = false;
        retryShift = 0;
      } else {
        uint32_t backoffMs = CLOUD_RETRY_BASE_MS << (retryShift > 4 ? 4 : retryShift);
        if (backoffMs > CLOUD_RETRY_MAX_MS) {
          backoffMs = CLOUD_RETRY_MAX_MS;
        }
        if (retryShift < 8) {
          retryShift++;
        }
        nextEventRetryMs = millis() + backoffMs;
        Serial.printf("[CLOUD] Retry %s (id=%s) in %lums\n",
                      eventTypeToString(pending.type), pending.eventId,
                      static_cast<unsigned long>(backoffMs));
      }
    }

    const bool forced = _forceSync.exchange(false, std::memory_order_relaxed);
    if (forced || static_cast<uint32_t>(millis() - lastPollMs) >= CLOUD_POLL_INTERVAL_MS) {
      lastPollMs = millis();
      pollDeviceCommands();
    }

    if (hasPending) {
      vTaskDelay(pdMS_TO_TICKS(100));
    }
  }
}

SupabaseSyncClient::HttpOutcome SupabaseSyncClient::postDeviceEvent(const CloudEvent& ev) {
  JsonDocument doc;
  doc["device_id"] = DEVICE_ID;
  doc["event_id"] = ev.eventId;
  doc["event_type"] = eventTypeToString(ev.type);
  doc["fw_version"] = FW_VERSION;

  if (ev.type == CloudEventType::OTP_CREATED) {
    doc["locker_id"] = ev.lockerId;
    doc["locker_state"] = ev.lockerState;
    doc["otp"] = ev.otp;
  } else if (ev.type == CloudEventType::LOCKER_STATE) {
    doc["locker_id"] = ev.lockerId;
    doc["locker_state"] = ev.lockerState;
    if (isNonEmpty(ev.otp)) {
      doc["otp"] = ev.otp;
    }
  } else if (ev.type == CloudEventType::TAMPER_ALERT) {
    doc["locker_id"] = ev.lockerId;
    doc["on_boot"] = ev.onBoot;
    doc["locker_state"] = "open";
  } else if (ev.type == CloudEventType::LOCKOUT_ALERT) {
    doc["attempts"] = ev.attempts;
    doc["lockout_sec"] = ev.lockoutSec;
  } else if (ev.type == CloudEventType::HEARTBEAT) {
    doc["rssi"] = ev.rssi;
    doc["lockout_sec"] = ev.lockoutSec;
    JsonArray arr = doc["lockers"].to<JsonArray>();
    JsonObject l1 = arr.add<JsonObject>();
    l1["id"] = 1;
    l1["state"] = ev.l1State;
    if (isNonEmpty(ev.l1Otp)) {
      l1["otp"] = ev.l1Otp;
    }
    JsonObject l2 = arr.add<JsonObject>();
    l2["id"] = 2;
    l2["state"] = ev.l2State;
    if (isNonEmpty(ev.l2Otp)) {
      l2["otp"] = ev.l2Otp;
    }
  } else if (ev.type == CloudEventType::OTP_EXPIRED) {
    doc["locker_id"] = ev.lockerId;
    doc["locker_state"] = "locked";
  } else if (ev.type == CloudEventType::COMMAND_ACK) {
    doc["command_id"] = ev.commandId;
    doc["ack_status"] = ev.ackStatus;
    if (isNonEmpty(ev.errorCode)) {
      doc["error_code"] = ev.errorCode;
    }
  }

  char payload[640]{};
  const size_t payloadLen = serializeJson(doc, payload, sizeof(payload));
  if (payloadLen == 0 || payloadLen >= sizeof(payload)) {
    Serial.println(F("[CLOUD] ERROR: JSON payload overflow"));
    return HttpOutcome::PERMANENT_ERROR;
  }

  char url[256]{};
  const int urlLen = snprintf(url, sizeof(url), "%s/device-event", SUPABASE_EDGE_BASE_URL);
  if (urlLen <= 0 || static_cast<size_t>(urlLen) >= sizeof(url)) {
    Serial.println(F("[CLOUD] ERROR: URL buffer too small"));
    return HttpOutcome::PERMANENT_ERROR;
  }

  WiFiClientSecure client;
  configureTls(client);

  HTTPClient http;
  http.setConnectTimeout(CLOUD_CONNECT_TIMEOUT_MS);
  http.setTimeout(CLOUD_HTTP_TIMEOUT_MS);

  if (!http.begin(client, url)) {
    client.stop();
    return HttpOutcome::RETRYABLE_ERROR;
  }

  http.addHeader(F("Content-Type"), F("application/json"));
  http.addHeader(F("x-device-secret"), DEVICE_SECRET);

  const int httpCode = http.POST(reinterpret_cast<uint8_t*>(payload), payloadLen);
  http.end();
  client.stop();

  if (httpCode >= 200 && httpCode < 300) {
    return HttpOutcome::OK;
  }
  if (httpCode == 400 || httpCode == 422) {
    Serial.printf("[CLOUD] Permanent HTTP %d on /device-event\n", httpCode);
    return HttpOutcome::PERMANENT_ERROR;
  }
  if (httpCode == 401 || httpCode == 403) {
    Serial.printf("[CLOUD][ERROR] Unauthorized or device disabled (HTTP %d)\n", httpCode);
    return HttpOutcome::RETRYABLE_ERROR;
  }
  Serial.printf("[CLOUD] /device-event failed: HTTP %d\n", httpCode);
  return HttpOutcome::RETRYABLE_ERROR;
}

void SupabaseSyncClient::pollDeviceCommands() {
  JsonDocument reqDoc;
  reqDoc["device_id"] = DEVICE_ID;
  reqDoc["fw_version"] = FW_VERSION;
  reqDoc["rssi"] = WiFi.RSSI();

  char payload[160]{};
  const size_t payloadLen = serializeJson(reqDoc, payload, sizeof(payload));
  if (payloadLen == 0 || payloadLen >= sizeof(payload)) {
    return;
  }

  char url[256]{};
  const int urlLen = snprintf(url, sizeof(url), "%s/device-poll", SUPABASE_EDGE_BASE_URL);
  if (urlLen <= 0 || static_cast<size_t>(urlLen) >= sizeof(url)) {
    return;
  }

  WiFiClientSecure client;
  configureTls(client);

  HTTPClient http;
  http.setConnectTimeout(CLOUD_CONNECT_TIMEOUT_MS);
  http.setTimeout(CLOUD_HTTP_TIMEOUT_MS);

  if (!http.begin(client, url)) {
    client.stop();
    _pollsFailed.fetch_add(1, std::memory_order_relaxed);
    return;
  }

  http.addHeader(F("Content-Type"), F("application/json"));
  http.addHeader(F("x-device-secret"), DEVICE_SECRET);

  const int httpCode = http.POST(reinterpret_cast<uint8_t*>(payload), payloadLen);
  if (httpCode < 200 || httpCode >= 300) {
    _pollsFailed.fetch_add(1, std::memory_order_relaxed);
    Serial.printf("[CLOUD] /device-poll failed: HTTP %d\n", httpCode);
    http.end();
    client.stop();
    return;
  }

  const String body = http.getString();
  http.end();
  client.stop();
  _pollsOk.fetch_add(1, std::memory_order_relaxed);

  JsonDocument respDoc;
  const DeserializationError err = deserializeJson(respDoc, body);
  if (err) {
    Serial.printf("[CLOUD] WARN: Invalid /device-poll JSON (%s)\n", err.c_str());
    return;
  }

  if (!respDoc["command"].is<JsonObject>()) {
    return;
  }

  const JsonObject cmdObj = respDoc["command"].as<JsonObject>();
  const char* cmdId = cmdObj["id"] | "";
  const char* cmdTypeStr = cmdObj["command_type"] | "";
  if (!isNonEmpty(cmdId) || !isNonEmpty(cmdTypeStr)) {
    return;
  }

  CloudCommand cmd{};
  copyTrunc(cmd.commandId, sizeof(cmd.commandId), cmdId);
  cmd.lockerId = static_cast<uint8_t>(cmdObj["locker_id"] | 0);

  bool validType = true;
  if (strcmp(cmdTypeStr, "UNLOCK") == 0) {
    cmd.type = CloudCommandType::UNLOCK;
  } else if (strcmp(cmdTypeStr, "UNLOCK_ALL") == 0) {
    cmd.type = CloudCommandType::UNLOCK_ALL;
  } else if (strcmp(cmdTypeStr, "CLEAR_LOCKOUT") == 0) {
    cmd.type = CloudCommandType::CLEAR_LOCKOUT;
  } else if (strcmp(cmdTypeStr, "SERVO_TEST") == 0) {
    cmd.type = CloudCommandType::SERVO_TEST;
    cmd.pulseUs = static_cast<uint16_t>(cmdObj["payload"]["pulse_us"] | 0);
    cmd.durationMs = static_cast<uint32_t>(cmdObj["payload"]["duration_ms"] | 0);
  } else if (strcmp(cmdTypeStr, "SERVO_STOP") == 0) {
    cmd.type = CloudCommandType::SERVO_STOP;
  } else if (strcmp(cmdTypeStr, "SET_OTP") == 0) {
    cmd.type = CloudCommandType::SET_OTP;
    copyTrunc(cmd.otp, sizeof(cmd.otp), cmdObj["payload"]["otp"] | "");
    cmd.ttlSec = static_cast<uint32_t>(cmdObj["payload"]["ttl_sec"] | DEFAULT_CLOUD_OTP_TTL_SEC);
  } else {
    validType = false;
  }

  if (!validType) {
    enqueueCommandAck(cmd.commandId, "failed", "UNKNOWN_COMMAND");
    return;
  }

  _commandsReceived.fetch_add(1, std::memory_order_relaxed);
  if (_inQueue == nullptr || xQueueSend(_inQueue, &cmd, 0) != pdTRUE) {
    enqueueCommandAck(cmd.commandId, "failed", "QUEUE_FULL");
  }
}

void SupabaseSyncClient::printStatus() const {
  const UBaseType_t outQueued = (_outQueue != nullptr) ? uxQueueMessagesWaiting(_outQueue) : 0;
  const UBaseType_t inQueued = (_inQueue != nullptr) ? uxQueueMessagesWaiting(_inQueue) : 0;

  Serial.println(F("--- Supabase Cloud Sync Status ---"));
  Serial.printf("  Configured  : %s\n", isCloudConfigured() ? "YES" : "NO (check secrets.h)");
  Serial.printf("  Device ID   : %s\n", DEVICE_ID);
  Serial.printf("  TLS Mode    : %d (0=pinned CA, 1=bundle, 2=insecure)\n", CLOUD_TLS_MODE);
  Serial.printf("  SNTP Clock  : %s\n", _sntpSynced ? "synced" : "waiting");
  Serial.printf("  Poll / HB   : %lums / %lums\n",
                static_cast<unsigned long>(CLOUD_POLL_INTERVAL_MS),
                static_cast<unsigned long>(CLOUD_HEARTBEAT_INTERVAL_MS));
  Serial.printf("  Out Queue   : %u / %u | In Queue: %u / %u\n",
                static_cast<unsigned>(outQueued), CLOUD_OUT_QUEUE_CAPACITY,
                static_cast<unsigned>(inQueued), CLOUD_IN_QUEUE_CAPACITY);
  Serial.printf("  Events      : sent=%lu failed=%lu dropped=%lu\n",
                static_cast<unsigned long>(_eventsSent.load(std::memory_order_relaxed)),
                static_cast<unsigned long>(_eventsFailed.load(std::memory_order_relaxed)),
                static_cast<unsigned long>(_eventsDropped.load(std::memory_order_relaxed)));
  Serial.printf("  Polls/Cmds  : ok=%lu failed=%lu cmds=%lu\n",
                static_cast<unsigned long>(_pollsOk.load(std::memory_order_relaxed)),
                static_cast<unsigned long>(_pollsFailed.load(std::memory_order_relaxed)),
                static_cast<unsigned long>(_commandsReceived.load(std::memory_order_relaxed)));
}
