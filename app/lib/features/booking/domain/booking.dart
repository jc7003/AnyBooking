import 'package:freezed_annotation/freezed_annotation.dart';

part 'booking.freezed.dart';
part 'booking.g.dart';

/// 預約狀態（docs/04 §1）
enum BookingStatus {
  pending,
  confirmed,
  rejected,
  expired,
  cancelled,
  completed,
  @JsonValue('no_show')
  noShow;

  /// 佔用時段的有效狀態
  bool get isActive => this == pending || this == confirmed;
}

/// 取消／拒絕的一方（actor_type）
enum BookingActor { customer, merchant, system }

/// 店家沒有提供時區時使用（App 目前只服務台灣）
const defaultShopTimezone = 'Asia/Taipei';

/// 預約（bookings 表，docs/03 §4）。服務名稱、時長、價格是建立當下的快照。
@freezed
abstract class Booking with _$Booking {
  const Booking._();

  const factory Booking({
    required String id,
    required String shopId,
    required String customerId,
    String? serviceId,
    required String serviceName,
    required int durationMinutes,
    int? price,
    required DateTime startsAt,
    required DateTime endsAt,
    required BookingStatus status,
    DateTime? expiresAt,
    String? customerNote,
    BookingActor? cancelledBy,
    String? cancelReason,
    DateTime? confirmedAt,
    DateTime? closedAt,
    required DateTime createdAt,

    /// 查詢時一併帶出的店家資料（RPC 回傳的預約沒有）
    @JsonKey(name: 'shops') BookingShop? shop,
  }) = _Booking;

  factory Booking.fromJson(Map<String, dynamic> json) =>
      _$BookingFromJson(json);

  String get timezone => shop?.timezone ?? defaultShopTimezone;
}

/// 預約畫面需要的店家資料
@freezed
abstract class BookingShop with _$BookingShop {
  const factory BookingShop({
    required String id,
    required String name,
    required String timezone,
    String? address,
    String? phone,
  }) = _BookingShop;

  factory BookingShop.fromJson(Map<String, dynamic> json) =>
      _$BookingShopFromJson(json);
}
