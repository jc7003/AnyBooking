import 'package:anybooking/app/app.dart';
import 'package:anybooking/core/launch/external_links.dart';
import 'package:anybooking/core/time/clock.dart';
import 'package:anybooking/features/booking/data/booking_repository.dart';
import 'package:anybooking/features/booking/domain/booking.dart';
import 'package:anybooking/features/booking/ui/detail/booking_detail_view.dart';
import 'package:anybooking/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_booking_repository.dart';
import '../../helpers/fake_external_links.dart';

void main() {
  Future<void> pump(WidgetTester tester, Booking booking) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          bookingRepositoryProvider.overrideWithValue(
            FakeBookingRepository([booking]),
          ),
          externalLinksProvider.overrideWithValue(FakeExternalLinks()),
          // 台北 11/12 22:45；預約 11/13 10:00，期限 11/13 01:00
          clockProvider.overrideWithValue(
            () => DateTime.utc(2026, 11, 12, 14, 45),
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
          home: BookingDetailView(bookingId: booking.id),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  const withAddress = BookingShop(
    id: 'shop-1',
    name: '小明理髮',
    timezone: 'Asia/Taipei',
    address: '台北市信義路 1 號',
  );

  testWidgets('pending: countdown and cancel', (tester) async {
    await pump(
      tester,
      testBooking('b', expiresAt: DateTime.utc(2026, 11, 12, 17)),
    );
    expect(find.text('等待店家確認，剩 2 小時 15 分（期限 11/13（五）01:00）'), findsOneWidget);
    expect(find.text('11/13（五）10:00'), findsOneWidget);
    expect(find.byKey(const Key('detail.cancel')), findsOneWidget);
    expect(find.byKey(const Key('detail.map')), findsNothing);
    expect(find.byKey(const Key('detail.bookAgain')), findsNothing);
  });

  testWidgets('confirmed: map navigation and cancel', (tester) async {
    await pump(
      tester,
      testBooking(
        'b',
        status: BookingStatus.confirmed,
      ).copyWith(shop: withAddress),
    );
    expect(find.byKey(const Key('detail.map')), findsOneWidget);
    expect(find.byKey(const Key('detail.cancel')), findsOneWidget);
  });

  testWidgets('cancelled by shop: reason and rebook', (tester) async {
    await pump(
      tester,
      testBooking(
        'b',
        status: BookingStatus.cancelled,
      ).copyWith(cancelledBy: BookingActor.merchant, cancelReason: '設備故障'),
    );
    expect(find.text('店家已取消預約：設備故障'), findsOneWidget);
    expect(find.text('重新預約'), findsOneWidget);
    expect(find.byKey(const Key('detail.cancel')), findsNothing);
  });

  testWidgets('no-show: no actions', (tester) async {
    await pump(tester, testBooking('b', status: BookingStatus.noShow));
    expect(find.byKey(const Key('detail.cancel')), findsNothing);
    expect(find.byKey(const Key('detail.bookAgain')), findsNothing);
    expect(find.byKey(const Key('detail.map')), findsNothing);
  });

  testWidgets('cancelling asks for an optional reason', (tester) async {
    await pump(tester, testBooking('b'));
    await tester.tap(find.byKey(const Key('detail.cancel')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('cancel.reason')), '臨時有事');
    await tester.tap(find.byKey(const Key('cancel.confirm')));
    await tester.pumpAndSettle();
    expect(find.text('你已取消此預約'), findsOneWidget);
    expect(find.text('重新預約'), findsOneWidget);
  });
}
