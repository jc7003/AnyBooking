import 'package:freezed_annotation/freezed_annotation.dart';

part 'calendar_sync_entry.freezed.dart';
part 'calendar_sync_entry.g.dart';

/// 行事曆對照表的一筆：預約 ↔ 手機行事曆事件（docs/07 §3.2）
@freezed
abstract class CalendarSyncEntry with _$CalendarSyncEntry {
  const factory CalendarSyncEntry({
    required String eventId,
    required DateTime startsAt,
    required DateTime endsAt,
    required DateTime syncedAt,

    /// 使用者在行事曆 App 手動刪除了事件：不再自動加回
    @Default(false) bool userRemoved,

    /// 從預約詳情手動加入（docs/07 §3.6）
    @Default(false) bool manual,
  }) = _CalendarSyncEntry;

  factory CalendarSyncEntry.fromJson(Map<String, dynamic> json) =>
      _$CalendarSyncEntryFromJson(json);
}
