import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_locker/app.dart';
import 'package:smart_locker/core/config/app_config.dart';
import 'package:smart_locker/core/l10n/thai_copy.dart';
import 'package:smart_locker/core/theme/app_theme.dart';
import 'package:smart_locker/data/mock_auth_repository.dart';
import 'package:smart_locker/data/mock_locker_repository.dart';
import 'package:smart_locker/data/supabase_locker_repository.dart';
import 'package:smart_locker/domain/models/activity_event.dart';
import 'package:smart_locker/domain/models/locker_unit.dart';
import 'package:smart_locker/domain/models/notification_prefs.dart';
import 'package:smart_locker/domain/models/user_profile.dart';
import 'package:smart_locker/features/activity/activity_screen.dart';
import 'package:smart_locker/features/admin/servo_tuning_screen.dart';
import 'package:smart_locker/features/dashboard/dashboard_screen.dart';
import 'package:smart_locker/features/dashboard/widgets/otp_display_box.dart';
import 'package:smart_locker/features/settings/settings_screen.dart';

class _CountingLockerRepo extends MockLockerRepository {
  _CountingLockerRepo({super.stepDelay = const Duration(milliseconds: 20)});

  int watchLockersCalls = 0;
  int watchActivityCalls = 0;
  int watchPrefsCalls = 0;
  int clearCacheCalls = 0;

  @override
  Stream<List<LockerUnit>> watchLockers(UserProfile user) {
    watchLockersCalls++;
    return super.watchLockers(user);
  }

  @override
  Stream<List<ActivityEvent>> watchActivity(UserProfile user) {
    watchActivityCalls++;
    return super.watchActivity(user);
  }

  @override
  Stream<NotificationPrefs> watchPrefs(UserProfile user) {
    watchPrefsCalls++;
    return super.watchPrefs(user);
  }

  @override
  void clearCache() {
    clearCacheCalls++;
    super.clearCache();
  }
}

class _StreamAuthRepo extends MockAuthRepository {
  _StreamAuthRepo() : super(sessionStore: InMemorySessionStore());

  final _ctrl = StreamController<AuthSession?>.broadcast();

  @override
  Stream<AuthSession?> get authChanges => _ctrl.stream;

  void emitSession(AuthSession? session) => _ctrl.add(session);

  Future<void> dispose() => _ctrl.close();
}

