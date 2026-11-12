import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../core/error/app_error_code.dart';
import '../../../../core/error/app_exception.dart';
import '../../data/booking_repository.dart';
import '../../domain/booking.dart';

part 'booking_submitted_view_model.g.dart';

/// C06 預約已送出：重新查詢這筆預約，顯示確認期限
@riverpod
Future<Booking> bookingSubmitted(Ref ref, String bookingId) async {
  final booking = await ref.read(bookingRepositoryProvider).fetch(bookingId);
  if (booking == null) throw const AppException(AppErrorCode.notFound);
  return booking;
}
