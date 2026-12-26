import 'dart:async';
import 'dart:math';
import '../core/l10n/thai_copy.dart';
import '../domain/models/activity_event.dart';
import '../domain/models/locker_unit.dart';
import '../domain/models/notification_prefs.dart';
import '../domain/models/unlock_command.dart';
import '../domain/models/user_profile.dart';
import '../domain/repositories/locker_repository.dart';

/// Deterministic local repository simulating real 0% -> 50% -> 100% command stages.
class MockLockerRepository implements LockerRepository {
  MockLockerRepository({
    this.stepDelay = const Duration(milliseconds: 550),
    this.simulateTimeout = false,
  }) {
    _resetData();
  }

  final Duration stepDelay;
  bool simulateTimeout;

  late List<LockerUnit> _lockers;
  late List<ActivityEvent> _events;
  late List<UserProfile> _managedUsers;
  final Map<String, NotificationPrefs> _prefsByUser = {};

  final _lockerController = StreamController<List<LockerUnit>>.broadcast();
  final _eventController = StreamController<List<ActivityEvent>>.broadcast();
  final _prefsController = StreamController<Map<String, NotificationPrefs>>.broadcast();

  void _resetData() {
    final now = DateTime.now();
    _lockers = [
      LockerUnit(
        id: 1,
        label: 'ตู้ที่ 1',
        status: LockerVisualStatus.locked,
        isOnline: true,
        lastSeenAt: now.subtract(const Duration(seconds: 20)),
      ),
      LockerUnit(
        id: 2,
        label: 'ตู้ที่ 2',
        status: LockerVisualStatus.open,
        isOnline: true,
        lastSeenAt: now.subtract(const Duration(seconds: 20)),
      ),
    ];

    _managedUsers = [
      const UserProfile(
        id: 'u-new',
        email: 'newuser@gmail.com',
        displayName: 'ผู้ใช้ใหม่ (Google)',
        role: UserRole.user,
      ),
      const UserProfile(
        id: 'u-l1',
        email: 'locker1@gmail.com',
        displayName: 'เจ้าของตู้ที่ 1',
        role: UserRole.owner,
        assignedLockerId: 1,
      ),
      const UserProfile(
        id: 'u-l2',
        email: 'locker2@gmail.com',
        displayName: 'เจ้าของตู้ที่ 2',
        role: UserRole.owner,
        assignedLockerId: 2,
      ),
      const UserProfile(
        id: 'u-admin',
        email: 'admin@gmail.com',
        displayName: 'ผู้ดูแลระบบ',
        role: UserRole.admin,
      ),
    ];

    _events = [
      ActivityEvent(
        id: 'ev-1',
        lockerId: 1,
        category: ActivityCategory.openClose,
        severity: ActivitySeverity.info,
        title: 'ตู้ที่ 1 ล็อคเรียบร้อยแล้ว',
        description: 'ปิดประตูสนิทและสร้างรหัสเปิดตู้ชุดใหม่เรียบร้อย',
        timestamp: now.subtract(const Duration(minutes: 5)),
      ),
      ActivityEvent(
        id: 'ev-2',
        lockerId: 2,
        category: ActivityCategory.openClose,
        severity: ActivitySeverity.info,
        title: 'ตู้ที่ 2 เปิดใช้งาน',
        description: 'ปลดล็อคด้วยรหัสเปิดตู้เรียบร้อยแล้ว',
        timestamp: now.subtract(const Duration(minutes: 22)),
      ),
      ActivityEvent(
        id: 'ev-3',
        lockerId: 1,
        category: ActivityCategory.alert,
        severity: ActivitySeverity.critical,
        title: 'แจ้งเตือนการเปิดตู้โดยไม่ได้รับอนุญาต',
        description: 'พบการเปิดประตูตู้ที่ 1 ขณะอยู่ในสถานะล็อค',
        nextStep: 'กรุณาตรวจสอบสิ่งของภายในตู้และปิดประตูให้สนิท',
        timestamp: now.subtract(const Duration(hours: 2)),
      ),
      ActivityEvent(
        id: 'ev-4',
        category: ActivityCategory.alert,
        severity: ActivitySeverity.warning,
        title: 'ระงับกดรหัสชั่วคราว 30 วินาที',
        description: 'มีการกดรหัสผิดติดต่อกันครบ 5 ครั้งที่แป้นพิมพ์',
        nextStep: 'ผู้ดูแลระบบสามารถยกเลิกการระงับหรือตรวจสอบบริเวณหน้าตู้',
        timestamp: now.subtract(const Duration(hours: 4)),
        isSystemLockout: true,
      ),
    ];
  }

