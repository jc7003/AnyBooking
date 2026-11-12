import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../core/error/app_error_code.dart';
import '../../../../core/error/app_exception.dart';
import '../../../../core/time/clock.dart';
import '../../../auth/data/auth_repository.dart';
import '../../data/booking_realtime.dart';
import '../../data/booking_repository.dart';
import '../../domain/booking.dart';
import '../../domain/booking_rules.dart';

part 'my_bookings_view_model.freezed.dart';
part 'my_bookings_view_model.g.dart';

@freezed
abstract class MyBookingsState with _$MyBookingsState {
  const factory MyBookingsState({
    required List<Booking> upcoming,
    required List<Booking> past,
  }) = _MyBookingsState;
}

/// C07 我的預約：分頁「即將到來／過去」（docs/09 §2）。
/// 每次進入畫面、回到前景、預約有變更時重新查詢。
@riverpod
Future<MyBookingsState> myBookings(Ref ref) async {
  // 預約有變化（例如店家確認）時重新查詢（docs/02 §3.1）
  ref.listen(myBookingChangesProvider, (_, next) {
    if (next.hasValue) ref.invalidateSelf();
  });
  final userId = ref.read(authRepositoryProvider).currentUser?.id;
  if (userId == null) throw const AppException(AppErrorCode.notAuthenticated);
  final all = await ref.read(bookingRepositoryProvider).fetchMine(userId);
  final now = ref.read(clockProvider)();
  return MyBookingsState(
    upcoming: upcomingBookings(all, now),
    past: pastBookings(all, now),
  );
}
