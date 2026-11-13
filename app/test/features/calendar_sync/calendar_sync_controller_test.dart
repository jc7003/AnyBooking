import 'package:anybooking/core/error/app_error_code.dart';
import 'package:anybooking/core/error/app_exception.dart';
import 'package:anybooking/core/time/clock.dart';
import 'package:anybooking/features/auth/data/auth_repository.dart';
import 'package:anybooking/features/auth/domain/auth_user.dart';
import 'package:anybooking/features/booking/data/booking_realtime.dart';
import 'package:anybooking/features/booking/data/booking_repository.dart';
import 'package:anybooking/features/booking/domain/booking.dart';
import 'package:anybooking/features/calendar_sync/data/calendar_settings_controller.dart';
import 'package:anybooking/features/calendar_sync/data/calendar_sync_controller.dart';
import 'package:anybooking/features/shop/data/shop_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_auth_repository.dart';
import '../../helpers/fake_booking_realtime.dart';
import '../../helpers/fake_booking_repository.dart';
import '../../helpers/fake_calendar_gateway.dart';
import '../../helpers/fake_calendar_preferences.dart';
import '../../helpers/fake_shop_repository.dart';

/// 台北 11/12 10:00
final now = DateTime.utc(2026, 11, 12, 2);

void main() {
  late FakeBookingRepository bookings;
  late FakeBookingRealtime realtime;
  late FakeCalendarGateway calendar;
  late FakeCalendarPreferences prefs;
  late ProviderContainer container;

  /// u1 在別家店的預約（客人身分）
  Booking mine(String id, {BookingStatus status = BookingStatus.confirmed}) =>
      testBooking(id, status: status).copyWith(shopId: 'shop-9');

  /// 別人在 u1 的店 shop-1 的預約（店家身分）
  Booking forMyShop(String id) =>
      testBooking(id, status: BookingStatus.confirmed, customerId: 'u2');

  setUp(() {
    bookings = FakeBookingRepository()..names = {'u2': '王小明'};
    realtime = FakeBookingRealtime();
    calendar = FakeCalendarGateway();
    prefs = FakeCalendarPreferences(auto: true);
    container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(
          FakeAuthRepository(signedInAs: const AuthUser(id: 'u1')),
        ),
        bookingRepositoryProvider.overrideWithValue(bookings),
        shopRepositoryProvider.overrideWithValue(
          FakeShopRepository(shop: testShop()),
        ),
        bookingRealtimeProvider.overrideWithValue(realtime),
        calendarGatewayProvider.overrideWithValue(calendar),
        calendarPreferencesProvider.overrideWithValue(prefs),
        clockProvider.overrideWithValue(() => now),
      ],
      retry: (_, _) => null,
    );
  });

  CalendarSyncController controller() =>
      container.read(calendarSyncControllerProvider.notifier);

  CalendarSettingsController settings() =>
      container.read(calendarSettingsControllerProvider.notifier);

  /// 等待 listen 觸發的同步跑完
  Future<void> settle() async {
    await pumpEventQueue();
    await controller().sync();
  }

  // 同步還在跑就 dispose 會在 provider 內部拋錯
  tearDown(() async {
    await settle();
    container.dispose();
  });

  test('sync adds confirmed customer and shop bookings', () async {
    bookings.bookings = [
      mine('m1'),
      mine('m2', status: BookingStatus.pending),
      forMyShop('s1'),
    ];
    await settle();

    expect(prefs.map.keys, unorderedEquals(['m1', 's1']));
    final titles = calendar.events.values.map((e) => e.title).toList();
    expect(titles, hasLength(2));
    expect(titles.any((t) => t.contains('王小明')), isTrue);
  });

  test('a realtime change triggers another sync', () async {
    await settle();
    expect(calendar.events, isEmpty);

    bookings.bookings = [mine('m1')];
    realtime.emitCustomer('u1');
    await settle();
    expect(prefs.map.keys, ['m1']);

    bookings.bookings = [mine('m1', status: BookingStatus.cancelled)];
    realtime.emitCustomer('u1');
    await settle();
    expect(prefs.map, isEmpty);
    expect(calendar.events, isEmpty);
  });

  test('a shop realtime change triggers sync', () async {
    await settle();
    bookings.bookings = [forMyShop('s1')];
    realtime.emitShop('shop-1');
    await settle();
    expect(prefs.map.keys, ['s1']);
  });

  test('nothing is added while auto sync is not enabled', () async {
    prefs.auto = null;
    bookings.bookings = [mine('m1')];
    await settle();
    expect(calendar.events, isEmpty);
  });

  test('a failed query leaves existing events alone', () async {
    bookings.bookings = [mine('m1')];
    await settle();
    expect(calendar.events, hasLength(1));

    bookings.bookings = [];
    bookings.nextError = const AppException(AppErrorCode.unknown);
    await controller().sync();
    expect(calendar.events, hasLength(1));
    expect(prefs.map.keys, ['m1']);
  });

  test('enableAutoSync asks for permission and stores the result', () async {
    prefs.auto = null;
    calendar
      ..granted = false
      ..grantOnRequest = false;
    expect(
      await settings().enableAutoSync(),
      CalendarEnableResult.permissionDenied,
    );
    expect(prefs.auto, isFalse);

    calendar.grantOnRequest = true;
    bookings.bookings = [mine('m1')];
    expect(await settings().enableAutoSync(), CalendarEnableResult.enabled);
    expect(prefs.auto, isTrue);
    await settle();
    expect(prefs.map.keys, ['m1']);
  });

  test('first ask only while the preference is unset', () async {
    prefs.auto = null;
    expect(await settings().needsFirstAsk(), isTrue);
    prefs.auto = false;
    expect(await settings().needsFirstAsk(), isFalse);
  });

  test('openSystemSettings opens the app settings', () async {
    await settings().openSystemSettings();
    expect(calendar.calls, contains('openSettings'));
  });

  test('disableAutoSync stores false', () async {
    await settings().disableAutoSync();
    expect(prefs.auto, isFalse);
  });

  test('addManually adds one booking even with auto sync off', () async {
    prefs.auto = false;
    await settle();
    expect(await controller().addManually(mine('m1')), isTrue);
    expect(prefs.map['m1']?.manual, isTrue);
    expect(calendar.events, hasLength(1));
    expect((await container.read(calendarSyncEntriesProvider.future)).keys, [
      'm1',
    ]);
  });

  test('addManually returns false without permission', () async {
    calendar
      ..granted = false
      ..grantOnRequest = false;
    expect(await controller().addManually(mine('m1')), isFalse);
    expect(prefs.map, isEmpty);
  });
}
