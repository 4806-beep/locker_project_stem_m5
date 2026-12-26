enum LockerVisualStatus { locked, open, unlockedWaitOpen, tamper }

class LockerUnit {
  const LockerUnit({
    required this.id,
    required this.label,
    required this.status,
    required this.isOnline,
    this.activeOtp,
    this.otpExpiresAt,
    this.lastSeenAt,
    this.lockoutRemainingSec = 0,
    this.alertHint,
  });

  final int id;
  final String label;
  final LockerVisualStatus status;
  final bool isOnline;
  final String? activeOtp;
  final DateTime? otpExpiresAt;
  final DateTime? lastSeenAt;
  final int lockoutRemainingSec;
  final String? alertHint;

  bool get hasValidOtp {
    if (activeOtp == null || status != LockerVisualStatus.locked) {
      return false;
    }
    if (otpExpiresAt == null) return true;
    return otpExpiresAt!.isAfter(DateTime.now());
  }

  LockerUnit copyWith({
    LockerVisualStatus? status,
    bool? isOnline,
    String? activeOtp,
    DateTime? otpExpiresAt,
    bool clearOtp = false,
    DateTime? lastSeenAt,
    int? lockoutRemainingSec,
    String? alertHint,
    bool clearAlertHint = false,
  }) {
    return LockerUnit(
      id: id,
      label: label,
      status: status ?? this.status,
      isOnline: isOnline ?? this.isOnline,
      activeOtp: clearOtp ? null : (activeOtp ?? this.activeOtp),
      otpExpiresAt: clearOtp ? null : (otpExpiresAt ?? this.otpExpiresAt),
      lastSeenAt: lastSeenAt ?? this.lastSeenAt,
      lockoutRemainingSec: lockoutRemainingSec ?? this.lockoutRemainingSec,
      alertHint: clearAlertHint ? null : (alertHint ?? this.alertHint),
    );
  }
}
