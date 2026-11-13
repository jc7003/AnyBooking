import 'package:anybooking/core/error/app_exception.dart';
import 'package:anybooking/features/booking/domain/booking.dart';
import 'package:anybooking/features/time_off/data/time_off_repository.dart';
import 'package:anybooking/features/time_off/domain/time_off.dart';

/// 測試用：在記憶體中保存請假；[affected] 是 preview／create 會影響的預約
class FakeTimeOffRepository implements TimeOffRepository {
  FakeTimeOffRepository({List<TimeOff>? items, List<AffectedBooking>? affected})
    : items = [...?items],
      affected = [...?affected];

  List<TimeOff> items;
  List<AffectedBooking> affected;
  AppException? nextError;
  final calls = <String>[];

  void _throwIfNeeded() {
    final error = nextError;
    if (error != null) {
      nextError = null;
      throw error;
    }
  }

  @override
  Future<List<TimeOff>> fetchUpcoming(
    String shopId, {
    required DateTime now,
  }) async {
    _throwIfNeeded();
    return items.where((t) => t.endsAt.isAfter(now)).toList()
      ..sort((a, b) => a.startsAt.compareTo(b.startsAt));
  }

  @override
  Future<void> delete(String timeOffId) async {
    calls.add('delete:$timeOffId');
    _throwIfNeeded();
    items.removeWhere((t) => t.id == timeOffId);
  }

  @override
  Future<List<AffectedBooking>> preview(DateTime start, DateTime end) async {
    calls.add('preview:${start.toIso8601String()}~${end.toIso8601String()}');
    _throwIfNeeded();
    return [...affected];
  }

  @override
  Future<TimeOffResult> create(
    DateTime start,
    DateTime end, {
    String? reason,
    String? messageToCustomers,
  }) async {
    calls.add('create:${reason ?? '-'}:${messageToCustomers ?? '-'}');
    _throwIfNeeded();
    final id = 't${items.length + 1}';
    items.add(TimeOff(id: id, startsAt: start, endsAt: end, reason: reason));
    final cancelled = affected.map((b) => b.id).toList();
    affected = [];
    return TimeOffResult(timeOffId: id, cancelledBookingIds: cancelled);
  }
}

/// 受影響的預約：台北 11/13 12:00 剪髮
AffectedBooking testAffected(
  String id, {
  String customerId = 'u2',
  String customerName = '王小明',
  BookingStatus status = BookingStatus.confirmed,
}) => AffectedBooking(
  id: id,
  customerId: customerId,
  customerName: customerName,
  serviceName: '剪髮',
  startsAt: DateTime.utc(2026, 11, 13, 4),
  endsAt: DateTime.utc(2026, 11, 13, 4, 30),
  status: status,
);
