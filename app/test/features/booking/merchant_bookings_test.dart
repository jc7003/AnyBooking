import 'package:anybooking/core/telemetry/telemetry.dart';
import 'package:anybooking/core/error/app_error_code.dart';
import 'package:anybooking/core/error/app_exception.dart';
import 'package:anybooking/core/time/clock.dart';
import 'package:anybooking/core/time/shop_time.dart';
import 'package:anybooking/features/auth/data/auth_repository.dart';
import 'package:anybooking/features/auth/domain/auth_user.dart';
import 'package:anybooking/features/booking/data/booking_repository.dart';
import 'package:anybooking/features/booking/domain/booking.dart';
import 'package:anybooking/features/booking/domain/booking_rules.dart';
import 'package:anybooking/features/booking/domain/day_timeline.dart';
import 'package:anybooking/features/booking/ui/merchant/detail/merchant_booking_detail_view_model.dart';
import 'package:anybooking/features/booking/ui/merchant/list/merchant_bookings_view_model.dart';
import 'package:anybooking/features/booking/ui/merchant/today/today_view_model.dart';
import 'package:anybooking/features/shop/data/business_hours_repository.dart';
import 'package:anybooking/features/shop/data/shop_repository.dart';
import 'package:anybooking/features/shop/domain/business_hours.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_telemetry.dart';
import '../../helpers/fake_auth_repository.dart';
import '../../helpers/fake_booking_repository.dart';
import '../../helpers/fake_business_hours_repository.dart';
import '../../helpers/fake_shop_repository.dart';

/// 台北時間
DateTime tpe(int day, int hour, [int minute = 0]) =>
    DateTime.utc(2026, 11, day, hour - 8, minute);

