import 'package:anybooking/app/app.dart';
import 'package:anybooking/core/time/clock.dart';
import 'package:anybooking/features/booking/data/booking_repository.dart';
import 'package:anybooking/features/booking/domain/booking.dart';
import 'package:anybooking/features/booking/ui/merchant/detail/merchant_booking_detail_view.dart';
import 'package:anybooking/features/calendar_sync/data/calendar_sync_controller.dart';
import 'package:anybooking/features/chat/data/chat_repository.dart';
import 'package:anybooking/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_booking_repository.dart';
import '../../helpers/fake_calendar_gateway.dart';
import '../../helpers/fake_calendar_preferences.dart';
import '../../helpers/fake_chat_repository.dart';

void main() {
  Future<FakeBookingRepository> pump(
    WidgetTester tester,
    Booking booking, {
    required DateTime now,
    FakeCalendarPreferences? calendarPrefs,
    FakeChatRepository? chats,
  }) async {
    final repository = FakeBookingRepository([booking])
      ..names = {'u1': '王小明'}
      ..cancelActor = BookingActor.merchant;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          bookingRepositoryProvider.overrideWithValue(repository),
          clockProvider.overrideWithValue(() => now),
          calendarGatewayProvider.overrideWithValue(FakeCalendarGateway()),
          chatRepositoryProvider.overrideWithValue(
            chats ?? FakeChatRepository(),
          ),
          calendarPreferencesProvider.overrideWithValue(
            calendarPrefs ?? FakeCalendarPreferences(auto: false),
          ),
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
          home: MerchantBookingDetailView(bookingId: booking.id),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return repository;
  }

  // 預約：台北 11/13 10:00–10:30，期限 11/12 21:00
  final beforeExpiry = DateTime.utc(2026, 11, 12, 1);
  final afterStart = DateTime.utc(2026, 11, 13, 2, 15);

  testWidgets('pending: confirm and reject', (tester) async {
    await pump(tester, testBooking('b'), now: beforeExpiry);
    expect(find.text('王小明'), findsOneWidget);
    expect(find.byKey(const Key('merchantDetail.confirm')), findsOneWidget);
    expect(find.byKey(const Key('merchantDetail.reject')), findsOneWidget);
    expect(find.byKey(const Key('merchantDetail.cancel')), findsNothing);

    await tester.tap(find.byKey(const Key('merchantDetail.confirm')));
    await tester.pumpAndSettle();
    expect(find.text('已確認'), findsOneWidget);
    expect(find.byKey(const Key('merchantDetail.cancel')), findsOneWidget);
  });

  testWidgets('first confirm asks about calendar sync once (docs/07 §3.1)', (
    tester,
  ) async {
    final prefs = FakeCalendarPreferences();
    await pump(
      tester,
      testBooking('b'),
      now: beforeExpiry,
      calendarPrefs: prefs,
    );
    await tester.tap(find.byKey(const Key('merchantDetail.confirm')));
    await tester.pumpAndSettle();
    expect(find.text('預約確認後，要自動加入手機行事曆嗎？'), findsOneWidget);

    await tester.tap(find.byKey(const Key('calendarAsk.no')));
    await tester.pumpAndSettle();
    expect(prefs.auto, isFalse);
    expect(find.text('預約確認後，要自動加入手機行事曆嗎？'), findsNothing);
  });

  testWidgets('「傳訊息」 looks up the conversation with this customer', (
    tester,
  ) async {
    final chats = FakeChatRepository(
      conversations: [testConversation('c1', customerId: 'u1')],
    );
    await pump(tester, testBooking('b'), now: beforeExpiry, chats: chats);
    await tester.scrollUntilVisible(
      find.byKey(const Key('merchantDetail.message')),
      100,
    );
    expect(find.byKey(const Key('merchantDetail.message')), findsOneWidget);
    chats.conversations = [];
    await tester.tap(find.byKey(const Key('merchantDetail.message')));
    await tester.pumpAndSettle();
    expect(find.text('找不到資料'), findsOneWidget);
  });

  testWidgets('cancelling a confirmed booking requires a reason', (
    tester,
  ) async {
    final repository = await pump(
      tester,
      testBooking('b', status: BookingStatus.confirmed),
      now: beforeExpiry,
    );
    await tester.tap(find.byKey(const Key('merchantDetail.cancel')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('reason.confirm')));
    await tester.pump();
    expect(find.text('請填寫原因'), findsOneWidget);
    expect(repository.calls, isEmpty);

    await tester.enterText(find.byKey(const Key('reason.field')), '設備故障');
    await tester.tap(find.byKey(const Key('reason.confirm')));
    await tester.pumpAndSettle();
    expect(repository.calls, ['cancel:b:設備故障']);
    expect(find.text('原因：設備故障'), findsOneWidget);
  });

  testWidgets('after it starts: only no-show', (tester) async {
    await pump(
      tester,
      testBooking('b', status: BookingStatus.confirmed),
      now: afterStart,
    );
    expect(find.byKey(const Key('merchantDetail.cancel')), findsNothing);
    await tester.tap(find.byKey(const Key('merchantDetail.noShow')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('noShow.confirm')));
    await tester.pumpAndSettle();
    expect(find.text('未到場'), findsOneWidget);
    expect(find.byKey(const Key('merchantDetail.noShow')), findsNothing);
  });
}
