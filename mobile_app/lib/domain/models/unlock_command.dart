enum CommandPhase { idle, sending, waitingAck, succeeded, failed }

class UnlockCommandState {
  const UnlockCommandState({
    required this.phase,
    required this.progress,
    required this.message,
    this.lockerId,
    this.errorDetail,
  });

  static const UnlockCommandState idle = UnlockCommandState(
    phase: CommandPhase.idle,
    progress: 0.0,
    message: '',
  );

  final CommandPhase phase;
  final double progress;
  final String message;
  final int? lockerId;
  final String? errorDetail;
}
