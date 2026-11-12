import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../core/error/app_error_code.dart';
import '../../../../core/error/app_exception.dart';
import '../../../../core/time/clock.dart';
import '../../../../core/time/shop_time.dart';
import '../../../explore/data/explore_repository.dart';
import '../../../shop/domain/service.dart';
import '../../../shop/domain/shop.dart';
import '../../data/slot_repository.dart';
import '../../domain/slots.dart';

part 'slot_picker_view_model.freezed.dart';
part 'slot_picker_view_model.g.dart';

@freezed
abstract class SlotPickerState with _$SlotPickerState {
  const SlotPickerState._();

  const factory SlotPickerState({
    required Shop shop,
    required Service service,

    /// 店家時區的今天
    required DateTime today,

    /// 月曆顯示的月份（1 日）
    required DateTime focusedMonth,

    /// 已讀取的每一天的狀態（切換月份時累加）
    @Default({}) Map<DateTime, DayStatus> dayStatuses,
    @Default(false) bool isLoadingMonth,
    DateTime? selectedDate,
    DaySlots? daySlots,
    @Default(false) bool isLoadingSlots,
    AppErrorCode? error,
  }) = _SlotPickerState;

  /// 月曆可以切換到的範圍：本月～6 個月後（可預約範圍最多 6 個月，docs/03 §2）
  DateTime get firstDay => DateTime(today.year, today.month);
  DateTime get lastDay => DateTime(today.year, today.month + 7, 0);

  DayStatus? statusOf(DateTime date) => dayStatuses[dateOnly(date)];

  /// 被封鎖時整個月曆都不能用
  bool get isBlocked => dayStatuses.values.contains(DayStatus.blocked);

  /// 店家時區的時間
  DateTime toShopTime(DateTime instant) => inShopTime(instant, shop.timezone);
}

/// C04 選擇時段（docs/09 §2.1）：月曆用 get_available_dates，點日期後用 get_available_slots
@riverpod
class SlotPickerViewModel extends _$SlotPickerViewModel {
  /// 每次選日期遞增；回應回來時若已選了別天，就丟棄
  var _daySeq = 0;
  var _monthSeq = 0;

  SlotRepository get _slots => ref.read(slotRepositoryProvider);

  @override
  Future<SlotPickerState> build(String shopId, String serviceId) async {
    final explore = ref.read(exploreRepositoryProvider);
    final shop = await explore.fetchShop(shopId);
    if (shop == null) throw const AppException(AppErrorCode.notFound);
    final services = await explore.fetchActiveServices(shopId);
    final service = services.where((s) => s.id == serviceId).firstOrNull;
    if (service == null) {
      throw const AppException(AppErrorCode.serviceNotAvailable);
    }

    final today = shopToday(ref.read(clockProvider)(), shop.timezone);
    final month = DateTime(today.year, today.month);
    final statuses = await _slots.fetchMonth(shopId, serviceId, month);

    // 預設選本月第一個可預約的日子
    final firstOpen =
        (statuses.entries
                .where((e) => e.value.hasSlots && !e.key.isBefore(today))
                .map((e) => e.key)
                .toList()
              ..sort())
            .firstOrNull;
    final daySlots = firstOpen == null
        ? null
        : await _slots.fetchDay(shopId, serviceId, firstOpen);

    return SlotPickerState(
      shop: shop,
      service: service,
      today: today,
      focusedMonth: month,
      dayStatuses: statuses,
      selectedDate: firstOpen,
      daySlots: daySlots,
    );
  }

  void _emit(SlotPickerState next) {
    if (ref.mounted) state = AsyncData(next);
  }

  Future<void> changeMonth(DateTime month) async {
    final current = state.value;
    if (current == null) return;
    final first = DateTime(month.year, month.month);
    final seq = ++_monthSeq;
    _emit(
      current.copyWith(focusedMonth: first, isLoadingMonth: true, error: null),
    );
    try {
      final statuses = await _slots.fetchMonth(shopId, serviceId, first);
      final latest = state.value;
      if (latest == null || seq != _monthSeq) return;
      _emit(
        latest.copyWith(
          dayStatuses: {...latest.dayStatuses, ...statuses},
          isLoadingMonth: false,
        ),
      );
    } on AppException catch (e) {
      final latest = state.value;
      if (latest == null || seq != _monthSeq) return;
      _emit(latest.copyWith(isLoadingMonth: false, error: e.code));
    }
  }

  Future<void> selectDate(DateTime date) async {
    final current = state.value;
    if (current == null) return;
    final day = dateOnly(date);
    final seq = ++_daySeq;
    _emit(
      current.copyWith(
        selectedDate: day,
        daySlots: null,
        isLoadingSlots: true,
        error: null,
      ),
    );
    try {
      final slots = await _slots.fetchDay(shopId, serviceId, day);
      final latest = state.value;
      if (latest == null || seq != _daySeq) return;
      _emit(
        latest.copyWith(
          daySlots: slots,
          // 時段查詢的結果比月曆新，順便更新月曆上的狀態
          dayStatuses: {...latest.dayStatuses, day: slots.status},
          isLoadingSlots: false,
        ),
      );
    } on AppException catch (e) {
      final latest = state.value;
      if (latest == null || seq != _daySeq) return;
      _emit(latest.copyWith(isLoadingSlots: false, error: e.code));
    }
  }

  /// 回到前景、或 C05 送出失敗回來時：重新查詢目前的月份與選取的日子
  Future<void> refresh() async {
    final current = state.value;
    if (current == null) return;
    final selected = current.selectedDate;
    await Future.wait([
      changeMonth(current.focusedMonth),
      if (selected != null) selectDate(selected),
    ]);
  }
}
