import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/l10n/thai_copy.dart';
import '../domain/models/activity_event.dart';
import '../domain/models/locker_unit.dart';
import '../domain/models/notification_prefs.dart';
import '../domain/models/unlock_command.dart';
import '../domain/models/user_profile.dart';
import '../domain/repositories/locker_repository.dart';

class SupabaseLockerRepository implements LockerRepository {
  SupabaseLockerRepository({
    required this._client,
    @visibleForTesting this.fetchPresenceOverride,
  });

  final SupabaseClient _client;
  @visibleForTesting
  final Future<List<Map<String, dynamic>>> Function()? fetchPresenceOverride;
  final List<RealtimeChannel> _channels = <RealtimeChannel>[];
  final Map<String, NotificationPrefs> _prefsByUser =
      <String, NotificationPrefs>{};
  final StreamController<({String userId, NotificationPrefs prefs})>
      _prefsUpdates =
      StreamController<({String userId, NotificationPrefs prefs})>.broadcast();

  static const Duration _commandTimeout = Duration(seconds: 15);

  Future<List<Map<String, dynamic>>> _fetchPresenceRows() async {
    if (fetchPresenceOverride != null) {
      return fetchPresenceOverride!();
    }
    try {
      final raw = await _client.rpc('get_locker_presence');
      if (raw is List) {
        return raw.whereType<Map>().map(Map<String, dynamic>.from).toList();
      }
    } catch (_) {
      // Graceful fallback to lockers.updated_at if 003_locker_presence.sql is not yet applied.
    }
    return const <Map<String, dynamic>>[];
  }

  /// Combines locker table rows, active OTP rows, and device presence rows into [LockerUnit]s.
  @visibleForTesting
  static List<LockerUnit> mapLockerUnits({
    required List<Map<String, dynamic>> lockerRows,
    required List<Map<String, dynamic>> otpRows,
    List<Map<String, dynamic>> presenceRows = const <Map<String, dynamic>>[],
    DateTime? clockNowUtc,
  }) {
    final now = (clockNowUtc ?? DateTime.now()).toUtc();
    final otpMap = <int, String>{};
    final otpExpiryMap = <int, DateTime?>{};

    for (final row in otpRows) {
      final id = (row['locker_id'] as num?)?.toInt();
      final otpCode = row['otp_code'] as String?;
      if (id == null || otpCode == null || otpCode.length != 4) {
        continue;
      }
      final exp = DateTime.tryParse((row['expires_at'] as String?) ?? '');
      if (exp != null && !exp.toUtc().isAfter(now)) {
        continue;
      }
      otpMap[id] = otpCode;
      otpExpiryMap[id] = exp?.toLocal();
    }

    final presenceMap = <int, ({bool isOnline, DateTime? lastSeenAt})>{};
    for (final row in presenceRows) {
      final id = (row['locker_id'] as num?)?.toInt();
      if (id == null) continue;
      final online = row['is_online'] == true;
      final lastSeen = DateTime.tryParse((row['last_seen_at'] as String?) ?? '');
      presenceMap[id] = (isOnline: online, lastSeenAt: lastSeen);
    }

    return lockerRows
        .map((row) {
          final id = (row['id'] as num).toInt();
          final updatedAt = DateTime.tryParse(
            (row['updated_at'] as String?) ?? '',
          );
          final status = _parseLockerStatus(row['status'] as String?);
          final presence = presenceMap[id];
          final isOnline = presence != null
              ? presence.isOnline
              : (updatedAt != null && now.difference(updatedAt.toUtc()).inMinutes < 6);
          final effectiveSeenAt = (presence?.lastSeenAt ?? updatedAt)?.toLocal();

          return LockerUnit(
            id: id,
            label: (row['label'] as String?) ?? 'ตู้ที่ $id',
            status: status,
            isOnline: isOnline,
            activeOtp: status == LockerVisualStatus.locked ? otpMap[id] : null,
            otpExpiresAt: status == LockerVisualStatus.locked
                ? otpExpiryMap[id]
                : null,
            lastSeenAt: effectiveSeenAt,
            lockoutRemainingSec:
                (row['lockout_remaining_sec'] as num?)?.toInt() ?? 0,
          );
        })
        .toList(growable: false);
  }

  static LockerVisualStatus _parseLockerStatus(String? raw) {
    return switch (raw) {
      'locked' => LockerVisualStatus.locked,
      'unlocked_wait_open' => LockerVisualStatus.unlockedWaitOpen,
      'tamper' => LockerVisualStatus.tamper,
      _ => LockerVisualStatus.open,
    };
  }

  UserRole _parseRole(String? raw) {
    return switch (raw) {
      'admin' => UserRole.admin,
      'owner' => UserRole.owner,
      _ => UserRole.user,
    };
  }

