import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'detail/merchant_booking_detail_view_model.dart';
import 'list/merchant_bookings_view_model.dart';
import 'today/today_view_model.dart';

/// 店家改變了某筆預約：讓其他畫面（今日、預約列表、預約詳情）重新查詢。
/// 發起操作的畫面自己重新讀取（才能保留錯誤訊息），所以用參數排除。
void invalidateMerchantBookings(
  Ref ref, {
  bool today = true,
  bool list = true,
  bool detail = true,
}) {
  if (today) ref.invalidate(todayViewModelProvider);
  if (list) ref.invalidate(merchantBookingsViewModelProvider);
  if (detail) ref.invalidate(merchantBookingDetailViewModelProvider);
}
