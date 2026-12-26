import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_locker/app.dart';
import 'package:smart_locker/core/l10n/thai_copy.dart';
import 'package:smart_locker/data/mock_auth_repository.dart';
import 'package:smart_locker/data/mock_locker_repository.dart';

void main() {
  testWidgets('admin manages newly signed-up users & servo tuning enforces safety gate', (tester) async {
    final adminAuth = MockAuthRepository(sessionStore: InMemorySessionStore());
    await adminAuth.signInWithEmail(
      email: 'admin@gmail.com',
      password: 'admin1234',
      rememberMe: true,
    );
    await tester.pumpWidget(SmartLockerApp(
      authRepository: adminAuth,
      lockerRepository: MockLockerRepository(stepDelay: Duration.zero),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text(ThaiCopy.navAdmin));
    await tester.pumpAndSettle();

    // User Management: assign newuser@gmail.com to Locker 2
    await tester.tap(find.byKey(const Key('admin_open_user_mgmt')));
    await tester.pumpAndSettle();
    expect(find.text('newuser@gmail.com'), findsOneWidget);

    await tester.tap(find.byKey(const Key('manage_user_newuser@gmail.com')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('assign_role_locker2')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('assign_save')));
    await tester.pumpAndSettle();
    expect(find.text('เจ้าของตู้ที่ 2'), findsWidgets);

    Navigator.of(tester.element(find.text(ThaiCopy.userMgmtTitle))).pop();
    await tester.pumpAndSettle();

    // Servo tuning safety gate
    await tester.tap(find.byKey(const Key('admin_open_servo_tuning')));
    await tester.pumpAndSettle();

    expect(find.text(ThaiCopy.servoSafetyBanner), findsOneWidget);
    final lockBtnBefore = tester.widget<OutlinedButton>(
      find.byKey(const Key('servo_test_l1_lock')),
    );
    expect(lockBtnBefore.onPressed, isNull);

    final stopBtn = tester.widget<FilledButton>(
      find.byKey(const Key('servo_emergency_stop')),
    );
    expect(stopBtn.onPressed, isNotNull);

    await tester.tap(find.byKey(const Key('servo_horn_ack')));
    await tester.pump();
    final lockBtnAfter = tester.widget<OutlinedButton>(
      find.byKey(const Key('servo_test_l1_lock')),
    );
    expect(lockBtnAfter.onPressed, isNotNull);
  });
}
