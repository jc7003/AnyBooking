import 'package:anybooking/core/telemetry/telemetry.dart';
import 'package:anybooking/core/error/app_error_code.dart';
import 'package:anybooking/core/error/app_exception.dart';
import 'package:anybooking/core/launch/external_links.dart';
import 'package:anybooking/core/time/clock.dart';
import 'package:anybooking/features/auth/data/auth_repository.dart';
import 'package:anybooking/features/auth/domain/auth_user.dart';
import 'package:anybooking/features/booking/data/booking_repository.dart';
import 'package:anybooking/features/booking/domain/booking.dart';
import 'package:anybooking/features/booking/domain/booking_rules.dart';
import 'package:anybooking/features/booking/ui/booking_text.dart';
import 'package:anybooking/features/booking/ui/detail/booking_detail_view_model.dart';
import 'package:anybooking/features/booking/ui/my_bookings/my_bookings_view_model.dart';
import 'package:anybooking/features/chat/data/chat_repository.dart';
import 'package:anybooking/l10n/app_localizations_zh.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_telemetry.dart';
import '../../helpers/fake_auth_repository.dart';
import '../../helpers/fake_booking_repository.dart';
import '../../helpers/fake_chat_repository.dart';
import '../../helpers/fake_external_links.dart';

/// 台北 11/13 10:00 開始的預約之前一小時
final now = DateTime.utc(2026, 11, 13, 1);

