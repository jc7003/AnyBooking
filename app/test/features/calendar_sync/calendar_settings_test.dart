import 'package:anybooking/app/app.dart';
import 'package:anybooking/features/auth/data/auth_repository.dart';
import 'package:anybooking/features/booking/data/booking_realtime.dart';
import 'package:anybooking/features/booking/data/booking_repository.dart';
import 'package:anybooking/features/calendar_sync/data/calendar_settings_controller.dart';
import 'package:anybooking/features/calendar_sync/data/calendar_sync_controller.dart';
import 'package:anybooking/features/calendar_sync/ui/settings/calendar_settings_view.dart';
import 'package:anybooking/features/calendar_sync/ui/settings/calendar_settings_view_model.dart';
import 'package:anybooking/features/shop/data/shop_repository.dart';
import 'package:anybooking/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_auth_repository.dart';
import '../../helpers/fake_booking_realtime.dart';
import '../../helpers/fake_booking_repository.dart';
import '../../helpers/fake_calendar_gateway.dart';
import '../../helpers/fake_calendar_preferences.dart';
import '../../helpers/fake_shop_repository.dart';

void main() {
  late FakeCalendarGateway calendar;
  late FakeCalendarPreferences prefs;

  setUp(() {
    calendar = FakeCalendarGateway();
    prefs = FakeCalendarPreferences(auto: false);
  });

  List<Override> overrides() => [
    calendarGatewayProvider.overrideWithValue(calendar),
    calendarPreferencesProvider.overrideWithValue(prefs),
    // 打開開關後會觸發同步：以未登入的假資料讓它直接結束
    authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
    bookingRepositoryProvider.overrideWithValue(FakeBookingRepository()),
    shopRepositoryProvider.overrideWithValue(FakeShopRepository()),
    bookingRealtimeProvider.overrideWithValue(FakeBookingRealtime()),
  ];

  group('CalendarSettingsViewModel', () {
    late ProviderContainer container;
    setUp(() {
      container = ProviderContainer(
        overrides: overrides(),
        retry: (_, _) => null,
      );
    });
    tearDown(() => container.dispose());

    CalendarSettingsViewModel vm() =>
        container.read(calendarSettingsViewModelProvider.notifier);
    // 每個測試先設定好假資料，第一次呼叫時才建立 ViewModel
    Future<CalendarSettingsState> state() {
      container.listen(calendarSettingsViewModelProvider, (_, _) {});
      return container.read(calendarSettingsViewModelProvider.future);
    }

    test('loads preference, permission and calendars', () async {
      prefs.calendar = 'c2';
      final s = await state();
      expect(s.autoSync, isFalse);
      expect(s.hasPermission, isTrue);
      expect(s.calendars.map((c) => c.id), ['c1', 'c2']);
      expect(s.selectedCalendar?.name, '工作');
    });

    test('without permission no calendars are listed', () async {
      calendar.granted = false;
      final s = await state();
      expect(s.hasPermission, isFalse);
      expect(s.calendars, isEmpty);
    });

    test('a removed calendar falls back to the device default', () async {
      prefs.calendar = 'gone';
      expect((await state()).selectedCalendar, isNull);
    });

    test('turning on asks for permission', () async {
      calendar.granted = false;
      await state();
      expect(await vm().setAutoSync(true), CalendarEnableResult.enabled);
      expect(prefs.auto, isTrue);
      final s = await state();
      expect(s.autoSync, isTrue);
      expect(s.hasPermission, isTrue);
    });

    test('turning on with permission denied stays off', () async {
      calendar
        ..granted = false
        ..grantOnRequest = false;
      await state();
      expect(
        await vm().setAutoSync(true),
        CalendarEnableResult.permissionDenied,
      );
      expect((await state()).autoSync, isFalse);
    });

    test('turning off stores false', () async {
      prefs.auto = true;
      await state();
      await vm().setAutoSync(false);
      expect(prefs.auto, isFalse);
    });

    test('selecting a calendar stores it', () async {
      await state();
      await vm().selectCalendar('c2');
      expect(prefs.calendar, 'c2');
      expect((await state()).calendarId, 'c2');
      await vm().selectCalendar(null);
      expect(prefs.calendar, isNull);
    });
  });

  group('S08 view', () {
    Future<void> pump(WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: overrides(),
          child: const MaterialApp(
            locale: appLocale,
            supportedLocales: [appLocale],
            localizationsDelegates: [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: CalendarSettingsView(),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('picks a calendar', (tester) async {
      await pump(tester);
      expect(find.text('裝置預設行事曆\n只影響之後新增的事件'), findsOneWidget);
      await tester.tap(find.byKey(const Key('calendar.target')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('calendar.c2')));
      await tester.pumpAndSettle();
      expect(prefs.calendar, 'c2');
      expect(find.text('工作\n只影響之後新增的事件'), findsOneWidget);
    });

    testWidgets('denied permission shows the settings hint', (tester) async {
      calendar
        ..granted = false
        ..grantOnRequest = false;
      await pump(tester);
      expect(find.byKey(const Key('calendar.noPermission')), findsOneWidget);
      expect(find.byKey(const Key('calendar.target')), findsNothing);

      await tester.tap(find.byKey(const Key('calendar.autoSync')));
      await tester.pumpAndSettle();
      expect(find.text('需要行事曆權限才能自動加入，可以到系統設定開啟'), findsOneWidget);
      await tester.tap(find.text('前往設定').first);
      await tester.pumpAndSettle();
      expect(calendar.calls, contains('openSettings'));
    });
  });
}
