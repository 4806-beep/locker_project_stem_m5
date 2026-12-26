import '../models/activity_event.dart';
import '../models/locker_unit.dart';
import '../models/notification_prefs.dart';
import '../models/unlock_command.dart';
import '../models/user_profile.dart';

abstract class LockerRepository {
  Stream<List<LockerUnit>> watchLockers(UserProfile user);
  Stream<List<ActivityEvent>> watchActivity(UserProfile user);
  Stream<NotificationPrefs> watchPrefs(UserProfile user);

  Stream<UnlockCommandState> generateUnlockPin(int lockerId);
  Stream<UnlockCommandState> unlockLocker(int lockerId);
  Stream<UnlockCommandState> unlockAllLockers();
  Stream<UnlockCommandState> clearKeypadLockout();

  Future<void> updatePrefs(UserProfile user, NotificationPrefs prefs);
  Future<void> testServoPulse(int lockerId, int pulseUs, int durationMs);
  Future<void> emergencyStopServos();

  // Admin user assignment APIs
  Future<List<UserProfile>> listManagedUsers();
  Future<UserProfile> updateManagedUser({
    required String userId,
    required UserRole role,
    int? assignedLockerId,
    required bool isActive,
  });

  /// Clears cached state & history on logout.
  void clearCache();
}
