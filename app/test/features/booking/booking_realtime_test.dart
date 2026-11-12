import 'package:anybooking/core/time/clock.dart';
import 'package:anybooking/features/auth/data/auth_repository.dart';
import 'package:anybooking/features/auth/domain/auth_user.dart';
import 'package:anybooking/features/booking/data/booking_realtime.dart';
import 'package:anybooking/features/booking/data/booking_repository.dart';
import 'package:anybooking/features/booking/domain/booking.dart';
import 'package:anybooking/features/booking/ui/merchant/today/today_view_model.dart';
import 'package:anybooking/features/booking/ui/my_bookings/my_bookings_view_model.dart';
import 'package:anybooking/features/shop/data/business_hours_repository.dart';
import 'package:anybooking/features/shop/data/shop_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_auth_repository.dart';
import '../../helpers/fake_booking_realtime.dart';
import '../../helpers/fake_booking_repository.dart';
import '../../helpers/fake_business_hours_repository.dart';
import '../../helpers/fake_shop_repository.dart';

/// 等事件經過 stream 與 provider 傳遞、重新查詢完成
Future<void> settle() => Future<void>.delayed(Duration.zero);

void main() {
  late FakeBookingRepository bookings;
  late FakeBookingRealtime realtime;
  late ProviderContainer container;

  setUp(() {
    bookings = FakeBookingRepository([testBooking('b')]);
    realtime = FakeBookingRealtime();
    container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(
          FakeAuthRepository(signedInAs: const AuthUser(id: 'u1')),
        ),
        shopRepositoryProvider.overrideWithValue(
          FakeShopRepository(shop: testShop(published: true)),
        ),
        businessHoursRepositoryProvider.overrideWithValue(
          FakeBusinessHoursRepository(),
        ),
        bookingRepositoryProvider.overrideWithValue(bookings),
        bookingRealtimeProvider.overrideWithValue(realtime),
        clockProvider.overrideWithValue(() => DateTime.utc(2026, 11, 12, 1)),
      ],
      retry: (_, _) => null,
    );
  });
  tearDown(() => container.dispose());

  test('customer: the shop confirming updates my bookings (4.11)', () async {
    container.listen(myBookingsProvider, (_, _) {});
    final before = await container.read(myBookingsProvider.future);
    expect(before.upcoming.single.status, BookingStatus.pending);

    // 店家在另一支手機確認
    bookings.bookings[0] = bookings.bookings[0].copyWith(
      status: BookingStatus.confirmed,
    );
    realtime.emitCustomer('u1');
    await settle();

    final after = await container.read(myBookingsProvider.future);
    expect(after.upcoming.single.status, BookingStatus.confirmed);
  });

  test('customer: events for someone else are ignored', () async {
    container.listen(myBookingsProvider, (_, _) {});
    await container.read(myBookingsProvider.future);
    final calls = bookings.calls.length;
    realtime.emitCustomer('someone-else');
    await settle();
    expect(bookings.calls.length, calls);
  });

  test('merchant: a new booking appears on today without reloading', () async {
    container.listen(todayViewModelProvider, (_, _) {});
    final before = await container.read(todayViewModelProvider.future);
    expect(before.pending.map((b) => b.id), ['b']);

    bookings.bookings.add(
      testBooking('new', startsAt: DateTime.utc(2026, 11, 14, 2)),
    );
    realtime.emitShop('shop-1');
    await settle();
    await settle();

    final after = container.read(todayViewModelProvider).requireValue;
    expect(after.pending.map((b) => b.id), ['b', 'new']);
  });
}
