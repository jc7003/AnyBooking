import 'package:anybooking/core/error/app_error_code.dart';
import 'package:anybooking/core/error/app_exception.dart';
import 'package:anybooking/features/booking/data/booking_repository.dart';
import 'package:anybooking/features/booking/domain/booking.dart';

/// 測試用：在記憶體中保存預約。狀態變更只做最基本的檢查，規則以後端 pgTAP 測試為準。
class FakeBookingRepository implements BookingRepository {
  FakeBookingRepository([List<Booking>? bookings]) : bookings = [...?bookings];

  List<Booking> bookings;
  Map<String, String> names = {};

  /// cancel 時記錄的取消方（客人畫面的測試用 customer、店家畫面用 merchant）
  BookingActor cancelActor = BookingActor.customer;
  AppException? nextError;
  final calls = <String>[];

  void _throwIfNeeded() {
    final error = nextError;
    if (error != null) {
      nextError = null;
      throw error;
    }
  }

  Booking _replace(String id, Booking Function(Booking) change) {
    final index = bookings.indexWhere((b) => b.id == id);
    if (index < 0) throw const AppException(AppErrorCode.notFound);
    return bookings[index] = change(bookings[index]);
  }

  @override
  Future<Booking> create({
    required String shopId,
    required String serviceId,
    required DateTime startsAt,
    String? note,
  }) async {
    calls.add('create:${note ?? '-'}');
    _throwIfNeeded();
    final booking = testBooking(
      'new-${bookings.length + 1}',
      startsAt: startsAt,
    ).copyWith(shopId: shopId, serviceId: serviceId, customerNote: note);
    bookings.add(booking);
    return booking;
  }

  @override
  Future<Booking?> fetch(String bookingId) async {
    _throwIfNeeded();
    return bookings.where((b) => b.id == bookingId).firstOrNull;
  }

  @override
  Future<List<Booking>> fetchMine(String customerId) async {
    calls.add('fetchMine');
    _throwIfNeeded();
    return bookings.where((b) => b.customerId == customerId).toList()
      ..sort((a, b) => a.startsAt.compareTo(b.startsAt));
  }

  @override
  Future<List<Booking>> fetchForShop(
    String shopId, {
    List<BookingStatus>? statuses,
    DateTime? from,
    DateTime? to,
  }) async {
    calls.add('fetchForShop');
    _throwIfNeeded();
    return bookings
        .where(
          (b) =>
              b.shopId == shopId &&
              (statuses == null || statuses.contains(b.status)) &&
              (from == null || !b.startsAt.isBefore(from)) &&
              (to == null || b.startsAt.isBefore(to)),
        )
        .toList()
      ..sort((a, b) => a.startsAt.compareTo(b.startsAt));
  }

  @override
  Future<Map<String, String>> fetchCustomerNames(
    Iterable<String> customerIds,
  ) async {
    _throwIfNeeded();
    return {for (final id in customerIds) id: ?names[id]};
  }

  @override
  Future<Booking> confirm(String bookingId) async {
    calls.add('confirm:$bookingId');
    _throwIfNeeded();
    return _replace(
      bookingId,
      (b) => b.copyWith(status: BookingStatus.confirmed),
    );
  }

  @override
  Future<Booking> reject(String bookingId, {String? reason}) async {
    calls.add('reject:$bookingId:${reason ?? '-'}');
    _throwIfNeeded();
    return _replace(
      bookingId,
      (b) => b.copyWith(
        status: BookingStatus.rejected,
        cancelledBy: BookingActor.merchant,
        cancelReason: reason,
      ),
    );
  }

  @override
  Future<Booking> cancel(String bookingId, {String? reason}) async {
    calls.add('cancel:$bookingId:${reason ?? '-'}');
    _throwIfNeeded();
    return _replace(
      bookingId,
      (b) => b.copyWith(
        status: BookingStatus.cancelled,
        cancelledBy: cancelActor,
        cancelReason: reason,
      ),
    );
  }

  @override
  Future<Booking> markNoShow(String bookingId) async {
    calls.add('noShow:$bookingId');
    _throwIfNeeded();
    return _replace(bookingId, (b) => b.copyWith(status: BookingStatus.noShow));
  }
}

/// 30 分鐘的剪髮預約；預設台北 2026-11-13 10:00，客人 u1，店家 shop-1
Booking testBooking(
  String id, {
  DateTime? startsAt,
  BookingStatus status = BookingStatus.pending,
  String customerId = 'u1',
  DateTime? expiresAt,
}) {
  final start = startsAt ?? DateTime.utc(2026, 11, 13, 2);
  return Booking(
    id: id,
    shopId: 'shop-1',
    customerId: customerId,
    serviceId: 'a',
    serviceName: '剪髮',
    durationMinutes: 30,
    price: 400,
    startsAt: start,
    endsAt: start.add(const Duration(minutes: 30)),
    status: status,
    expiresAt: expiresAt ?? DateTime.utc(2026, 11, 12, 13),
    createdAt: DateTime.utc(2026, 11, 12, 1),
    shop: const BookingShop(
      id: 'shop-1',
      name: '小明理髮',
      timezone: 'Asia/Taipei',
    ),
  );
}