  @override
  Stream<List<LockerUnit>> watchLockers(UserProfile user) {
    late final StreamController<List<LockerUnit>> controller;
    RealtimeChannel? channel;
    Timer? onlineRefreshTimer;

    Future<void> fetchAndEmit() async {
      if (controller.isClosed) return;
      try {
        final results = await Future.wait<dynamic>([
          _client
              .from('lockers')
              .select('id, label, status, lockout_remaining_sec, updated_at')
              .order('id'),
          _client
              .from('locker_otps')
              .select('locker_id, otp_code, expires_at'),
          _fetchPresenceRows(),
        ]);

        final lockerRows = (results[0] as List)
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList(growable: false);
        final otpRows = (results[1] as List)
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList(growable: false);
        final presenceRows = results[2] as List<Map<String, dynamic>>;

        final units = mapLockerUnits(
          lockerRows: lockerRows,
          otpRows: otpRows,
          presenceRows: presenceRows,
        );

        if (!controller.isClosed) {
          controller.add(units);
        }
      } catch (e) {
        if (!controller.isClosed) {
          controller.addError(e);
        }
      }
    }

    controller = StreamController<List<LockerUnit>>(
      onListen: () {
        fetchAndEmit();
        channel = _client
            .channel('lockers_watch_${user.id}')
            .onPostgresChanges(
              event: PostgresChangeEvent.all,
              schema: 'public',
              table: 'lockers',
              callback: (_) => fetchAndEmit(),
            )
            .onPostgresChanges(
              event: PostgresChangeEvent.all,
              schema: 'public',
              table: 'locker_otps',
              callback: (_) => fetchAndEmit(),
            )
            .subscribe();
        _channels.add(channel!);
        onlineRefreshTimer = Timer.periodic(
          const Duration(seconds: 20),
          (_) {
            if (!controller.isClosed) {
              fetchAndEmit();
            }
          },
        );
      },
      onCancel: () {
        onlineRefreshTimer?.cancel();
        if (channel != null) {
          _client.removeChannel(channel!);
          _channels.remove(channel);
        }
        controller.close();
      },
    );

    return controller.stream;
  }

  @override
  Stream<List<ActivityEvent>> watchActivity(UserProfile user) {
    late final StreamController<List<ActivityEvent>> controller;
    RealtimeChannel? channel;

    Future<void> fetchAndEmit() async {
      if (controller.isClosed) return;
      try {
        final rows = await _client
            .from('locker_events')
            .select(
              'id, locker_id, event_type, severity, title_th, description_th, next_step_th, created_at',
            )
            .order('created_at', ascending: false)
            .limit(80);

        final events = rows
            .map((row) {
              final eventType = row['event_type'] as String? ?? '';
              final sevRaw = row['severity'] as String? ?? 'info';
              final isAlert =
                  eventType == 'TAMPER_ALERT' || eventType == 'LOCKOUT_ALERT';
              final severity = switch (sevRaw) {
                'critical' => ActivitySeverity.critical,
                'warning' => ActivitySeverity.warning,
                _ => ActivitySeverity.info,
              };

              return ActivityEvent(
                id: row['id'] as String,
                lockerId: (row['locker_id'] as num?)?.toInt(),
                category: isAlert
                    ? ActivityCategory.alert
                    : ActivityCategory.openClose,
                severity: severity,
                title: (row['title_th'] as String?) ?? '',
                description: (row['description_th'] as String?) ?? '',
                nextStep: row['next_step_th'] as String?,
                timestamp:
                    DateTime.tryParse((row['created_at'] as String?) ?? '')
                        ?.toLocal() ??
                    DateTime.now(),
                isSystemLockout: eventType == 'LOCKOUT_ALERT',
              );
            })
            .toList(growable: false);

        if (!controller.isClosed) {
          controller.add(events);
        }
      } catch (e) {
        if (!controller.isClosed) {
          controller.addError(e);
        }
      }
    }

    controller = StreamController<List<ActivityEvent>>(
      onListen: () {
        fetchAndEmit();
        channel = _client
            .channel('events_watch_${user.id}')
            .onPostgresChanges(
              event: PostgresChangeEvent.insert,
              schema: 'public',
              table: 'locker_events',
              callback: (_) => fetchAndEmit(),
            )
            .subscribe();
        _channels.add(channel!);
      },
      onCancel: () {
        if (channel != null) {
          _client.removeChannel(channel!);
          _channels.remove(channel);
        }
        controller.close();
      },
    );

    return controller.stream;
  }

