import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_locker/app.dart';
import 'package:smart_locker/core/l10n/thai_copy.dart';
import 'package:smart_locker/data/mock_auth_repository.dart';
import 'package:smart_locker/data/mock_locker_repository.dart';

void main() {
  testWidgets('owner never sees system lockout alerts; admin sees them', (tester) async {
    final ownerAuth = MockAuthRepository(sessionStore: InMemorySessionStore());
    await ownerAuth.signInWithEmail(
      email: 'locker1@gmail.com',
      password: 'demo1234',
      rememberMe: true,
    );
    await tester.pumpWidget(SmartLockerApp(
      key: const Key('owner'),
      authRepository: ownerAuth,
      lockerRepository: MockLockerRepository(stepDelay: Duration.zero),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text(ThaiCopy.navActivity));
    await tester.pumpAndSettle();
    expect(find.text('ระงับกดรหัสชั่วคราว 30 วินาที'), findsNothing);

    await tester.tap(find.text(ThaiCopy.filterAlerts));
    await tester.pumpAndSettle();
    expect(find.text('แจ้งเตือนการเปิดตู้โดยไม่ได้รับอนุญาต'), findsOneWidget);

    final adminAuth = MockAuthRepository(sessionStore: InMemorySessionStore());
    await adminAuth.signInWithEmail(
      email: 'admin@gmail.com',
      password: 'admin1234',
      rememberMe: true,
    );
    await tester.pumpWidget(SmartLockerApp(
      key: const Key('admin'),
      authRepository: adminAuth,
      lockerRepository: MockLockerRepository(stepDelay: Duration.zero),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text(ThaiCopy.navActivity));
    await tester.pumpAndSettle();
    expect(find.text('ระงับกดรหัสชั่วคราว 30 วินาที'), findsOneWidget);
  });
}
