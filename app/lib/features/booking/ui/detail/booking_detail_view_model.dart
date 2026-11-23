import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../core/error/app_error_code.dart';
import '../../../../core/error/app_exception.dart';
import '../../../../core/telemetry/telemetry.dart';
import '../../../../core/launch/external_links.dart';
import '../../../calendar_sync/data/calendar_sync_controller.dart';
import '../../../chat/data/chat_repository.dart';
import '../../data/booking_realtime.dart';
import '../../data/booking_repository.dart';
import '../../domain/booking.dart';
import '../my_bookings/my_bookings_view_model.dart';

part 'booking_detail_view_model.freezed.dart';
part 'booking_detail_view_model.g.dart';

@freezed
abstract class BookingDetailState with _$BookingDetailState {
  const factory BookingDetailState({
    required Booking booking,
    @Default(false) bool isBusy,
    AppErrorCode? error,
  }) = _BookingDetailState;
}

/// C08 預約詳情（客人）：各狀態可用的操作見 docs/09 §2.3
@riverpod
class BookingDetailViewModel extends _$BookingDetailViewModel {
  @override
  Future<BookingDetailState> build(String bookingId) async {
    ref.listen(myBookingChangesProvider, (_, next) {
      if (next.hasValue) ref.invalidateSelf();
    });
    return BookingDetailState(booking: await _fetch());
  }

  BookingRepository get _repository => ref.read(bookingRepositoryProvider);

  Future<Booking> _fetch() async {
    final booking = await _repository.fetch(bookingId);
    if (booking == null) throw const AppException(AppErrorCode.notFound);
    return booking;
  }

  /// 取消預約（原因選填）。成功回傳 true。
  /// 狀態已改變（例如店家剛好拒絕）時重新讀取，並顯示錯誤。
  Future<bool> cancel(String reason) async {
    final current = state.value;
    if (current == null || current.isBusy) return false;
    state = AsyncData(current.copyWith(isBusy: true, error: null));
    final trimmed = reason.trim();
    try {
      final updated = await _repository.cancel(
        bookingId,
        reason: trimmed.isEmpty ? null : trimmed,
      );
      ref.read(telemetryProvider).logEvent(AnalyticsEvent.bookingCancelled, {
        'by': 'customer',
      });
      // RPC 回傳的預約沒有店家資料，沿用原本的
      _done(
        current.copyWith(booking: updated.copyWith(shop: current.booking.shop)),
      );
      return true;
    } on AppException catch (e) {
      var booking = current.booking;
      if (e.code == AppErrorCode.invalidState) {
        try {
          booking = await _fetch();
        } on AppException {
          // 重新讀取失敗就保留原本的資料
        }
      }
      _done(current.copyWith(booking: booking, error: e.code));
      return false;
    }
  }

  void _done(BookingDetailState next) {
    if (!ref.mounted) return;
    state = AsyncData(next.copyWith(isBusy: false));
    // 列表也要反映新的狀態
    ref.invalidate(myBookingsProvider);
  }

  /// 「傳訊息」：取得（必要時建立）與店家的對話，回傳對話 id；失敗時顯示錯誤
  Future<String?> openChat() async {
    final current = state.value;
    if (current == null) return null;
    try {
      final conversation = await ref
          .read(chatRepositoryProvider)
          .getOrCreate(current.booking.shopId);
      return conversation.id;
    } on AppException catch (e) {
      if (ref.mounted) {
        state = AsyncData((state.value ?? current).copyWith(error: e.code));
      }
      return null;
    }
  }

  /// 手動加入行事曆（docs/07 §3.6）。沒有權限時回傳 false
  Future<bool> addToCalendar() async {
    final booking = state.value?.booking;
    if (booking == null) return false;
    return ref
        .read(calendarSyncControllerProvider.notifier)
        .addManually(booking);
  }

  Future<void> openMap() async {
    final address = state.value?.booking.shop?.address;
    if (address != null) await ref.read(externalLinksProvider).openMap(address);
  }

  Future<void> dial() async {
    final phone = state.value?.booking.shop?.phone;
    if (phone != null) await ref.read(externalLinksProvider).dial(phone);
  }
}