  @override
  Stream<NotificationPrefs> watchPrefs(UserProfile user) {
    late final StreamController<NotificationPrefs> controller;
    RealtimeChannel? channel;
    StreamSubscription<({String userId, NotificationPrefs prefs})>? localSub;

    Future<void> fetchAndEmit() async {
      if (controller.isClosed) return;
      try {
        final row = await _client
            .from('notification_preferences')
            .select('push_enabled, tamper_alerts, show_otp_on_lock_screen')
            .eq('user_id', user.id)
            .maybeSingle();

        final prefs = row == null
            ? (_prefsByUser[user.id] ?? const NotificationPrefs())
            : NotificationPrefs(
                pushEnabled: (row['push_enabled'] as bool?) ?? true,
                tamperAlerts: (row['tamper_alerts'] as bool?) ?? true,
                showOtpOnLockScreen:
                    (row['show_otp_on_lock_screen'] as bool?) ?? false,
              );
        _prefsByUser[user.id] = prefs;
        if (!controller.isClosed) {
          controller.add(prefs);
        }
      } catch (_) {
        if (!controller.isClosed) {
          controller.add(_prefsByUser[user.id] ?? const NotificationPrefs());
        }
      }
    }

    controller = StreamController<NotificationPrefs>(
      onListen: () {
        final cached = _prefsByUser[user.id];
        if (cached != null) {
          controller.add(cached);
        }
        localSub = _prefsUpdates.stream.listen((event) {
          if (event.userId == user.id && !controller.isClosed) {
            controller.add(event.prefs);
          }
        });
        fetchAndEmit();
        channel = _client
            .channel('prefs_watch_${user.id}')
            .onPostgresChanges(
              event: PostgresChangeEvent.all,
              schema: 'public',
              table: 'notification_preferences',
              callback: (_) => fetchAndEmit(),
            )
            .subscribe();
        _channels.add(channel!);
      },
      onCancel: () {
        localSub?.cancel();
        if (channel != null) {
          _client.removeChannel(channel!);
          _channels.remove(channel);
        }
        controller.close();
      },
    );

    return controller.stream;
  }

