import 'dart:async';

import 'package:anybooking/core/error/app_error_code.dart';
import 'package:anybooking/core/error/app_exception.dart';
import 'package:anybooking/core/time/clock.dart';
import 'package:anybooking/core/time/shop_time.dart';
import 'package:anybooking/features/booking/data/slot_repository.dart';
import 'package:anybooking/features/booking/domain/slots.dart';
import 'package:anybooking/features/booking/ui/slot_picker/slot_picker_view_model.dart';
import 'package:anybooking/features/explore/data/explore_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_explore_repository.dart';
import '../../helpers/fake_service_repository.dart';
import '../../helpers/fake_shop_repository.dart';
import '../../helpers/fake_slot_repository.dart';

final nov12 = DateTime(2026, 11, 12);
final nov13 = DateTime(2026, 11, 13);
final nov14 = DateTime(2026, 11, 14);

void main() {
  group('slot grouping (docs/09 §2.1)', () {
    toTaipei(DateTime t) => inShopTime(t, 'Asia/Taipei');

    test('morning < 12:00 <= afternoon < 18:00 <= evening', () {
      final slots = [
        taipeiSlot(nov13, 11, 30),
        taipeiSlot(nov13, 12),
        taipeiSlot(nov13, 17, 30),
        taipeiSlot(nov13, 18),
      ];
      final groups = groupSlots(slots, toTaipei);
      expect(groups[SlotPeriod.morning], [slots[0]]);
      expect(groups[SlotPeriod.afternoon], [slots[1], slots[2]]);
      expect(groups[SlotPeriod.evening], [slots[3]]);
    });

    test('empty periods are left out', () {
      final groups = groupSlots([taipeiSlot(nov13, 10)], toTaipei);
      expect(groups.keys, [SlotPeriod.morning]);
    });

    test('unknown day_status falls back to closed', () {
      expect(DayStatus.parse('limit_reached'), DayStatus.limitReached);
      expect(DayStatus.parse('???'), DayStatus.closed);
    });
  });

  group('C04 slot picker', () {
    late FakeSlotRepository slots;
    late FakeExploreRepository explore;
    late ProviderContainer container;
    final provider = slotPickerViewModelProvider('shop-1', 'a');

    setUp(() {
      slots = FakeSlotRepository();
      explore = FakeExploreRepository(
        shops: [testShop(published: true)],
        services: [testService('a')],
      );
      container = ProviderContainer(
        overrides: [
          slotRepositoryProvider.overrideWithValue(slots),
          exploreRepositoryProvider.overrideWithValue(explore),
          // 台北 11/12（四）23:30；裝置時區不影響「今天」
          clockProvider.overrideWithValue(
            () => DateTime.utc(2026, 11, 12, 15, 30),
          ),
        ],
        retry: (_, _) => null,
      );
      container.listen(provider, (_, _) {});
    });
    tearDown(() => container.dispose());

    SlotPickerViewModel viewModel() => container.read(provider.notifier);
    SlotPickerState state() => container.read(provider).requireValue;

    test(
      'selects the first bookable day from today and loads its slots',
      () async {
        slots.statuses[nov12] = DayStatus.cutoff;
        slots.statuses[nov13] = DayStatus.full;
        slots.statuses[nov14] = DayStatus.open;
        slots.slots[nov14] = [taipeiSlot(nov14, 10)];

        final s = await container.read(provider.future);
        expect(s.today, nov12);
        expect(s.focusedMonth, DateTime(2026, 11));
        expect(s.selectedDate, nov14);
        expect(s.daySlots?.slots, [taipeiSlot(nov14, 10)]);
        expect(s.statusOf(nov13), DayStatus.full);
      },
    );

    test('a month without bookable days selects nothing', () async {
      final s = await container.read(provider.future);
      expect(s.selectedDate, isNull);
      expect(slots.calls, ['month:2026-11']);
    });

    test('an inactive or unknown service is not available', () async {
      explore.services.add(testService('off', active: false));
      for (final id in ['off', 'missing']) {
        final other = slotPickerViewModelProvider('shop-1', id);
        container.listen(other, (_, _) {});
        await expectLater(
          container.read(other.future),
          throwsA(
            isA<AppException>().having(
              (e) => e.code,
              'code',
              AppErrorCode.serviceNotAvailable,
            ),
          ),
        );
      }
    });

    test('selecting a day loads its slots and refreshes its status', () async {
      await container.read(provider.future);
      slots.statuses[nov13] = DayStatus.limitReached;
      slots.slots[nov13] = [taipeiSlot(nov13, 13)];

      await viewModel().selectDate(nov13);
      expect(state().selectedDate, nov13);
      expect(state().daySlots?.status, DayStatus.limitReached);
      expect(state().statusOf(nov13), DayStatus.limitReached);
      expect(state().isLoadingSlots, isFalse);
    });

    test('a slow answer for an earlier day is discarded', () async {
      await container.read(provider.future);
      slots.statuses[nov13] = DayStatus.open;
      slots.statuses[nov14] = DayStatus.open;
      final slow = Completer<void>();
      slots.pendingDays[nov13] = slow;

      final first = viewModel().selectDate(nov13);
      await viewModel().selectDate(nov14);
      slow.complete();
      await first;
      expect(state().selectedDate, nov14);
      expect(state().daySlots?.date, nov14);
    });

    test('changing month loads and keeps earlier statuses', () async {
      slots.statuses[nov13] = DayStatus.full;
      slots.statuses[DateTime(2026, 12, 1)] = DayStatus.open;
      await container.read(provider.future);

      await viewModel().changeMonth(DateTime(2026, 12, 15));
      expect(state().focusedMonth, DateTime(2026, 12));
      expect(state().statusOf(DateTime(2026, 12, 1)), DayStatus.open);
      expect(state().statusOf(nov13), DayStatus.full);
    });

    test('a failed day query shows the error', () async {
      await container.read(provider.future);
      slots.nextError = const AppException(AppErrorCode.network);
      await viewModel().selectDate(nov13);
      expect(state().error, AppErrorCode.network);
      expect(state().isLoadingSlots, isFalse);
    });

    test('blocked customers see the whole calendar as blocked', () async {
      slots.statuses[nov13] = DayStatus.blocked;
      final s = await container.read(provider.future);
      expect(s.isBlocked, isTrue);
    });

    test('refresh reloads the month and the selected day', () async {
      slots.statuses[nov13] = DayStatus.open;
      await container.read(provider.future);
      slots.calls.clear();
      slots.statuses[nov13] = DayStatus.full;

      await viewModel().refresh();
      expect(slots.calls, containsAll(['month:2026-11', 'day:11/13']));
      expect(state().daySlots?.status, DayStatus.full);
    });
  });
}
