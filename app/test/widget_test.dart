import 'package:anybooking/app/app.dart';
import 'package:anybooking/features/auth/data/auth_repository.dart';
import 'package:anybooking/features/auth/domain/auth_user.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/fake_auth_repository.dart';

Future<FakeAuthRepository> pumpApp(
  WidgetTester tester, {
  AuthUser? user,
}) async {
  final repository = FakeAuthRepository(signedInAs: user);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [authRepositoryProvider.overrideWithValue(repository)],
      child: const AnyBookingApp(),
    ),
  );
  await tester.pumpAndSettle();
  return repository;
}

Finder navTab(String label) =>
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label));

void main() {
  testWidgets('logged-out users land on the login screen', (tester) async {
    await pumpApp(tester);
    expect(find.widgetWithText(AppBar, '登入'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('signing in goes to home, signing out returns to login', (
    tester,
  ) async {
    await pumpApp(tester);

    await tester.enterText(find.byKey(const Key('login.email')), 'a@test.dev');
    await tester.enterText(
      find.byKey(const Key('login.password')),
      'password123',
    );
    await tester.tap(find.byKey(const Key('login.submit')));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, '首頁'), findsOneWidget);

    await tester.tap(navTab('設定'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('settings.logout')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '登出'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, '登入'), findsOneWidget);
  });

  testWidgets('logged-in users can switch between customer tabs', (
    tester,
  ) async {
    await pumpApp(tester, user: const AuthUser(id: 'u1'));
    expect(find.widgetWithText(AppBar, '首頁'), findsOneWidget);

    for (final tab in ['我的預約', '對話', '設定', '首頁']) {
      await tester.tap(navTab(tab));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, tab), findsOneWidget);
    }
  });
}
