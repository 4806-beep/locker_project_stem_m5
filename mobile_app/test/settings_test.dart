import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_locker/app.dart';
import 'package:smart_locker/core/l10n/thai_copy.dart';
import 'package:smart_locker/data/mock_auth_repository.dart';
import 'package:smart_locker/data/mock_locker_repository.dart';

void main() {
  testWidgets('settings displays email, OTP lock-screen defaults OFF, Wi-Fi guide shows 3 steps, logout wipes state', (tester) async {
    final store = InMemorySessionStore();
    final auth = MockAuthRepository(sessionStore: store);
    await auth.signInWithEmail(
      email: 'locker1@gmail.com',
      password: 'demo1234',
      rememberMe: true,
    );

    await tester.pumpWidget(SmartLockerApp(
      authRepository: auth,
      lockerRepository: MockLockerRepository(stepDelay: Duration.zero),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text(ThaiCopy.navSettings));
    await tester.pumpAndSettle();

    expect(find.text('locker1@gmail.com'), findsOneWidget);
    expect(find.text('เจ้าของตู้ที่ 1'), findsAtLeastNWidgets(2));
    expect(find.text(ThaiCopy.notifOtpPrivacyPreview), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('open_wifi_guide')));
    await tester.tap(find.byKey(const Key('open_wifi_guide')));
    await tester.pumpAndSettle();
    expect(find.text('1/3'), findsOneWidget);
    expect(find.text('2/3'), findsOneWidget);
    expect(find.text('3/3'), findsOneWidget);
    expect(find.textContaining('SmartLocker-Setup'), findsWidgets);

    Navigator.of(tester.element(find.text('1/3'))).pop();
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('settings_sign_out')));
    await tester.tap(find.byKey(const Key('settings_sign_out')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(ThaiCopy.signOut).last);
    await tester.pumpAndSettle();

    expect(await store.read(), isNull);
    expect(find.text(ThaiCopy.loginTitle), findsOneWidget);
  });
}
