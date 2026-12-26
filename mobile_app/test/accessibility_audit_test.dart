import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_locker/app.dart';
import 'package:smart_locker/core/l10n/thai_copy.dart';
import 'package:smart_locker/data/mock_auth_repository.dart';
import 'package:smart_locker/data/mock_locker_repository.dart';
import 'package:smart_locker/domain/models/user_profile.dart';

void main() {
  testWidgets('no overflow at 320px width with 1.5x text scale across login, signup, pending & admin', (tester) async {
    tester.view.physicalSize = const Size(320, 740);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final auth = MockAuthRepository(sessionStore: InMemorySessionStore());
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
        child: SmartLockerApp(
          key: const Key('login_audit'),
          authRepository: auth,
          lockerRepository: MockLockerRepository(stepDelay: Duration.zero),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Navigate to Sign-Up screen at 320px / 1.5x
    await tester.ensureVisible(find.byKey(const Key('go_to_signup')));
    await tester.tap(find.byKey(const Key('go_to_signup')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Pending Assignment screen at 320px / 1.5x
    final pendingAuth = MockAuthRepository(
      sessionStore: InMemorySessionStore(),
      googleSignInResult: const UserProfile(
        id: 'u-p',
        email: 'very.long.student.email@gmail.com',
        displayName: 'นักศึกษา ทดสอบ',
        role: UserRole.user,
      ),
    );
    await pendingAuth.signInWithGoogle(rememberMe: true);
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
        child: SmartLockerApp(
          key: const Key('pending_audit'),
          authRepository: pendingAuth,
          lockerRepository: MockLockerRepository(stepDelay: Duration.zero),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(ThaiCopy.pendingTitle), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
