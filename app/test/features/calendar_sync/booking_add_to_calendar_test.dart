import 'package:anybooking/app/app.dart';
import 'package:anybooking/core/time/clock.dart';
import 'package:anybooking/features/auth/data/auth_repository.dart';
import 'package:anybooking/features/auth/domain/auth_user.dart';
import 'package:anybooking/features/booking/data/booking_realtime.dart';
import 'package:anybooking/features/booking/data/booking_repository.dart';
import 'package:anybooking/features/booking/domain/booking.dart';
import 'package:anybooking/features/booking/ui/detail/booking_detail_view.dart';
import 'package:anybooking/features/calendar_sync/data/calendar_sync_controller.dart';
import 'package:anybooking/features/calendar_sync/domain/calendar_rules.dart';
import 'package:anybooking/features/calendar_sync/domain/calendar_sync_entry.dart';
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

/// 預約：台北 11/13 10:00–10:30（UTC 02:00–02:30）
final before = DateTime.utc(2026, 11, 12, 1);

CalendarSyncEntry entry({bool userRemoved = false}) => CalendarSyncEntry(
  eventId: 'e1',
  startsAt: DateTime.utc(2026, 11, 13, 2),
  endsAt: DateTime.utc(2026, 11, 13, 2, 30),
  syncedAt: before,
  userRemoved: userRemoved,
);

void main() {
  group('canAddToCalendar (docs/07 §3.6)', () {
    final confirmed = testBooking('b', status: BookingStatus.confirmed);

    test('confirmed and not yet ended, not in the map', () {
      expect(canAddToCalendar(confirmed, null, before), isTrue);
    });

    test('hidden once it is in the calendar', () {
      expect(canAddToCalendar(confirmed, entry(), before), isFalse);
    });

    test('shown again after the user deleted the event', () {
      expect(
        canAddToCalendar(confirmed, entry(userRemoved: true), before),
        isTrue,
      );
    });

    test('hidden for other statuses and after it ends', () {
      expect(canAddToCalendar(testBooking('b'), null, before), isFalse);
      expect(
        canAddToCalendar(confirmed, null, DateTime.utc(2026, 11, 13, 2, 30)),
        isFalse,
      );
    });
  });

  group('C08 加入行事曆', () {
    late FakeCalendarGateway calendar;
    late FakeCalendarPreferences prefs;

    setUp(() {
      calendar = FakeCalendarGateway();
      prefs = FakeCalendarPreferences(auto: false);
    });

    Future<void> pump(WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(
              FakeAuthRepository(signedInAs: const AuthUser(id: 'u1')),
            ),
            bookingRepositoryProvider.overrideWithValue(
              FakeBookingRepository([
                testBooking('b', status: BookingStatus.confirmed),
              ]),
            ),
            shopRepositoryProvider.overrideWithValue(FakeShopRepository()),
            bookingRealtimeProvider.overrideWithValue(FakeBookingRealtime()),
            calendarGatewayProvider.overrideWithValue(calendar),
            calendarPreferencesProvider.overrideWithValue(prefs),
            clockProvider.overrideWithValue(() => before),
          ],
          child: const MaterialApp(
            locale: appLocale,
            supportedLocales: [appLocale],
            localizationsDelegates: [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: BookingDetailView(bookingId: 'b'),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    final button = find.byKey(const Key('detail.addToCalendar'));

    testWidgets('adds the booking and hides the button', (tester) async {
      await pump(tester);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(calendar.events, hasLength(1));
      expect(prefs.map['b']?.manual, isTrue);
      expect(find.text('已加入行事曆'), findsOneWidget);
      expect(button, findsNothing);
    });

    testWidgets('hidden when already synced', (tester) async {
      prefs.map = {'b': entry()};
      await pump(tester);
      expect(button, findsNothing);
    });

    testWidgets('without permission shows the settings hint', (tester) async {
      calendar
        ..granted = false
        ..grantOnRequest = false;
      await pump(tester);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(calendar.events, isEmpty);
      expect(find.text('需要行事曆權限才能自動加入，可以到系統設定開啟'), findsOneWidget);
      expect(button, findsOneWidget);
    });
  });
}