  List<LockerUnit> _filterLockers(UserProfile user) {
    if (user.isAdmin) return List.unmodifiable(_lockers);
    if (user.isUnassigned) return const <LockerUnit>[];
    return List.unmodifiable(
      _lockers.where((l) => l.id == user.assignedLockerId),
    );
  }

  List<ActivityEvent> _filterEvents(UserProfile user) {
    if (user.isAdmin) return List.unmodifiable(_events);
    if (user.isUnassigned) return const <ActivityEvent>[];
    return List.unmodifiable(
      _events.where(
        (e) => !e.isSystemLockout && e.lockerId == user.assignedLockerId,
      ),
    );
  }

  @override
  Stream<List<LockerUnit>> watchLockers(UserProfile user) async* {
    yield _filterLockers(user);
    await for (final _ in _lockerController.stream) {
      yield _filterLockers(user);
    }
  }

  @override
  Stream<List<ActivityEvent>> watchActivity(UserProfile user) async* {
    yield _filterEvents(user);
    await for (final _ in _eventController.stream) {
      yield _filterEvents(user);
    }
  }

  @override
  Stream<NotificationPrefs> watchPrefs(UserProfile user) async* {
    yield _prefsByUser[user.id] ?? const NotificationPrefs();
    await for (final map in _prefsController.stream) {
      yield map[user.id] ?? const NotificationPrefs();
    }
  }

  @override
  Stream<UnlockCommandState> generateUnlockPin(int lockerId) async* {
    yield UnlockCommandState(
      phase: CommandPhase.sending,
      progress: 0.0,
      message: ThaiCopy.pinSending,
      lockerId: lockerId,
    );
    await Future<void>.delayed(stepDelay);

    yield UnlockCommandState(
      phase: CommandPhase.waitingAck,
      progress: 0.5,
      message: ThaiCopy.pinWaitingAck,
      lockerId: lockerId,
    );
    await Future<void>.delayed(stepDelay);

    if (simulateTimeout) {
      yield UnlockCommandState(
        phase: CommandPhase.failed,
        progress: 0.5,
        message: ThaiCopy.cmdTimeout,
        lockerId: lockerId,
        errorDetail: 'timeout',
      );
      return;
    }

    final pin = (Random().nextInt(9000) + 1000).toString();
    final expiresAt = DateTime.now().add(const Duration(seconds: 60));

    _lockers = _lockers.map((l) {
      if (l.id != lockerId) return l;
      return l.copyWith(
        activeOtp: pin,
        otpExpiresAt: expiresAt,
        lastSeenAt: DateTime.now(),
      );
    }).toList();
    _events = [
      ActivityEvent(
        id: 'ev-${DateTime.now().microsecondsSinceEpoch}',
        lockerId: lockerId,
        category: ActivityCategory.openClose,
        severity: ActivitySeverity.info,
        title: 'สร้างรหัสใช้ครั้งเดียวสำหรับตู้ที่ $lockerId',
        description: 'สร้างรหัสผ่าน 4 หลักแบบใช้ครั้งเดียว (อายุ 1 นาที) เรียบร้อยแล้ว',
        timestamp: DateTime.now(),
      ),
      ..._events,
    ];
    _lockerController.add(_lockers);
    _eventController.add(_events);

    yield UnlockCommandState(
      phase: CommandPhase.succeeded,
      progress: 1.0,
      message: ThaiCopy.pinGeneratedReady,
      lockerId: lockerId,
    );
  }