void main() {
  late FakeTelemetry telemetry;
  group('merchant rules (docs/04 §2 T2/T3/T7/T9)', () {
    final b = testBooking('b', startsAt: tpe(13, 10), expiresAt: tpe(12, 21));

    test('respond to pending only before it expires', () {
      expect(canMerchantRespond(b, tpe(12, 20, 59)), isTrue);
      expect(canMerchantRespond(b, tpe(12, 21)), isFalse);
      expect(
        canMerchantRespond(
          b.copyWith(status: BookingStatus.confirmed),
          tpe(12, 9),
        ),
        isFalse,
      );
    });

    test('cancel confirmed only before it starts', () {
      final confirmed = b.copyWith(status: BookingStatus.confirmed);
      expect(canMerchantCancel(confirmed, tpe(13, 9, 59)), isTrue);
      expect(canMerchantCancel(confirmed, tpe(13, 10)), isFalse);
      expect(canMerchantCancel(b, tpe(12, 9)), isFalse);
    });

    test('no-show from start until end + 48h', () {
      final confirmed = b.copyWith(status: BookingStatus.confirmed);
      expect(canMarkNoShow(confirmed, tpe(13, 9, 59)), isFalse);
      expect(canMarkNoShow(confirmed, tpe(13, 10)), isTrue);
      final completed = b.copyWith(status: BookingStatus.completed);
      expect(canMarkNoShow(completed, tpe(15, 10, 29)), isTrue);
      expect(canMarkNoShow(completed, tpe(15, 10, 30)), isFalse);
      expect(canMarkNoShow(b, tpe(13, 10)), isFalse);
    });

    test('split into pending / upcoming / past', () {
      final now = tpe(12, 12);
      final pendingLate = testBooking('p2', expiresAt: tpe(13, 1));
      final pendingSoon = testBooking('p1', expiresAt: tpe(12, 15));
      final pendingExpired = testBooking('p0', expiresAt: tpe(12, 11));
      final confirmed = testBooking('c', status: BookingStatus.confirmed);
      final done = testBooking(
        'd',
        status: BookingStatus.completed,
        startsAt: tpe(11, 10),
      );
      final split = splitForMerchant([
        pendingLate,
        confirmed,
        pendingExpired,
        done,
        pendingSoon,
      ], now);
      expect(split.pending.map((x) => x.id), ['p1', 'p2']);
      expect(split.upcoming.map((x) => x.id), ['c']);
      // 逾時但系統尚未標記的待確認，也歸到「過去」
      expect(split.past.map((x) => x.id), ['p0', 'd']);
    });

    test('shopDayStart is midnight in the shop timezone', () {
      expect(
        shopDayStart(DateTime(2026, 11, 13), 'Asia/Taipei'),
        DateTime.utc(2026, 11, 12, 16),
      );
    });
  });

  group('M02 timeline', () {
    DateTime toTaipei(DateTime t) => inShopTime(t, 'Asia/Taipei');

    test('bookings and breaks between business hours, in time order', () {
      final items = buildDayTimeline(
        bookings: [
          testBooking(
            'late',
            status: BookingStatus.confirmed,
            startsAt: tpe(13, 14),
          ),
          testBooking(
            'early',
            status: BookingStatus.completed,
            startsAt: tpe(13, 10),
          ),
          testBooking(
            'gone',
            status: BookingStatus.cancelled,
            startsAt: tpe(13, 11),
          ),
        ],
        hours: [
          HourRange.parse('13:00', '19:00'),
          HourRange.parse('10:00', '12:00'),
        ],
        toShopTime: toTaipei,
      );
      expect(items.map((i) => i.startMinute), [600, 720, 840]);
      expect((items[0] as TimelineBooking).booking.id, 'early');
      expect(
        items[1],
        isA<TimelineBreak>().having((b) => b.endMinute, 'end', 780),
      );
      expect((items[2] as TimelineBooking).booking.id, 'late');
    });
  });

  group('M02 / M03 / M04 view models', () {
    late FakeBookingRepository bookings;
    late ProviderContainer container;
    final now = tpe(13, 9);

    setUp(() {
      bookings =
          FakeBookingRepository([
              testBooking(
                'pending',
                startsAt: tpe(14, 10),
                expiresAt: tpe(13, 21),
                customerId: 'c1',
              ),
              testBooking(
                'today',
                status: BookingStatus.confirmed,
                startsAt: tpe(13, 10),
                customerId: 'c2',
              ),
              testBooking(
                'tomorrow',
                status: BookingStatus.confirmed,
                startsAt: tpe(14, 13),
                customerId: 'c2',
              ),
            ])
            ..names = {'c1': '王小明', 'c2': '林小姐'}
            ..cancelActor = BookingActor.merchant;
      telemetry = FakeTelemetry();
      container = ProviderContainer(
        overrides: [
          telemetryProvider.overrideWithValue(telemetry),
          authRepositoryProvider.overrideWithValue(
            FakeAuthRepository(signedInAs: const AuthUser(id: 'u1')),
          ),
          shopRepositoryProvider.overrideWithValue(
            FakeShopRepository(shop: testShop(published: true)),
          ),
          businessHoursRepositoryProvider.overrideWithValue(
            FakeBusinessHoursRepository(
              const WeekHours().withDay(5, [
                HourRange.parse('10:00', '12:00'),
                HourRange.parse('13:00', '19:00'),
              ]),
            ),
          ),
          bookingRepositoryProvider.overrideWithValue(bookings),
          clockProvider.overrideWithValue(() => now),
        ],
        retry: (_, _) => null,
      );
      container.listen(todayViewModelProvider, (_, _) {});
      container.listen(merchantBookingsViewModelProvider, (_, _) {});
    });
    tearDown(() => container.dispose());

    test(
      'today: pending of any day, schedule of today with breaks and names',
      () async {
        final s = await container.read(todayViewModelProvider.future);
        expect(s.today, DateTime(2026, 11, 13));
        expect(s.pending.map((b) => b.id), ['pending']);
        expect(
          s.timeline.map(
            (i) => switch (i) {
              TimelineBooking(:final booking) => booking.id,
              TimelineBreak() => 'break',
            },
          ),
          ['today', 'break'],
        );
        expect(s.customerNames['c1'], '王小明');
      },
    );

    test('confirming from today reloads both today and the list', () async {
      await container.read(todayViewModelProvider.future);
      final list = await container.read(
        merchantBookingsViewModelProvider.future,
      );
      expect(list.pending.map((b) => b.id), ['pending']);

      final ok = await container
          .read(todayViewModelProvider.notifier)
          .confirm('pending');
      expect(ok, isTrue);
      final today = container.read(todayViewModelProvider).requireValue;
      expect(today.pending, isEmpty);
      expect(today.busyIds, isEmpty);

      final reloaded = await container.read(
        merchantBookingsViewModelProvider.future,
      );
      expect(reloaded.pending, isEmpty);
      expect(reloaded.upcoming.map((b) => b.id), [
        'today',
        'pending',
        'tomorrow',
      ]);
    });

    test('INVALID_STATE on confirm keeps the error after reloading', () async {
      await container.read(todayViewModelProvider.future);
      bookings.nextError = const AppException(AppErrorCode.invalidState);
      final ok = await container
          .read(todayViewModelProvider.notifier)
          .confirm('pending');
      expect(ok, isFalse);
      expect(
        container.read(todayViewModelProvider).requireValue.error,
        AppErrorCode.invalidState,
      );
    });

    test('rejecting sends an optional reason', () async {
      await container.read(todayViewModelProvider.future);
      await container
          .read(todayViewModelProvider.notifier)
          .reject('pending', '  ');
      expect(bookings.calls, contains('reject:pending:-'));
    });

    test('the list can be filtered to one day', () async {
      await container.read(merchantBookingsViewModelProvider.future);
      await container
          .read(merchantBookingsViewModelProvider.notifier)
          .setDate(DateTime(2026, 11, 14));
      final s = container.read(merchantBookingsViewModelProvider).requireValue;
      expect(s.date, DateTime(2026, 11, 14));
      expect(s.pending.map((b) => b.id), ['pending']);
      expect(s.upcoming.map((b) => b.id), ['tomorrow']);

      await container
          .read(merchantBookingsViewModelProvider.notifier)
          .setDate(null);
      expect(
        container.read(merchantBookingsViewModelProvider).requireValue.upcoming,
        hasLength(2),
      );
    });

    group('M04 detail', () {
      final provider = merchantBookingDetailViewModelProvider('tomorrow');
      setUp(() => container.listen(provider, (_, _) {}));

      MerchantBookingDetailState state() =>
          container.read(provider).requireValue;

      test('loads the booking with the customer name', () async {
        final s = await container.read(provider.future);
        expect(s.customerName, '林小姐');
      });

      test('cancel requires a reason before calling the server', () async {
        await container.read(provider.future);
        expect(await container.read(provider.notifier).cancel('  '), isFalse);
        expect(state().error, AppErrorCode.reasonRequired);
        expect(bookings.calls.where((c) => c.startsWith('cancel')), isEmpty);
        expect(telemetry.events, isEmpty);
      });

      test('cancel with a reason reloads the booking', () async {
        await container.read(provider.future);
        expect(
          await container.read(provider.notifier).cancel(' 設備故障 '),
          isTrue,
        );
        expect(bookings.calls.last, 'cancel:tomorrow:設備故障');
        expect(state().booking.status, BookingStatus.cancelled);
        expect(state().booking.cancelledBy, BookingActor.merchant);
        expect(state().isBusy, isFalse);
        expect(telemetry.events, ['booking_cancelled{by: merchant}']);
      });

      test('confirming a pending booking logs the event', () async {
        final pending = merchantBookingDetailViewModelProvider('pending');
        container.listen(pending, (_, _) {});
        await container.read(pending.future);
        expect(await container.read(pending.notifier).confirm(), isTrue);
        expect(telemetry.events, ['booking_confirmed']);
      });

      test('mark no-show', () async {
        await container.read(provider.future);
        await container.read(provider.notifier).markNoShow();
        expect(state().booking.status, BookingStatus.noShow);
      });
    });
  });
}
