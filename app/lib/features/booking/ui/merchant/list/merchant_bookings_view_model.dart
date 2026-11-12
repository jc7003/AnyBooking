import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../../core/time/clock.dart';
import '../../../../../core/time/shop_time.dart';
import '../../../../shop/data/shop_repository.dart';
import '../../../data/booking_realtime.dart';
import '../../../data/booking_repository.dart';
import '../../../domain/booking.dart';
import '../../../domain/booking_rules.dart';

part 'merchant_bookings_view_model.freezed.dart';
part 'merchant_bookings_view_model.g.dart';

@freezed
abstract class MerchantBookingsState with _$MerchantBookingsState {
  const factory MerchantBookingsState({
    /// 篩選的日期（店家時區）；null = 全部
    DateTime? date,
    required DateTime today,
    required List<Booking> pending,
    required List<Booking> upcoming,
    required List<Booking> past,
    required Map<String, String> customerNames,
  }) = _MerchantBookingsState;
}

/// M03 預約列表：分頁「待確認／即將到來／過去」，可依日期篩選（docs/09 §3）
@riverpod
class MerchantBookingsViewModel extends _$MerchantBookingsViewModel {
  @override
  Future<MerchantBookingsState> build() {
    ref.listen(shopBookingChangesProvider, (_, next) {
      if (next.hasValue) refresh();
    });
    return _load(null);
  }

  Future<MerchantBookingsState> _load(DateTime? date) async {
    final shop = await fetchMyShopOrThrow(ref);
    final repository = ref.read(bookingRepositoryProvider);
    final now = ref.read(clockProvider)();
    final all = await repository.fetchForShop(
      shop.id,
      from: date == null ? null : shopDayStart(date, shop.timezone),
      to: date == null
          ? null
          : shopDayStart(date.add(const Duration(days: 1)), shop.timezone),
    );
    final names = await repository.fetchCustomerNames(
      all.map((b) => b.customerId),
    );
    final split = splitForMerchant(all, now);
    return MerchantBookingsState(
      date: date,
      today: shopToday(now, shop.timezone),
      pending: split.pending,
      upcoming: split.upcoming,
      past: split.past,
      customerNames: names,
    );
  }

  /// 選擇日期（null = 清除篩選）
  Future<void> setDate(DateTime? date) async {
    // 設定 AsyncLoading 時 Riverpod 會保留原本的資料（畫面不會閃成空白）
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => _load(date == null ? null : dateOnly(date)),
    );
  }

  Future<void> refresh() => setDate(state.value?.date);
}
