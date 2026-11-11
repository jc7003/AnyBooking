import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anybooking/app/app.dart';

void main() {
  testWidgets('bottom navigation switches between customer tabs', (
    tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: AnyBookingApp()));
    await tester.pumpAndSettle();

    // 預設在首頁
    expect(find.widgetWithText(AppBar, '首頁'), findsOneWidget);

    for (final tab in ['我的預約', '對話', '設定', '首頁']) {
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(tab),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, tab), findsOneWidget);
    }
  });
}