  Stream<UnlockCommandState> _dispatchCommand({
    required String commandType,
    int? lockerId,
    Map<String, dynamic>? payload,
    String? sendingMessage,
    String? waitingMessage,
    required String successMessage,
  }) async* {
    yield UnlockCommandState(
      phase: CommandPhase.sending,
      progress: 0.0,
      message: sendingMessage ?? ThaiCopy.cmdSending,
      lockerId: lockerId,
    );

    String commandId;
    try {
      final resp = await _client.functions.invoke(
        'send-command',
        body: <String, dynamic>{
          'command_type': commandType,
          'locker_id': ?lockerId,
          'payload': ?payload,
        },
      );
      final data = resp.data;
      if (data is! Map ||
          data['command'] is! Map ||
          data['command']['id'] == null) {
        yield UnlockCommandState(
          phase: CommandPhase.failed,
          progress: 0.0,
          message: ThaiCopy.cmdFailed,
          lockerId: lockerId,
        );
        return;
      }
      commandId = data['command']['id'] as String;
    } catch (_) {
      yield UnlockCommandState(
        phase: CommandPhase.failed,
        progress: 0.0,
        message: ThaiCopy.cmdFailed,
        lockerId: lockerId,
      );
      return;
    }

    final deadline = DateTime.now().add(_commandTimeout);
    var lastStatus = 'pending';

    while (DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 900));
      try {
        final row = await _client
            .from('locker_commands')
            .select('status, error_code')
            .eq('id', commandId)
            .maybeSingle();

        final status = row?['status'] as String? ?? lastStatus;
        if (status == 'acknowledged' && lastStatus != 'acknowledged') {
          lastStatus = status;
          yield UnlockCommandState(
            phase: CommandPhase.waitingAck,
            progress: 0.5,
            message: waitingMessage ?? ThaiCopy.cmdWaitingAck,
            lockerId: lockerId,
          );
        } else if (status == 'executed') {
          yield UnlockCommandState(
            phase: CommandPhase.succeeded,
            progress: 1.0,
            message: successMessage,
            lockerId: lockerId,
          );
          return;
        } else if (status == 'failed' || status == 'expired') {
          final errCode = row?['error_code'] as String?;
          yield UnlockCommandState(
            phase: CommandPhase.failed,
            progress: 0.5,
            message: errCode == 'LOCKER_NOT_LOCKED'
                ? 'ตู้ไม่ได้อยู่ในสถานะล็อคในขณะนี้'
                : ThaiCopy.cmdFailed,
            lockerId: lockerId,
            errorDetail: errCode,
          );
          return;
        }
      } catch (_) {
        // Keep waiting until deadline on transient read blip
      }
    }

    yield UnlockCommandState(
      phase: CommandPhase.failed,
      progress: lastStatus == 'acknowledged' ? 0.5 : 0.0,
      message: ThaiCopy.cmdTimeout,
      lockerId: lockerId,
      errorDetail: 'timeout',
    );
  }

  @override
  Stream<UnlockCommandState> generateUnlockPin(int lockerId) {
    return _dispatchCommand(
      commandType: 'SET_OTP',
      lockerId: lockerId,
      sendingMessage: ThaiCopy.pinSending,
      waitingMessage: ThaiCopy.pinWaitingAck,
      successMessage: ThaiCopy.pinGeneratedReady,
    );
  }

  @override
  Stream<UnlockCommandState> unlockLocker(int lockerId) {
    return _dispatchCommand(
      commandType: 'UNLOCK',
      lockerId: lockerId,
      successMessage: ThaiCopy.cmdSucceeded,
    );
  }

  @override
  Stream<UnlockCommandState> unlockAllLockers() {
    return _dispatchCommand(
      commandType: 'UNLOCK_ALL',
      successMessage: 'ปลดล็อคทั้ง 2 ตู้เรียบร้อยแล้ว',
    );
  }

  @override
  Stream<UnlockCommandState> clearKeypadLockout() {
    return _dispatchCommand(
      commandType: 'CLEAR_LOCKOUT',
      successMessage: 'ยกเลิกการระงับกดรหัสเรียบร้อยแล้ว',
    );
  }

  @override
  Future<void> updatePrefs(UserProfile user, NotificationPrefs prefs) async {
    final previous = _prefsByUser[user.id] ?? const NotificationPrefs();
    _prefsByUser[user.id] = prefs;
    if (!_prefsUpdates.isClosed) {
      _prefsUpdates.add((userId: user.id, prefs: prefs));
    }
    try {
      await _client.from('notification_preferences').upsert(<String, dynamic>{
        'user_id': user.id,
        'push_enabled': prefs.pushEnabled,
        'tamper_alerts': prefs.tamperAlerts,
        'show_otp_on_lock_screen': prefs.showOtpOnLockScreen,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }, onConflict: 'user_id');
    } catch (_) {
      _prefsByUser[user.id] = previous;
      if (!_prefsUpdates.isClosed) {
        _prefsUpdates.add((userId: user.id, prefs: previous));
      }
      rethrow;
    }
  }

  @override
  Future<void> testServoPulse(int lockerId, int pulseUs, int durationMs) async {
    await _client.functions.invoke(
      'send-command',
      body: <String, dynamic>{
        'command_type': 'SERVO_TEST',
        'locker_id': lockerId,
        'payload': <String, dynamic>{
          'pulse_us': pulseUs.clamp(500, 2500),
          'duration_ms': durationMs.clamp(1, 3000),
        },
      },
    );
  }

  @override
  Future<void> emergencyStopServos() async {
    await _client.functions.invoke(
      'send-command',
      body: const <String, dynamic>{'command_type': 'SERVO_STOP'},
    );
  }

  @override
  Future<List<UserProfile>> listManagedUsers() async {
    final resp = await _client.functions.invoke(
      'admin-manage-user',
      body: const <String, dynamic>{'action': 'list'},
    );
    final rawList = (resp.data as Map?)?['users'];
    if (rawList is! List) return const <UserProfile>[];

    return rawList
        .whereType<Map>()
        .map((row) {
          final lockerRaw = row['assigned_locker_id'];
          return UserProfile(
            id: row['id'] as String,
            email: (row['email'] as String?) ?? '',
            displayName: (row['display_name'] as String?) ?? '',
            role: _parseRole(row['role'] as String?),
            assignedLockerId: lockerRaw is num ? lockerRaw.toInt() : null,
            isActive: (row['is_active'] as bool?) ?? true,
          );
        })
        .toList(growable: false);
  }

  @override
  Future<UserProfile> updateManagedUser({
    required String userId,
    required UserRole role,
    int? assignedLockerId,
    required bool isActive,
  }) async {
    final roleStr = switch (role) {
      UserRole.admin => 'admin',
      UserRole.owner => 'owner',
      UserRole.user => 'user',
    };
    final resp = await _client.functions.invoke(
      'admin-manage-user',
      body: <String, dynamic>{
        'action': 'update',
        'target_user_id': userId,
        'role': roleStr,
        'assigned_locker_id': role == UserRole.owner ? assignedLockerId : null,
        'is_active': isActive,
      },
    );
    final row = (resp.data as Map?)?['user'] as Map?;
    if (row == null) {
      throw StateError('Missing updated profile response');
    }
    final lockerRaw = row['assigned_locker_id'];
    return UserProfile(
      id: row['id'] as String,
      email: (row['email'] as String?) ?? '',
      displayName: (row['display_name'] as String?) ?? '',
      role: _parseRole(row['role'] as String?),
      assignedLockerId: lockerRaw is num ? lockerRaw.toInt() : null,
      isActive: (row['is_active'] as bool?) ?? true,
    );
  }

  @override
  void clearCache() {
    for (final ch in List<RealtimeChannel>.from(_channels)) {
      _client.removeChannel(ch);
    }
    _channels.clear();
    _prefsByUser.clear();
  }
}
