import 'package:anybooking/app/app.dart';
import 'package:anybooking/features/auth/data/auth_repository.dart';
import 'package:anybooking/features/booking/data/booking_realtime.dart';
import 'package:anybooking/features/booking/data/booking_repository.dart';
import 'package:anybooking/features/calendar_sync/data/calendar_sync_controller.dart';
import 'package:anybooking/features/calendar_sync/ui/calendar_ask.dart';
import 'package:anybooking/features/shop/data/shop_repository.dart';
import 'package:anybooking/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_auth_repository.dart';
import '../../helpers/fake_booking_realtime.dart';
import '../../helpers/fake_booking_repository.dart';
import '../../helpers/fake_calendar_gateway.dart';
import '../../helpers/fake_calendar_preferences.dart';
import '../../helpers/fake_shop_repository.dart';

const question = '預約確認後，要自動加入手機行事曆嗎？';

void main() {
  late FakeCalendarGateway calendar;
  late FakeCalendarPreferences prefs;

  setUp(() {
    calendar = FakeCalendarGateway();
    prefs = FakeCalendarPreferences();
  });

  Future<void> pumpAndAsk(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          calendarGatewayProvider.overrideWithValue(calendar),
          calendarPreferencesProvider.overrideWithValue(prefs),
          // 允許後會觸發同步：以未登入的假資料讓它直接結束
          authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
          bookingRepositoryProvider.overrideWithValue(FakeBookingRepository()),
          shopRepositoryProvider.overrideWithValue(FakeShopRepository()),
          bookingRealtimeProvider.overrideWithValue(FakeBookingRealtime()),
        ],
        child: MaterialApp(
          locale: appLocale,
          supportedLocales: const [appLocale],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: Consumer(
            builder: (context, ref, _) => Scaffold(
              body: TextButton(
                onPressed: () => askCalendarSyncIfNeeded(context, ref),
                child: const Text('ask'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('ask'));
    await tester.pumpAndSettle();
  }

  testWidgets('accepting with permission enables auto sync', (tester) async {
    calendar.granted = false;
    await pumpAndAsk(tester);
    expect(find.text(question), findsOneWidget);
    await tester.tap(find.byKey(const Key('calendarAsk.yes')));
    await tester.pumpAndSettle();
    expect(calendar.calls, contains('requestPermission'));
    expect(prefs.auto, isTrue);
    expect(find.text('需要行事曆權限才能自動加入，可以到系統設定開啟'), findsNothing);
  });

  testWidgets('denied permission stores false and offers settings', (
    tester,
  ) async {
    calendar
      ..granted = false
      ..grantOnRequest = false;
    await pumpAndAsk(tester);
    await tester.tap(find.byKey(const Key('calendarAsk.yes')));
    await tester.pumpAndSettle();
    expect(prefs.auto, isFalse);
    expect(find.text('需要行事曆權限才能自動加入，可以到系統設定開啟'), findsOneWidget);

    await tester.tap(find.text('前往設定'));
    await tester.pumpAndSettle();
    expect(calendar.calls, contains('openSettings'));
  });

  testWidgets('declining stores false without asking for permission', (
    tester,
  ) async {
    await pumpAndAsk(tester);
    await tester.tap(find.byKey(const Key('calendarAsk.no')));
    await tester.pumpAndSettle();
    expect(prefs.auto, isFalse);
    expect(calendar.calls, isEmpty);
  });

  testWidgets('does not ask again once answered', (tester) async {
    prefs.auto = false;
    await pumpAndAsk(tester);
    expect(find.text(question), findsNothing);
  });
}
