import 'dart:async';

import 'package:anybooking/core/error/app_exception.dart';
import 'package:anybooking/features/booking/data/slot_repository.dart';
import 'package:anybooking/features/booking/domain/slots.dart';

/// 測試用：每天的狀態與時段。沒設定的日子為 closed。
class FakeSlotRepository implements SlotRepository {
  final statuses = <DateTime, DayStatus>{};
  final slots = <DateTime, List<TimeSlot>>{};
  AppException? nextError;
  final calls = <String>[];

  /// 設定後，查詢該日會等到 completer 完成才回傳
  final pendingDays = <DateTime, Completer<void>>{};

  void _throwIfNeeded() {
    final error = nextError;
    if (error != null) {
      nextError = null;
      throw error;
    }
  }

  @override
  Future<Map<DateTime, DayStatus>> fetchMonth(
    String shopId,
    String serviceId,
    DateTime month,
  ) async {
    calls.add('month:${month.year}-${month.month}');
    _throwIfNeeded();
    final days = DateTime(month.year, month.month + 1, 0).day;
    return {
      for (var d = 1; d <= days; d++)
        DateTime(month.year, month.month, d):
            statuses[DateTime(month.year, month.month, d)] ?? DayStatus.closed,
    };
  }

  @override
  Future<DaySlots> fetchDay(
    String shopId,
    String serviceId,
    DateTime date,
  ) async {
    calls.add('day:${date.month}/${date.day}');
    await pendingDays[date]?.future;
    _throwIfNeeded();
    final status = statuses[date] ?? DayStatus.closed;
    return DaySlots(
      date: date,
      status: status,
      slots: status.hasSlots ? slots[date] ?? const [] : const [],
    );
  }
}

/// 台北時間 [hour]:[minute] 開始、[minutes] 分鐘的時段
TimeSlot taipeiSlot(
  DateTime date,
  int hour, [
  int minute = 0,
  int minutes = 30,
]) {
  final start = DateTime.utc(date.year, date.month, date.day, hour - 8, minute);
  return TimeSlot(
    startsAt: start,
    endsAt: start.add(Duration(minutes: minutes)),
  );
}
