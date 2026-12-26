#pragma once

#include <Arduino.h>
#include <atomic>
#include <functional>
#include "freertos/FreeRTOS.h"
#include "freertos/queue.h"
#include "freertos/task.h"
#include "config.h"

enum class CloudEventType : uint8_t {
  OTP_CREATED = 0,
  LOCKER_STATE = 1,
  TAMPER_ALERT = 2,
  LOCKOUT_ALERT = 3,
  HEARTBEAT = 4,
  COMMAND_ACK = 5,
  OTP_EXPIRED = 6,
};

enum class CloudCommandType : uint8_t {
  UNLOCK = 0,
  UNLOCK_ALL = 1,
  CLEAR_LOCKOUT = 2,
  SERVO_TEST = 3,
  SERVO_STOP = 4,
  SET_OTP = 5,
};

// Fixed-size IPC event passed Core 1 -> Core 0 via FreeRTOS queue (zero Arduino String).
struct CloudEvent {
  CloudEventType type;
  uint8_t lockerId;          // 1 or 2; 0 for system-wide events
  char eventId[28];          // "<bootIdHex>-<seq>" for idempotent retries
  char lockerState[20];      // "locked" | "open" | "unlocked_wait_open"
  char l1State[20];          // Used by HEARTBEAT snapshot
  char l2State[20];
  char otp[8];               // 4-digit OTP (OTP_CREATED or locked restore)
  char l1Otp[8];             // Used by HEARTBEAT snapshot when locked
  char l2Otp[8];
  bool onBoot;
  uint8_t attempts;
  uint32_t lockoutSec;
  int32_t rssi;
  char commandId[48];
  char ackStatus[16];        // "acknowledged" | "executed" | "failed"
  char errorCode[32];
};

// Fixed-size IPC command passed Core 0 -> Core 1 via FreeRTOS queue (zero Arduino String).
struct CloudCommand {
  CloudCommandType type;
  uint8_t lockerId;          // 1 or 2 (or 0 for all/clear/stop)
  uint16_t pulseUs;          // SERVO_TEST only (500..2500)
  uint32_t durationMs;       // SERVO_TEST only (1..SERVO_MAX_TEST_MS)
  uint32_t ttlSec;           // SET_OTP only (default 60s)
  char otp[8];               // SET_OTP only (4 digits)
  char commandId[48];
};

class SupabaseSyncClient {
public:
  using WifiReadyFn = std::function<bool()>;
  using CommandHandlerFn = std::function<bool(const CloudCommand& cmd, const char*& outErrorCode)>;

  SupabaseSyncClient() = default;

  bool begin(WifiReadyFn wifiReadyFn);

  // Non-blocking Core 1 enqueue helpers (xQueueSend with timeout = 0).
  bool enqueueOtpCreated(uint8_t lockerId, const char* otp);
  bool enqueueOtpExpired(uint8_t lockerId);
  bool enqueueLockerState(uint8_t lockerId, const char* stateStr, const char* otpIfLocked);
  bool enqueueTamperAlert(uint8_t lockerId, bool onBoot);
  bool enqueueLockoutAlert(uint8_t attempts, uint32_t lockoutSec);
  bool enqueueHeartbeat(const char* l1State, const char* l1Otp,
                        const char* l2State, const char* l2Otp,
                        uint32_t lockoutRemainingSec, int32_t rssi);
  bool enqueueCommandAck(const char* commandId, const char* ackStatus, const char* errorCode);

  // Core 1 non-blocking drain of commands polled by Core 0.
  void processPendingCommands(const CommandHandlerFn& handler);

  // Triggers an immediate poll + heartbeat request on the Core 0 worker.
  void requestImmediateSync();

  void printStatus() const;

private:
  static void workerEntry(void* arg);
  void workerLoop();

  enum class HttpOutcome : uint8_t {
    OK = 0,
    RETRYABLE_ERROR = 1,
    PERMANENT_ERROR = 2,
  };

  bool isCloudConfigured() const;
  bool ensureSntpSynced();
  bool enqueueEvent(CloudEvent& ev, bool allowDropWhenLowSpace = false);
  HttpOutcome postDeviceEvent(const CloudEvent& ev);
  void pollDeviceCommands();
  void buildNextEventId(char outId[28]);

  static const char* eventTypeToString(CloudEventType type);
  static const char* commandTypeToString(CloudCommandType type);
  static void copyTrunc(char* dst, size_t dstSize, const char* src);

  WifiReadyFn _wifiReadyFn;
  QueueHandle_t _outQueue = nullptr;
  QueueHandle_t _inQueue = nullptr;
  TaskHandle_t _taskHandle = nullptr;

  uint32_t _bootToken = 0;
  std::atomic<uint32_t> _eventSeq{0};
  std::atomic<bool> _forceSync{false};
  bool _sntpStarted = false;
  bool _sntpSynced = false;
  uint32_t _lastSntpLogMs = 0;
  bool _insecureWarned = false;
  bool _unconfiguredWarned = false;

  std::atomic<uint32_t> _eventsSent{0};
  std::atomic<uint32_t> _eventsFailed{0};
  std::atomic<uint32_t> _eventsDropped{0};
  std::atomic<uint32_t> _pollsOk{0};
  std::atomic<uint32_t> _pollsFailed{0};
  std::atomic<uint32_t> _commandsReceived{0};
};
