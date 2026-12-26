import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_locker/app.dart';
import 'package:smart_locker/core/l10n/thai_copy.dart';
import 'package:smart_locker/data/mock_auth_repository.dart';
import 'package:smart_locker/data/mock_locker_repository.dart';

void main() {
  testWidgets('owner (Plan B) sees cardless PIN flow only, generates 4-digit PIN 0->50->100%, 10s mask & 1m expiry', (tester) async {
    final store = InMemorySessionStore();
    final auth = MockAuthRepository(sessionStore: store);
    await auth.signInWithEmail(
      email: 'locker1@gmail.com',
      password: 'demo1234',
      rememberMe: true,
    );
    final lockerRepo = MockLockerRepository(stepDelay: const Duration(milliseconds: 50));

    await tester.pumpWidget(SmartLockerApp(
      authRepository: auth,
      lockerRepository: lockerRepo,
    ));
    await tester.pumpAndSettle();

    expect(find.text('ตู้ที่ 1'), findsOneWidget);
    expect(find.text('ตู้ที่ 2'), findsNothing);
    expect(find.text(ThaiCopy.navAdmin), findsNothing);
    // Plan B: Owner has generate PIN button, NOT remote unlock button
    expect(find.byKey(const Key('owner_generate_pin_button')), findsOneWidget);
    expect(find.text(ThaiCopy.unlockLocker), findsNothing);
    expect(find.text(ThaiCopy.pinEmptyHint), findsOneWidget);

    // Tap Generate Single-Use PIN -> 0% -> 50% -> 100%
    await tester.tap(find.byKey(const Key('owner_generate_pin_button')));
    await tester.pump();
    expect(find.text('0%'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 60));
    expect(find.text('50%'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 60));
    expect(find.text('100%'), findsOneWidget);
    await tester.pump();

    // Active OTP masked by default + countdown shown + regenerate available
    expect(find.text('• • • •'), findsOneWidget);
    expect(find.textContaining('เหลือเวลา'), findsOneWidget);
    expect(find.byKey(const Key('otp_regenerate_button')), findsOneWidget);

    // Reveal -> masks again after 10s
    await tester.tap(find.byKey(const Key('otp_reveal_button')));
    await tester.pump();
    expect(find.text('• • • •'), findsNothing);

    await tester.pump(const Duration(seconds: 10));
    expect(find.text('• • • •'), findsOneWidget);
  });

  testWidgets('generate PIN timeout shows retry CTA when device fails to ack', (tester) async {
    final store = InMemorySessionStore();
    final auth = MockAuthRepository(sessionStore: store);
    await auth.signInWithEmail(
      email: 'locker1@gmail.com',
      password: 'demo1234',
      rememberMe: true,
    );
    final lockerRepo = MockLockerRepository(
      stepDelay: const Duration(milliseconds: 20),
      simulateTimeout: true,
    );

    await tester.pumpWidget(SmartLockerApp(
      authRepository: auth,
      lockerRepository: lockerRepo,
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('owner_generate_pin_button')));
    await tester.pumpAndSettle();

    expect(find.text(ThaiCopy.cmdTimeout), findsOneWidget);
    expect(find.text(ThaiCopy.retry), findsOneWidget);
  });
}
