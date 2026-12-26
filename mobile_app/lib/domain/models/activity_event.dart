enum ActivityCategory { openClose, alert }

enum ActivitySeverity { info, warning, critical }

class ActivityEvent {
  const ActivityEvent({
    required this.id,
    required this.category,
    required this.severity,
    required this.title,
    required this.description,
    required this.timestamp,
    this.lockerId,
    this.nextStep,
    this.isSystemLockout = false,
  });

  final String id;
  final ActivityCategory category;
  final ActivitySeverity severity;
  final String title;
  final String description;
  final DateTime timestamp;
  final int? lockerId;
  final String? nextStep;
  final bool isSystemLockout;
}
