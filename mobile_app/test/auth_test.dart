import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_locker/app.dart';
import 'package:smart_locker/core/l10n/thai_copy.dart';
import 'package:smart_locker/data/mock_auth_repository.dart';
import 'package:smart_locker/data/mock_locker_repository.dart';
import 'package:smart_locker/domain/models/user_profile.dart';
import 'package:smart_locker/domain/repositories/auth_repository.dart';

void main() {
  test('rememberMe restores session; rememberMe=false clears it on boot', () async {
    final store = InMemorySessionStore();
    final repo = MockAuthRepository(sessionStore: store);

    final s1 = await repo.signInWithEmail(
      email: 'locker1@gmail.com',
      password: 'demo1234',
      rememberMe: true,
    );
    expect(s1.user.email, 'locker1@gmail.com');
    expect((await repo.restoreSession())?.user.email, 'locker1@gmail.com');

    await repo.signOut();
    expect(await repo.restoreSession(), isNull);

    await repo.signInWithEmail(
      email: 'locker1@gmail.com',
      password: 'demo1234',
      rememberMe: false,
    );
    expect(await repo.restoreSession(), isNull);
  });

  test('disabled account is blocked with disabledAccount reason', () async {
    final repo = MockAuthRepository(sessionStore: InMemorySessionStore());
    expect(
      () => repo.signInWithEmail(
        email: 'disabled@gmail.com',
        password: 'demo1234',
        rememberMe: false,
      ),
      throwsA(
        isA<AuthException>().having(
          (e) => e.reason,
          'reason',
          AuthFailureReason.disabledAccount,
        ),
      ),
    );
  });

  test('5 failed logins trigger 30s lockout that does not extend on extra taps', () async {
    var now = DateTime(2026, 1, 1, 12, 0, 0);
    final repo = MockAuthRepository(
      sessionStore: InMemorySessionStore(),
      clock: () => now,
    );

    for (var i = 0; i < 4; i++) {
      await expectLater(
        () => repo.signInWithEmail(
          email: 'locker1@gmail.com',
          password: 'wrong',
          rememberMe: false,
        ),
        throwsA(
          isA<AuthException>().having(
            (e) => e.reason,
            'r',
            AuthFailureReason.invalidCredentials,
          ),
        ),
      );
    }

    await expectLater(
      () => repo.signInWithEmail(
        email: 'locker1@gmail.com',
        password: 'wrong',
        rememberMe: false,
      ),
      throwsA(
        isA<AuthException>()
            .having((e) => e.reason, 'r', AuthFailureReason.lockedOut)
            .having((e) => e.remainingSeconds, 'sec', 30),
      ),
    );

    now = now.add(const Duration(seconds: 10));
    await expectLater(
      () => repo.signInWithEmail(
        email: 'locker1@gmail.com',
        password: 'demo1234',
        rememberMe: false,
      ),
      throwsA(
        isA<AuthException>()
            .having((e) => e.reason, 'r', AuthFailureReason.lockedOut)
            .having((e) => e.remainingSeconds, 'sec', 20),
      ),
    );
  });

  testWidgets('Google sign-in for unassigned user shows Pending Assignment and refreshes after admin assigns locker', (tester) async {
    final repo = MockAuthRepository(
      sessionStore: InMemorySessionStore(),
      googleSignInResult: const UserProfile(
        id: 'u-google-1',
        email: 'student.google@gmail.com',
        displayName: 'นักศึกษา ทดสอบ',
        role: UserRole.user,
      ),
    );

    await tester.pumpWidget(SmartLockerApp(
      authRepository: repo,
      lockerRepository: MockLockerRepository(stepDelay: Duration.zero),
      useMockBackend: false,
    ));
    await tester.pumpAndSettle();

    expect(find.text(ThaiCopy.demoBadge), findsNothing);
    await tester.tap(find.byKey(const Key('login_google')));
    await tester.pumpAndSettle();

    // Unassigned user isolation: sees Pending screen, zero locker or OTP
    expect(find.text(ThaiCopy.pendingTitle), findsOneWidget);
    expect(find.text('student.google@gmail.com'), findsOneWidget);
    expect(find.text('ตู้ที่ 1'), findsNothing);
    expect(find.text('• • • •'), findsNothing);

    // Simulate admin assigning Locker 1
    repo.updateDemoProfile(const UserProfile(
      id: 'u-google-1',
      email: 'student.google@gmail.com',
      displayName: 'นักศึกษา ทดสอบ',
      role: UserRole.owner,
      assignedLockerId: 1,
    ));

    await tester.tap(find.byKey(const Key('pending_refresh')));
    await tester.pumpAndSettle();

    expect(find.text(ThaiCopy.pendingTitle), findsNothing);
    expect(find.text('ตู้ที่ 1'), findsOneWidget);
    expect(find.text(ThaiCopy.navAdmin), findsNothing);
  });

  testWidgets('Sign-up validates Gmail restriction when enabled & forgot password sends reset confirmation', (tester) async {
    final repo = MockAuthRepository(sessionStore: InMemorySessionStore());

    await tester.pumpWidget(SmartLockerApp(
      authRepository: repo,
      lockerRepository: MockLockerRepository(stepDelay: Duration.zero),
      useMockBackend: true,
      restrictSignupToGmail: true,
    ));
    await tester.pumpAndSettle();

    expect(find.text(ThaiCopy.demoBadge), findsOneWidget);

    // Forgot password flow
    await tester.ensureVisible(find.byKey(const Key('login_forgot_password')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('login_forgot_password')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('forgot_email')), 'locker1@gmail.com');
    await tester.tap(find.byKey(const Key('forgot_submit')));
    await tester.pumpAndSettle();
    expect(find.text(ThaiCopy.forgotPasswordSent), findsOneWidget);
    await tester.tap(find.text(ThaiCopy.close));
    await tester.pumpAndSettle();

    // Navigate to Sign-up
    await tester.ensureVisible(find.byKey(const Key('go_to_signup')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('go_to_signup')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('signup_name')), 'ผู้ใช้ใหม่');
    await tester.enterText(find.byKey(const Key('signup_email')), 'user@yahoo.com');
    await tester.enterText(find.byKey(const Key('signup_password')), 'password123');
    await tester.enterText(find.byKey(const Key('signup_confirm_password')), 'password123');

    await tester.ensureVisible(find.byKey(const Key('signup_submit')));
    await tester.tap(find.byKey(const Key('signup_submit')));
    await tester.pumpAndSettle();
    expect(
      find.text('กรุณาใช้อีเมล @gmail.com สำหรับการสมัครสมาชิก'),
      findsOneWidget,
    );

    // Valid Gmail proceeds to Pending Assignment
    await tester.enterText(find.byKey(const Key('signup_email')), 'fresh.user@gmail.com');
    await tester.ensureVisible(find.byKey(const Key('signup_submit')));
    await tester.tap(find.byKey(const Key('signup_submit')));
    await tester.pumpAndSettle();
    expect(find.text(ThaiCopy.pendingTitle), findsOneWidget);
  });
}
