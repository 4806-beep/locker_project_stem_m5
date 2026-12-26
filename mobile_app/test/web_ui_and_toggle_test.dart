import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_locker/app.dart';
import 'package:smart_locker/core/l10n/thai_copy.dart';
import 'package:smart_locker/core/theme/app_theme.dart';
import 'package:smart_locker/core/widgets/app_toggle_row.dart';
import 'package:smart_locker/data/mock_auth_repository.dart';
import 'package:smart_locker/data/mock_locker_repository.dart';
import 'package:smart_locker/domain/models/notification_prefs.dart';
import 'package:smart_locker/domain/models/user_profile.dart';
import 'package:smart_locker/features/settings/settings_screen.dart';

/// Simulates a backend stream that emits only the initial snapshot (e.g., when
/// Realtime is delayed/offline) and can optionally fail on [updatePrefs].
class _SilentPrefsLockerRepo extends MockLockerRepository {
  bool failOnUpdate = false;
  NotificationPrefs? lastSaved;

  @override
  Stream<NotificationPrefs> watchPrefs(UserProfile user) {
    final controller = StreamController<NotificationPrefs>();
    controller.add(const NotificationPrefs());
    return controller.stream;
  }

  @override
  Future<void> updatePrefs(UserProfile user, NotificationPrefs prefs) async {
    await Future<void>.delayed(const Duration(milliseconds: 10));
    if (failOnUpdate) {
      throw Exception('Simulated network error');
    }
    lastSaved = prefs;
  }
}

void main() {
  const owner = UserProfile(
    id: 'u-l1',
    email: 'locker1@gmail.com',
    displayName: 'เจ้าของตู้ที่ 1',
    role: UserRole.owner,
    assignedLockerId: 1,
  );

  testWidgets(
    'SettingsScreen toggles work immediately even when stream does not re-emit and rollback on error',
    (tester) async {
      final repo = _SilentPrefsLockerRepo();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: SettingsScreen(
              user: owner,
              repository: repo,
              onSignOut: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Initially: push=true, tamper=true, otpLockScreen=false
      expect(
        tester.widget<AppToggleRow>(find.byKey(const Key('toggle_push_enabled'))).value,
        isTrue,
      );
      expect(
        tester.widget<AppToggleRow>(find.byKey(const Key('toggle_otp_lockscreen'))).value,
        isFalse,
      );

      // Tap push toggle OFF -> flips immediately
      await tester.tap(find.byKey(const Key('toggle_push_enabled')));
      await tester.pump();
      expect(
        tester.widget<AppToggleRow>(find.byKey(const Key('toggle_push_enabled'))).value,
        isFalse,
      );
      await tester.pumpAndSettle();
      expect(repo.lastSaved?.pushEnabled, isFalse);

      // Tap OTP lockscreen toggle ON -> flips immediately & updates subtitle
      await tester.tap(find.byKey(const Key('toggle_otp_lockscreen')));
      await tester.pump();
      expect(
        tester.widget<AppToggleRow>(find.byKey(const Key('toggle_otp_lockscreen'))).value,
        isTrue,
      );
      expect(find.text('แสดงรหัสชั่วคราว'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(repo.lastSaved?.showOtpOnLockScreen, isTrue);

      // When backend fails, toggle rolls back and shows error SnackBar
      repo.failOnUpdate = true;
      await tester.tap(find.byKey(const Key('toggle_tamper_alerts')));
      await tester.pump();
      expect(
        tester.widget<AppToggleRow>(find.byKey(const Key('toggle_tamper_alerts'))).value,
        isFalse,
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<AppToggleRow>(find.byKey(const Key('toggle_tamper_alerts'))).value,
        isTrue,
      );
      expect(find.text('บันทึกการตั้งค่าไม่สำเร็จ'), findsOneWidget);
    },
  );

  testWidgets('AppToggleRow responds to horizontal drag gestures', (tester) async {
    var value = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => AppToggleRow(
              key: const Key('drag_toggle'),
              title: 'ทดสอบลากสวิตช์',
              value: value,
              onChanged: (next) => setState(() => value = next),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final toggleBox = tester.getRect(find.byKey(const Key('drag_toggle')));
    // Drag right on the switch pill area (right side of row)
    final pillCenter = Offset(toggleBox.right - 36, toggleBox.center.dy);
    await tester.dragFrom(pillCenter, const Offset(30, 0));
    await tester.pumpAndSettle();
    expect(value, isTrue);

    // Drag left on the switch pill area
    await tester.dragFrom(pillCenter, const Offset(-30, 0));
    await tester.pumpAndSettle();
    expect(value, isFalse);
  });

  testWidgets(
    'Desktop Web (1280x800) renders split Login showcase, Sidebar shell, Overview strip, and 2-column Admin grid without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final auth = MockAuthRepository(sessionStore: InMemorySessionStore());
      final lockerRepo = MockLockerRepository(stepDelay: Duration.zero);

      await tester.pumpWidget(
        SmartLockerApp(
          authRepository: auth,
          lockerRepository: lockerRepo,
        ),
      );
      await tester.pumpAndSettle();

      // Split showcase visible on Desktop Login
      expect(find.byKey(const Key('auth_web_showcase')), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Sign in as Admin -> Desktop Sidebar + 2-column Dashboard grid
      await tester.enterText(find.byKey(const Key('login_email')), 'admin@gmail.com');
      await tester.enterText(find.byKey(const Key('login_password')), 'admin1234');
      await tester.tap(find.byKey(const Key('login_submit')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('web_desktop_sidebar')), findsOneWidget);
      expect(find.byKey(const Key('dashboard_overview_strip')), findsOneWidget);
      expect(find.byKey(const Key('dashboard_wide_grid')), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Navigate via Desktop Sidebar to Settings and toggle switch
      await tester.tap(find.text(ThaiCopy.navSettings));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('toggle_otp_lockscreen')), findsOneWidget);
      await tester.tap(find.byKey(const Key('toggle_otp_lockscreen')));
      await tester.pumpAndSettle();
      expect(
        tester.widget<AppToggleRow>(find.byKey(const Key('toggle_otp_lockscreen'))).value,
        isTrue,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
