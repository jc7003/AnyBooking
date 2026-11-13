import 'package:freezed_annotation/freezed_annotation.dart';

import '../../booking/domain/booking.dart';

part 'time_off.freezed.dart';
part 'time_off.g.dart';

/// 請假（time_off 表，docs/03 §3）。[reason] 只給店家自己看
@freezed
abstract class TimeOff with _$TimeOff {
  const factory TimeOff({
    required String id,
    required DateTime startsAt,
    required DateTime endsAt,
    String? reason,
  }) = _TimeOff;

  factory TimeOff.fromJson(Map<String, dynamic> json) =>
      _$TimeOffFromJson(json);
}

/// 請假期間會被取消的預約（preview_time_off 的一筆，docs/06 §4）
@freezed
abstract class AffectedBooking with _$AffectedBooking {
  const factory AffectedBooking({
    required String id,
    required String customerId,

    /// 可能是空字串（畫面顯示「客人」）
    @Default('') String customerName,
    required String serviceName,
    required DateTime startsAt,
    required DateTime endsAt,
    required BookingStatus status,
  }) = _AffectedBooking;

  factory AffectedBooking.fromJson(Map<String, dynamic> json) =>
      _$AffectedBookingFromJson(json);
}

/// create_time_off 的結果
class TimeOffResult {
  const TimeOffResult({
    required this.timeOffId,
    required this.cancelledBookingIds,
  });

  final String timeOffId;
  final List<String> cancelledBookingIds;
}