void main() {
  test('BUG-01: mapLockerUnits uses presence RPC even when lockers.updated_at is stale', () {
    final now = DateTime.utc(2026, 12, 23, 15, 0, 0);
    final staleUpdated = now.subtract(const Duration(hours: 3)).toIso8601String();
    final recentPoll = now.subtract(const Duration(seconds: 5)).toIso8601String();

    final units = [
      <String, dynamic>{
        'id': 1,
        'label': 'ตู้ที่ 1',
        'status': 'locked',
        'lockout_remaining_sec': 0,
        'updated_at': staleUpdated,
      },
      <String, dynamic>{
        'id': 2,
        'label': 'ตู้ที่ 2',
        'status': 'open',
        'lockout_remaining_sec': 0,
        'updated_at': now.subtract(const Duration(seconds: 10)).toIso8601String(),
      },
    ];

    final otps = [
      <String, dynamic>{
        'locker_id': 1,
        'otp_code': '4821',
        'expires_at': now.add(const Duration(seconds: 45)).toIso8601String(),
      },
    ];

    final presence = [
      <String, dynamic>{
        'locker_id': 1,
        'is_online': true,
        'last_seen_at': recentPoll,
      },
      <String, dynamic>{
        'locker_id': 2,
        'is_online': false,
        'last_seen_at': staleUpdated,
      },
    ];

    final mapped = SupabaseLockerRepository.mapLockerUnits(
      lockerRows: units,
      otpRows: otps,
      presenceRows: presence,
      clockNowUtc: now,
    );
    expect(mapped[0].isOnline, isTrue);
    expect(mapped[0].activeOtp, '4821');
    expect(mapped[1].isOnline, isFalse);

    // Fallback when presence RPC rows are absent + expired OTP filtering
    final fallbackUnits = SupabaseLockerRepository.mapLockerUnits(
      lockerRows: units,
      otpRows: [
        <String, dynamic>{
          'locker_id': 1,
          'otp_code': '9999',
          'expires_at': now.subtract(const Duration(seconds: 1)).toIso8601String(),
        },
      ],
      clockNowUtc: now,
    );
    expect(fallbackUnits[0].isOnline, isFalse);
    expect(fallbackUnits[0].activeOtp, isNull);
    expect(fallbackUnits[1].isOnline, isTrue);
  });

  testWidgets('BUG-02: DashboardScreen, ActivityScreen, and SettingsScreen cache streams across setState', (tester) async {
    final repo = _CountingLockerRepo(stepDelay: const Duration(milliseconds: 20));
    const owner = UserProfile(
      id: 'u-l1',
      email: 'locker1@gmail.com',
      displayName: 'เจ้าของตู้ที่ 1',
      role: UserRole.owner,
      assignedLockerId: 1,
    );

    // DashboardScreen across 0 -> 50 -> 100% setState ticks
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: DashboardScreen(user: owner, repository: repo),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('owner_generate_pin_button')));
    await tester.pump(const Duration(milliseconds: 30));
    await tester.pump(const Duration(milliseconds: 30));
    expect(repo.watchLockersCalls, 1);

    // ActivityScreen across filter toggles
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: ActivityScreen(user: owner, repository: repo),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text(ThaiCopy.filterAlerts));
    await tester.pump();
    await tester.tap(find.text(ThaiCopy.filterOpenClose));
    await tester.pump();
    expect(repo.watchActivityCalls, 1);

    // SettingsScreen across toggle taps
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: SettingsScreen(user: owner, repository: repo, onSignOut: () {}),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('toggle_otp_lockscreen')));
    await tester.pump();
    expect(repo.watchPrefsCalls, 1);
  });

  testWidgets('BUG-03: OtpDisplayBox defers onExpired callback cleanly when already expired', (tester) async {
    var expiredCount = 0;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setParentState) => OtpDisplayBox(
              otp: '1234',
              expiresAt: DateTime.now().subtract(const Duration(seconds: 2)),
              onExpired: () => setParentState(() => expiredCount++),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(expiredCount, 1);
    expect(find.text('หมดอายุแล้ว'), findsOneWidget);
  });

  testWidgets('BUG-04: ServoTuningScreen supports Locker 1 & 2, safety gate, bounds clamping, and stop', (tester) async {
    final repo = MockLockerRepository(stepDelay: Duration.zero);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: ServoTuningScreen(repository: repo),
      ),
    );
    await tester.pump();

    final l2BtnBefore = tester.widget<OutlinedButton>(
      find.byKey(const Key('servo_test_l2_lock')),
    );
    expect(l2BtnBefore.onPressed, isNull);

    // Emergency Stop works even while checkbox is unchecked
    await tester.tap(find.byKey(const Key('servo_emergency_stop')));
    await tester.pump();
    expect(repo.emergencyStopCount, 1);

    await tester.tap(find.byKey(const Key('servo_horn_ack')));
    await tester.pump();

    // Test Locker 2 Unlock preset
    await tester.ensureVisible(find.byKey(const Key('servo_test_l2_unlock')));
    await tester.tap(find.byKey(const Key('servo_test_l2_unlock')));
    await tester.pumpAndSettle();
    expect(repo.lastServoTest, (lockerId: 2, pulseUs: 1300, durationMs: 350));

    // Repository clamps out-of-range pulse and duration to 500..2500 us / 1..3000 ms
    await tester.runAsync(() => repo.testServoPulse(2, 9999, 99999));
    expect(repo.lastServoTest, (lockerId: 2, pulseUs: 2500, durationMs: 3000));
  });

  testWidgets('BUG-05: SmartLockerApp clears cache & session on external signedOut event', (tester) async {
    final authRepo = _StreamAuthRepo();
    addTearDown(authRepo.dispose);
    final lockerRepo = _CountingLockerRepo(stepDelay: Duration.zero);

    final session = await authRepo.signInWithEmail(
      email: 'locker1@gmail.com',
      password: 'demo1234',
      rememberMe: true,
    );

    await tester.pumpWidget(
      SmartLockerApp(
        authRepository: authRepo,
        lockerRepository: lockerRepo,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('ตู้ที่ 1'), findsOneWidget);

    authRepo.emitSession(null);
    await tester.pumpAndSettle();
    expect(lockerRepo.clearCacheCalls, 1);
    expect(find.text(ThaiCopy.loginTitle), findsOneWidget);

    // Re-emitting valid session restores shell cleanly
    authRepo.emitSession(session);
    await tester.pumpAndSettle();
    expect(find.text('ตู้ที่ 1'), findsOneWidget);
  });

  test('BUG-06: AppConfig blocks release mock mode and literal placeholder secrets', () {
    expect(
      AppConfig.validateConfiguration(
        isReleaseMode: true,
        useMockOverride: true,
      ),
      isNotNull,
    );
    expect(
      AppConfig.validateConfiguration(
        isReleaseMode: false,
        useMockOverride: true,
      ),
      isNull,
    );
    expect(
      AppConfig.validateConfiguration(
        isReleaseMode: true,
        useMockOverride: false,
        supabaseUrlOverride: 'https://<SUPABASE_PROJECT_REF>.supabase.co',
        supabaseAnonKeyOverride: 'sb_publishable_valid',
      ),
      isNotNull,
    );
    expect(
      AppConfig.validateConfiguration(
        isReleaseMode: true,
        useMockOverride: false,
        isWebOverride: false,
        platform: TargetPlatform.iOS,
        supabaseUrlOverride: 'https://clabphaughtqekhizygl.supabase.co',
        supabaseAnonKeyOverride: 'sb_publishable_valid',
        googleWebClientIdOverride: 'web.apps.googleusercontent.com',
        googleIosClientIdOverride: '<GOOGLE_IOS_CLIENT_ID>',
      ),
      isNotNull,
    );
    expect(
      AppConfig.validateConfiguration(
        isReleaseMode: true,
        useMockOverride: false,
        isWebOverride: true,
        supabaseUrlOverride: 'https://clabphaughtqekhizygl.supabase.co',
        supabaseAnonKeyOverride: 'sb_publishable_valid',
        googleWebClientIdOverride: 'web.apps.googleusercontent.com',
        googleIosClientIdOverride: '<GOOGLE_IOS_CLIENT_ID>',
      ),
      isNull,
    );
    expect(AppConfig.cleanClientId('<GOOGLE_IOS_CLIENT_ID>'), '');
    expect(AppConfig.cleanClientId('abc.apps.googleusercontent.com'), 'abc.apps.googleusercontent.com');
  });
}