  @override
  Stream<UnlockCommandState> unlockLocker(int lockerId) async* {
    yield UnlockCommandState(
      phase: CommandPhase.sending,
      progress: 0.0,
      message: ThaiCopy.cmdSending,
      lockerId: lockerId,
    );
    await Future<void>.delayed(stepDelay);

    yield UnlockCommandState(
      phase: CommandPhase.waitingAck,
      progress: 0.5,
      message: ThaiCopy.cmdWaitingAck,
      lockerId: lockerId,
    );
    await Future<void>.delayed(stepDelay);

    if (simulateTimeout) {
      yield UnlockCommandState(
        phase: CommandPhase.failed,
        progress: 0.5,
        message: ThaiCopy.cmdTimeout,
        lockerId: lockerId,
        errorDetail: 'timeout',
      );
      return;
    }

    _lockers = _lockers.map((l) {
      if (l.id != lockerId) return l;
      return l.copyWith(
        status: LockerVisualStatus.unlockedWaitOpen,
        clearOtp: true,
        clearAlertHint: true,
        lastSeenAt: DateTime.now(),
      );
    }).toList();
    _events = [
      ActivityEvent(
        id: 'ev-${DateTime.now().microsecondsSinceEpoch}',
        lockerId: lockerId,
        category: ActivityCategory.openClose,
        severity: ActivitySeverity.info,
        title: 'สั่งปลดล็อคตู้ที่ $lockerId สำเร็จ',
        description: 'ตู้ได้รับการตอบรับและปลดสลักเรียบร้อยแล้ว',
        timestamp: DateTime.now(),
      ),
      ..._events,
    ];
    _lockerController.add(_lockers);
    _eventController.add(_events);

    yield UnlockCommandState(
      phase: CommandPhase.succeeded,
      progress: 1.0,
      message: ThaiCopy.cmdSucceeded,
      lockerId: lockerId,
    );
  }

  @override
  Stream<UnlockCommandState> unlockAllLockers() async* {
    yield const UnlockCommandState(
      phase: CommandPhase.sending,
      progress: 0.0,
      message: ThaiCopy.cmdSending,
    );
    await Future<void>.delayed(stepDelay);

    yield const UnlockCommandState(
      phase: CommandPhase.waitingAck,
      progress: 0.5,
      message: ThaiCopy.cmdWaitingAck,
    );
    await Future<void>.delayed(stepDelay);

    _lockers = _lockers
        .map((l) => l.copyWith(
              status: LockerVisualStatus.unlockedWaitOpen,
              clearOtp: true,
              lastSeenAt: DateTime.now(),
            ))
        .toList();
    _lockerController.add(_lockers);

    yield const UnlockCommandState(
      phase: CommandPhase.succeeded,
      progress: 1.0,
      message: 'ปลดล็อคทั้ง 2 ตู้เรียบร้อยแล้ว',
    );
  }

  @override
  Stream<UnlockCommandState> clearKeypadLockout() async* {
    yield const UnlockCommandState(
      phase: CommandPhase.sending,
      progress: 0.0,
      message: ThaiCopy.cmdSending,
    );
    await Future<void>.delayed(stepDelay);

    yield const UnlockCommandState(
      phase: CommandPhase.waitingAck,
      progress: 0.5,
      message: ThaiCopy.cmdWaitingAck,
    );
    await Future<void>.delayed(stepDelay);

    _lockers = _lockers.map((l) => l.copyWith(lockoutRemainingSec: 0)).toList();
    _lockerController.add(_lockers);

    yield const UnlockCommandState(
      phase: CommandPhase.succeeded,
      progress: 1.0,
      message: 'ยกเลิกการระงับกดรหัสเรียบร้อยแล้ว',
    );
  }

  @override
  Future<void> updatePrefs(UserProfile user, NotificationPrefs prefs) async {
    _prefsByUser[user.id] = prefs;
    _prefsController.add(Map.of(_prefsByUser));
  }

  ({int lockerId, int pulseUs, int durationMs})? lastServoTest;
  int emergencyStopCount = 0;

  @override
  Future<void> testServoPulse(int lockerId, int pulseUs, int durationMs) async {
    final safeLockerId = lockerId == 2 ? 2 : 1;
    final safePulse = pulseUs.clamp(500, 2500);
    final safeDuration = durationMs.clamp(1, 3000);
    lastServoTest = (
      lockerId: safeLockerId,
      pulseUs: safePulse,
      durationMs: safeDuration,
    );
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }

  @override
  Future<void> emergencyStopServos() async {
    emergencyStopCount++;
  }

  @override
  Future<List<UserProfile>> listManagedUsers() async =>
      List.unmodifiable(_managedUsers);

  @override
  Future<UserProfile> updateManagedUser({
    required String userId,
    required UserRole role,
    int? assignedLockerId,
    required bool isActive,
  }) async {
    late UserProfile updated;
    _managedUsers = _managedUsers.map((u) {
      if (u.id != userId) return u;
      updated = u.copyWith(
        role: role,
        assignedLockerId: role == UserRole.owner ? assignedLockerId : null,
        clearAssignedLocker: role != UserRole.owner,
        isActive: isActive,
      );
      return updated;
    }).toList();
    return updated;
  }

  @override
  void clearCache() {
    _prefsByUser.clear();
    _resetData();
  }
}
