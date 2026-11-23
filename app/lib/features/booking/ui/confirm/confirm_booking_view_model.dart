import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../core/error/app_error_code.dart';
import '../../../../core/error/app_exception.dart';
import '../../../../core/telemetry/telemetry.dart';
import '../../../../core/time/clock.dart';
import '../../../shop/data/shop_settings_repository.dart';
import '../../data/booking_repository.dart';
import '../../domain/booking.dart';
import '../../domain/booking_draft.dart';

part 'confirm_booking_view_model.freezed.dart';
part 'confirm_booking_view_model.g.dart';

@freezed
abstract class ConfirmBookingState with _$ConfirmBookingState {
  const factory ConfirmBookingState({
    required BookingDraft draft,

    /// 店家最晚確認的時間（預估；實際以建立後的 expires_at 為準）
    required DateTime confirmDeadline,
    @Default(false) bool isSubmitting,
    AppErrorCode? error,
  }) = _ConfirmBookingState;
}

/// 送出失敗時，這些錯誤代表時段已經不能用：提示後回到 C04 重新整理（docs/09 §2.2）。
/// 其他錯誤（網路等）留在本頁，讓使用者重試。
bool returnsToSlotPicker(AppErrorCode code) => const {
  AppErrorCode.serviceNotAvailable,
  AppErrorCode.invalidSlot,
  AppErrorCode.outOfWindow,
  AppErrorCode.cutoffPassed,
  AppErrorCode.slotUnavailable,
  AppErrorCode.dailyLimitReached,
  AppErrorCode.blocked,
  AppErrorCode.notAllowed,
}.contains(code);

/// 備註上限（bookings.customer_note，docs/03 §4）
const customerNoteMaxLength = 200;

/// C05 確認預約
@riverpod
class ConfirmBookingViewModel extends _$ConfirmBookingViewModel {
  @override
  Future<ConfirmBookingState> build(BookingDraft draft) async {
    final settings = await ref
        .read(shopSettingsRepositoryProvider)
        .fetch(draft.shop.id);
    final byTimeout = ref
        .read(clockProvider)()
        .add(Duration(hours: settings.confirmTimeoutHours));
    final start = draft.slot.startsAt;
    // docs/06 §3：expires_at = least(now + 確認期限, starts_at)
    return ConfirmBookingState(
      draft: draft,
      confirmDeadline: byTimeout.isBefore(start) ? byTimeout : start,
    );
  }

  /// 成功回傳新預約；失敗回傳 null，錯誤放在 state.error
  Future<Booking?> submit(String note) async {
    final current = state.value;
    if (current == null || current.isSubmitting) return null;
    state = AsyncData(current.copyWith(isSubmitting: true, error: null));
    final trimmed = note.trim();
    try {
      final booking = await ref
          .read(bookingRepositoryProvider)
          .create(
            shopId: current.draft.shop.id,
            serviceId: current.draft.service.id,
            startsAt: current.draft.slot.startsAt,
            note: trimmed.isEmpty ? null : trimmed,
          );
      ref.read(telemetryProvider).logEvent(AnalyticsEvent.bookingCreated);
      if (ref.mounted) state = AsyncData(current);
      return booking;
    } on AppException catch (e) {
      if (ref.mounted) state = AsyncData(current.copyWith(error: e.code));
      return null;
    }
  }
}
