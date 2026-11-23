import 'package:anybooking/core/telemetry/telemetry.dart';
import 'package:anybooking/core/error/app_error_code.dart';
import 'package:anybooking/core/error/app_exception.dart';
import 'package:anybooking/core/time/clock.dart';
import 'package:anybooking/features/booking/data/booking_repository.dart';
import 'package:anybooking/features/booking/domain/booking.dart';
import 'package:anybooking/features/booking/domain/booking_draft.dart';
import 'package:anybooking/features/booking/ui/confirm/confirm_booking_view_model.dart';
import 'package:anybooking/features/shop/data/shop_settings_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_telemetry.dart';
import '../../helpers/fake_booking_repository.dart';
import '../../helpers/fake_service_repository.dart';
import '../../helpers/fake_shop_repository.dart';
import '../../helpers/fake_shop_settings_repository.dart';
import '../../helpers/fake_slot_repository.dart';

void main() {
  late FakeTelemetry telemetry;
  group('Booking json', () {
    test('parses snake_case columns, no_show and the embedded shop', () {
      final b = Booking.fromJson({
        'id': 'b1',
        'shop_id': 's1',
        'customer_id': 'u1',
        'service_id': null,
        'service_name': '剪髮',
        'duration_minutes': 30,
        'price': null,
        'starts_at': '2026-11-13T02:00:00+00:00',
        'ends_at': '2026-11-13T02:30:00+00:00',
        'status': 'no_show',
        'expires_at': null,
        'customer_note': null,
        'cancelled_by': 'merchant',
        'cancel_reason': '設備故障',
        'confirmed_at': null,
        'closed_at': null,
        'created_at': '2026-11-12T01:00:00+00:00',
        'shops': {'id': 's1', 'name': '小明理髮', 'timezone': 'Asia/Tokyo'},
      });
      expect(b.status, BookingStatus.noShow);
      expect(b.cancelledBy, BookingActor.merchant);
      expect(b.startsAt, DateTime.utc(2026, 11, 13, 2));
      expect(b.timezone, 'Asia/Tokyo');
    });

    test('rpc rows without a shop fall back to the default timezone', () {
      expect(testBooking('b').copyWith(shop: null).timezone, 'Asia/Taipei');
    });
  });

  group('C05 confirm booking', () {
    late FakeBookingRepository bookings;
    late ProviderContainer container;
    // 台北 11/12 09:00 下單
    final now = DateTime.utc(2026, 11, 12, 1);

    BookingDraft draftAt(DateTime start) => BookingDraft(
      shop: testShop(published: true),
      service: testService('a'),
      slot: taipeiSlot(start, start.hour, start.minute),
    );

    setUp(() {
      bookings = FakeBookingRepository();
      telemetry = FakeTelemetry();
      container = ProviderContainer(
        overrides: [
          telemetryProvider.overrideWithValue(telemetry),
          bookingRepositoryProvider.overrideWithValue(bookings),
          shopSettingsRepositoryProvider.overrideWithValue(
            FakeShopSettingsRepository(),
          ),
          clockProvider.overrideWithValue(() => now),
        ],
        retry: (_, _) => null,
      );
    });
    tearDown(() => container.dispose());

    Future<ConfirmBookingState> load(BookingDraft draft) {
      final provider = confirmBookingViewModelProvider(draft);
      container.listen(provider, (_, _) {});
      return container.read(provider.future);
    }

    test('deadline is now + confirm timeout when the slot is later', () async {
      final s = await load(draftAt(DateTime(2026, 11, 14, 10)));
      expect(s.confirmDeadline, now.add(const Duration(hours: 12)));
    });

    test('deadline is the start time when the slot is sooner', () async {
      final draft = draftAt(DateTime(2026, 11, 12, 13));
      final s = await load(draft);
      expect(s.confirmDeadline, draft.slot.startsAt);
    });

    test('submit sends the slot and a trimmed note', () async {
      final draft = draftAt(DateTime(2026, 11, 14, 10));
      await load(draft);
      final notifier = container.read(
        confirmBookingViewModelProvider(draft).notifier,
      );
      final booking = await notifier.submit('  第一次來  ');
      expect(booking?.startsAt, draft.slot.startsAt);
      expect(bookings.calls, ['create:第一次來']);
      expect(telemetry.events, ['booking_created']);

      await notifier.submit('   ');
      expect(bookings.calls.last, 'create:-');
    });

    test('failure keeps the screen and exposes the error', () async {
      final draft = draftAt(DateTime(2026, 11, 14, 10));
      await load(draft);
      bookings.nextError = const AppException(AppErrorCode.slotUnavailable);
      final provider = confirmBookingViewModelProvider(draft);
      final booking = await container.read(provider.notifier).submit('');
      expect(booking, isNull);
      final s = container.read(provider).requireValue;
      expect(s.error, AppErrorCode.slotUnavailable);
      expect(s.isSubmitting, isFalse);
      expect(telemetry.events, isEmpty);
    });

    test('slot errors return to the slot picker, network errors do not', () {
      for (final code in [
        AppErrorCode.slotUnavailable,
        AppErrorCode.cutoffPassed,
        AppErrorCode.dailyLimitReached,
        AppErrorCode.invalidSlot,
        AppErrorCode.outOfWindow,
        AppErrorCode.serviceNotAvailable,
        AppErrorCode.blocked,
      ]) {
        expect(returnsToSlotPicker(code), isTrue, reason: code.name);
      }
      expect(returnsToSlotPicker(AppErrorCode.network), isFalse);
      expect(returnsToSlotPicker(AppErrorCode.invalidInput), isFalse);
    });
  });
}
