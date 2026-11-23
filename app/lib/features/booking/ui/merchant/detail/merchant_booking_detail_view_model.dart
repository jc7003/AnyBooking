import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../../core/error/app_error_code.dart';
import '../../../../../core/error/app_exception.dart';
import '../../../../../core/telemetry/telemetry.dart';
import '../../../../chat/data/chat_repository.dart';
import '../../../data/booking_realtime.dart';
import '../../../data/booking_repository.dart';
import '../../../domain/booking.dart';
import '../merchant_refresh.dart';

part 'merchant_booking_detail_view_model.freezed.dart';
part 'merchant_booking_detail_view_model.g.dart';

@freezed
abstract class MerchantBookingDetailState with _$MerchantBookingDetailState {
  const factory MerchantBookingDetailState({
    required Booking booking,

    /// 客人名稱；查不到時為 null
    String? customerName,
    @Default(false) bool isBusy,
    AppErrorCode? error,
  }) = _MerchantBookingDetailState;
}

/// M04 預約詳情（店家）：確認／拒絕／取消（原因必填）／標記未到場
@riverpod
class MerchantBookingDetailViewModel extends _$MerchantBookingDetailViewModel {
  @override
  Future<MerchantBookingDetailState> build(String bookingId) {
    ref.listen(shopBookingChangesProvider, (_, next) {
      if (next.hasValue) ref.invalidateSelf();
    });
    return _load();
  }

  BookingRepository get _repository => ref.read(bookingRepositoryProvider);

  Future<MerchantBookingDetailState> _load() async {
    final booking = await _repository.fetch(bookingId);
    if (booking == null) throw const AppException(AppErrorCode.notFound);
    final names = await _repository.fetchCustomerNames([booking.customerId]);
    return MerchantBookingDetailState(
      booking: booking,
      customerName: names[booking.customerId],
    );
  }

  /// 「傳訊息」：這位客人與自己店的對話 id；找不到時顯示錯誤
  Future<String?> openChat() async {
    final current = state.value;
    if (current == null) return null;
    final booking = current.booking;
    try {
      final conversation = await ref
          .read(chatRepositoryProvider)
          .findConversation(
            shopId: booking.shopId,
            customerId: booking.customerId,
          );
      if (conversation == null) {
        throw const AppException(AppErrorCode.notFound);
      }
      return conversation.id;
    } on AppException catch (e) {
      if (ref.mounted) {
        state = AsyncData((state.value ?? current).copyWith(error: e.code));
      }
      return null;
    }
  }

  Future<bool> confirm() => _run(
    () => _repository.confirm(bookingId),
    event: AnalyticsEvent.bookingConfirmed,
  );

  Future<bool> reject(String reason) =>
      _run(() => _repository.reject(bookingId, reason: _optional(reason)));

  /// 原因必填：空白時不送出，直接顯示 REASON_REQUIRED
  Future<bool> cancel(String reason) async {
    final trimmed = reason.trim();
    if (trimmed.isEmpty) {
      final current = state.value;
      if (current != null) {
        state = AsyncData(current.copyWith(error: AppErrorCode.reasonRequired));
      }
      return false;
    }
    return _run(
      () => _repository.cancel(bookingId, reason: trimmed),
      event: AnalyticsEvent.bookingCancelled,
      parameters: const {'by': 'merchant'},
    );
  }

  Future<bool> markNoShow() => _run(() => _repository.markNoShow(bookingId));

  static String? _optional(String reason) {
    final trimmed = reason.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  /// 成功或失敗都重新讀取（INVALID_STATE 代表狀態已被別人或系統改變）
  /// [event]：成功時記錄的分析事件（docs/02 §9）
  Future<bool> _run(
    Future<Booking> Function() action, {
    AnalyticsEvent? event,
    Map<String, String> parameters = const {},
  }) async {
    final current = state.value;
    if (current == null || current.isBusy) return false;
    state = AsyncData(current.copyWith(isBusy: true, error: null));
    AppErrorCode? error;
    try {
      await action();
      if (event != null) {
        ref.read(telemetryProvider).logEvent(event, parameters);
      }
    } on AppException catch (e) {
      error = e.code;
    }
    if (!ref.mounted) return error == null;
    invalidateMerchantBookings(ref, detail: false);
    try {
      final next = await _load();
      if (ref.mounted) state = AsyncData(next.copyWith(error: error));
    } on AppException catch (e) {
      if (ref.mounted) {
        state = AsyncData(
          current.copyWith(isBusy: false, error: error ?? e.code),
        );
      }
    }
    return error == null;
  }
}
