class NotificationPrefs {
  const NotificationPrefs({
    this.pushEnabled = true,
    this.tamperAlerts = true,
    this.showOtpOnLockScreen = false,
  });

  final bool pushEnabled;
  final bool tamperAlerts;
  final bool showOtpOnLockScreen;

  NotificationPrefs copyWith({
    bool? pushEnabled,
    bool? tamperAlerts,
    bool? showOtpOnLockScreen,
  }) {
    return NotificationPrefs(
      pushEnabled: pushEnabled ?? this.pushEnabled,
      tamperAlerts: tamperAlerts ?? this.tamperAlerts,
      showOtpOnLockScreen: showOtpOnLockScreen ?? this.showOtpOnLockScreen,
    );
  }
}

class ServoParams {
  const ServoParams({
    required this.lockerId,
    this.stopUs = 1500,
    this.lockUs = 1700,
    this.unlockUs = 1300,
    this.durationMs = 350,
  });

  final int lockerId;
  final int stopUs;
  final int lockUs;
  final int unlockUs;
  final int durationMs;
}