void main() {
  late FakeTelemetry telemetry;
  group('booking rules (docs/04 §2, docs/09 §2.3)', () {
    test('customer can cancel active bookings before they start', () {
      final b = testBooking('b');
      expect(canCustomerCancel(b, now), isTrue);
      expect(
        canCustomerCancel(b.copyWith(status: BookingStatus.confirmed), now),
        isTrue,
      );
      expect(canCustomerCancel(b, b.startsAt), isFalse);
      expect(
        canCustomerCancel(b.copyWith(status: BookingStatus.cancelled), now),
        isFalse,
      );
    });

    test('closed bookings can be booked again while the service exists', () {
      final b = testBooking('b');
      for (final s in [
        BookingStatus.rejected,
        BookingStatus.expired,
        BookingStatus.cancelled,
        BookingStatus.completed,
      ]) {
        expect(canBookAgain(b.copyWith(status: s)), isTrue, reason: s.name);
      }
      expect(canBookAgain(b), isFalse);
      expect(canBookAgain(b.copyWith(status: BookingStatus.noShow)), isFalse);
      expect(
        canBookAgain(
          b.copyWith(status: BookingStatus.cancelled, serviceId: null),
        ),
        isFalse,
      );
    });

    test(
      'upcoming = active and not ended (soonest first), past = the rest',
      () {
        final later = testBooking(
          'later',
          startsAt: DateTime.utc(2026, 11, 20, 2),
        );
        final soon = testBooking('soon', status: BookingStatus.confirmed);
        final ended = testBooking(
          'ended',
          status: BookingStatus.confirmed,
          startsAt: DateTime.utc(2026, 11, 12, 2),
        );
        final cancelled = testBooking(
          'cancelled',
          status: BookingStatus.cancelled,
        );
        final all = [later, ended, cancelled, soon];
        expect(upcomingBookings(all, now).map((b) => b.id), ['soon', 'later']);
        expect(pastBookings(all, now).map((b) => b.id), ['cancelled', 'ended']);
      },
    );

    test('remaining time text', () {
      final l10n = AppLocalizationsZh();
      expect(remainingText(const Duration(seconds: 30), l10n), '不到 1 分鐘');
      expect(remainingText(const Duration(minutes: 15), l10n), '15 分');
      expect(
        remainingText(const Duration(hours: 2, minutes: 15), l10n),
        '2 小時 15 分',
      );
    });
  });

  group('C07 / C08', () {
    late FakeBookingRepository bookings;
    late FakeExternalLinks links;
    late FakeChatRepository chats;
    late ProviderContainer container;

    setUp(() {
      bookings = FakeBookingRepository([
        testBooking('mine').copyWith(
          shop: const BookingShop(
            id: 'shop-1',
            name: '小明理髮',
            timezone: 'Asia/Taipei',
            address: '台北市信義路 1 號',
          ),
        ),
        testBooking('other', customerId: 'u2'),
      ]);
      links = FakeExternalLinks();
      chats = FakeChatRepository()..bookedShops = {'shop-1'};
      telemetry = FakeTelemetry();
      container = ProviderContainer(
        overrides: [
          telemetryProvider.overrideWithValue(telemetry),
          authRepositoryProvider.overrideWithValue(
            FakeAuthRepository(signedInAs: const AuthUser(id: 'u1')),
          ),
          bookingRepositoryProvider.overrideWithValue(bookings),
          externalLinksProvider.overrideWithValue(links),
          chatRepositoryProvider.overrideWithValue(chats),
          clockProvider.overrideWithValue(() => now),
        ],
        retry: (_, _) => null,
      );
      container.listen(myBookingsProvider, (_, _) {});
      container.listen(bookingDetailViewModelProvider('mine'), (_, _) {});
    });
    tearDown(() => container.dispose());

    BookingDetailViewModel detail() =>
        container.read(bookingDetailViewModelProvider('mine').notifier);
    BookingDetailState detailState() =>
        container.read(bookingDetailViewModelProvider('mine')).requireValue;

    test('my bookings lists only my bookings', () async {
      final s = await container.read(myBookingsProvider.future);
      expect(s.upcoming.map((b) => b.id), ['mine']);
      expect(s.past, isEmpty);
    });

    test('an unknown booking is not found', () async {
      final provider = bookingDetailViewModelProvider('nope');
      container.listen(provider, (_, _) {});
      await expectLater(
        container.read(provider.future),
        throwsA(
          isA<AppException>().having(
            (e) => e.code,
            'code',
            AppErrorCode.notFound,
          ),
        ),
      );
    });

    test(
      'cancel updates the booking, keeps the shop and refreshes the list',
      () async {
        await container.read(bookingDetailViewModelProvider('mine').future);
        await container.read(myBookingsProvider.future);
        bookings.calls.clear();

        expect(await detail().cancel('  有事  '), isTrue);
        expect(bookings.calls, ['cancel:mine:有事']);
        expect(telemetry.events, ['booking_cancelled{by: customer}']);
        expect(detailState().booking.status, BookingStatus.cancelled);
        expect(detailState().booking.shop?.name, '小明理髮');

        final list = await container.read(myBookingsProvider.future);
        expect(list.upcoming, isEmpty);
        expect(list.past.single.status, BookingStatus.cancelled);
      },
    );

    test('a blank reason is sent as null', () async {
      await container.read(bookingDetailViewModelProvider('mine').future);
      await detail().cancel('  ');
      expect(bookings.calls.last, 'cancel:mine:-');
    });

    test('INVALID_STATE reloads the booking and shows the error', () async {
      await container.read(bookingDetailViewModelProvider('mine').future);
      // 店家剛好先拒絕了
      bookings.bookings[0] = bookings.bookings[0].copyWith(
        status: BookingStatus.rejected,
      );
      bookings.nextError = const AppException(AppErrorCode.invalidState);

      expect(await detail().cancel(''), isFalse);
      expect(detailState().error, AppErrorCode.invalidState);
      expect(telemetry.events, isEmpty);
      expect(detailState().booking.status, BookingStatus.rejected);
      expect(detailState().isBusy, isFalse);
    });

    test('「傳訊息」 opens the conversation with the shop', () async {
      await container.read(bookingDetailViewModelProvider('mine').future);
      expect(await detail().openChat(), 'conv-shop-1');
      expect(chats.calls, contains('getOrCreate:shop-1'));
    });

    test('「傳訊息」 failure shows the error', () async {
      await container.read(bookingDetailViewModelProvider('mine').future);
      chats.nextError = const AppException(AppErrorCode.notAllowed);
      expect(await detail().openChat(), isNull);
      expect(detailState().error, AppErrorCode.notAllowed);
    });

    test('map navigation opens the shop address', () async {
      await container.read(bookingDetailViewModelProvider('mine').future);
      await detail().openMap();
      expect(links.opened, ['map:台北市信義路 1 號']);
    });
  });
}
