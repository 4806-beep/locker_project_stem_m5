import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_locker/app.dart';
import 'package:smart_locker/core/graphics/smart_locker_app_icon.dart';
import 'package:smart_locker/core/l10n/thai_copy.dart';
import 'package:smart_locker/core/theme/app_theme.dart';
import 'package:smart_locker/data/mock_auth_repository.dart';
import 'package:smart_locker/data/mock_locker_repository.dart';
import 'package:smart_locker/features/auth/startup_welcome_screen.dart';

class _ControlledDbAuthRepo extends MockAuthRepository {
  _ControlledDbAuthRepo({required super.sessionStore});

  final List<Completer<bool>> dbChecks = <Completer<bool>>[];

  @override
  Future<bool> verifyDatabaseReady() {
    final c = Completer<bool>();
    dbChecks.add(c);
    return c.future;
  }
}

void main() {
  testWidgets(
    'StartupWelcomeScreen checks database silently without loading detail text and supports retry',
    (tester) async {
      final repo = _ControlledDbAuthRepo(sessionStore: InMemorySessionStore());

      await tester.pumpWidget(
        SmartLockerApp(
          authRepository: repo,
          lockerRepository: MockLockerRepository(stepDelay: Duration.zero),
        ),
      );
      await tester.pump();

      expect(find.byType(StartupWelcomeScreen), findsOneWidget);
      expect(find.byType(SmartLockerAppIcon), findsOneWidget);
      expect(find.text(ThaiCopy.welcomeBadge), findsOneWidget);
      expect(find.text(ThaiCopy.appTitle), findsOneWidget);

      // Must NOT display loading detail text
      expect(find.textContaining('กำลังตรวจสอบ'), findsNothing);
      expect(find.textContaining('กำลังโหลด'), findsNothing);
      expect(find.textContaining('ฐานข้อมูล'), findsNothing);

      // Simulate database check failure -> shows retry CTA without navigating to Login
      repo.dbChecks.last.complete(false);
      await tester.pumpAndSettle();

      expect(find.byType(StartupWelcomeScreen), findsOneWidget);
      expect(find.text(ThaiCopy.loginNetworkError), findsOneWidget);
      expect(find.byKey(const Key('startup_retry_button')), findsOneWidget);

      // Retry succeeds -> transitions to LoginScreen
      await tester.tap(find.byKey(const Key('startup_retry_button')));
      await tester.pump();
      repo.dbChecks.last.complete(true);
      await tester.pumpAndSettle();

      expect(find.byType(StartupWelcomeScreen), findsNothing);
      expect(find.byKey(const Key('login_google')), findsOneWidget);
    },
  );

  testWidgets(
    'SharedPrefsSessionStore remembers login across app restarts when rememberMe=true and clears when false',
    (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});

      final repo1 = MockAuthRepository(sessionStore: SharedPrefsSessionStore());
      await tester.pumpWidget(
        SmartLockerApp(
          key: const Key('boot_1'),
          authRepository: repo1,
          lockerRepository: MockLockerRepository(stepDelay: Duration.zero),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('login_email')), 'locker1@gmail.com');
      await tester.enterText(find.byKey(const Key('login_password')), 'demo1234');
      await tester.ensureVisible(find.byKey(const Key('login_submit')));
      await tester.tap(find.byKey(const Key('login_submit')));
      await tester.pumpAndSettle();
      expect(find.text('ตู้ที่ 1'), findsOneWidget);

      // Cold restart with fresh repository instance restores signed-in user directly
      final repo2 = MockAuthRepository(sessionStore: SharedPrefsSessionStore());
      await tester.pumpWidget(
        SmartLockerApp(
          key: const Key('boot_2'),
          authRepository: repo2,
          lockerRepository: MockLockerRepository(stepDelay: Duration.zero),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('ตู้ที่ 1'), findsOneWidget);

      // Sign in with rememberMe=false -> next restart returns to LoginScreen
      await repo2.signOut();
      await repo2.signInWithEmail(
        email: 'locker1@gmail.com',
        password: 'demo1234',
        rememberMe: false,
      );
      final repo3 = MockAuthRepository(sessionStore: SharedPrefsSessionStore());
      await tester.pumpWidget(
        SmartLockerApp(
          key: const Key('boot_3'),
          authRepository: repo3,
          lockerRepository: MockLockerRepository(stepDelay: Duration.zero),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('login_google')), findsOneWidget);
      expect(find.text('ตู้ที่ 1'), findsNothing);
    },
  );

  testWidgets(
    'Google login cancellation and failure show clear feedback instead of silent no-op',
    (tester) async {
      final canceledRepo = MockAuthRepository(
        sessionStore: InMemorySessionStore(),
        simulateGoogleCancel: true,
      );
      await tester.pumpWidget(
        SmartLockerApp(
          key: const Key('google_cancel'),
          authRepository: canceledRepo,
          lockerRepository: MockLockerRepository(stepDelay: Duration.zero),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('login_google')));
      await tester.pumpAndSettle();
      expect(find.text(ThaiCopy.loginGoogleCanceled), findsOneWidget);

      final failedRepo = MockAuthRepository(
        sessionStore: InMemorySessionStore(),
        simulateGoogleFail: true,
      );
      await tester.pumpWidget(
        SmartLockerApp(
          key: const Key('google_fail'),
          authRepository: failedRepo,
          lockerRepository: MockLockerRepository(stepDelay: Duration.zero),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('login_google')));
      await tester.pumpAndSettle();
      expect(find.text(ThaiCopy.loginGoogleFailed), findsOneWidget);
    },
  );

  testWidgets('StartupWelcomeScreen has zero overflow at 320px width and 1.5x text scale', (tester) async {
    tester.view.physicalSize = const Size(320, 740);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
        child: MaterialApp(
          theme: AppTheme.light(),
          home: StartupWelcomeScreen(
            hasError: true,
            onRetry: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
