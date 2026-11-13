import '../../../core/format/date_text.dart';
import '../../../core/time/shop_time.dart';
import '../../../l10n/app_localizations.dart';
import '../../shop/domain/business_hours.dart';

/// M10 表單的期間（docs/09 §3.8）。日期是店家當地的日期（只有年月日）
class TimeOffDraft {
  const TimeOffDraft({
    required this.allDay,
    required this.startDate,
    required this.endDate,
    this.startMinutes = 9 * 60,
    this.endMinutes = 18 * 60,
  });

  /// 整天：startDate 00:00 ～ endDate 隔天 00:00
  final bool allDay;
  final DateTime startDate;

  /// 整天時的結束日（含）；部分時段只用 [startDate]
  final DateTime endDate;

  /// 部分時段的開始、結束（當天 0:00 起算的分鐘數，30 分鐘為單位）
  final int startMinutes;
  final int endMinutes;

  TimeOffDraft copyWith({
    bool? allDay,
    DateTime? startDate,
    DateTime? endDate,
    int? startMinutes,
    int? endMinutes,
  }) => TimeOffDraft(
    allDay: allDay ?? this.allDay,
    startDate: startDate ?? this.startDate,
    endDate: endDate ?? this.endDate,
    startMinutes: startMinutes ?? this.startMinutes,
    endMinutes: endMinutes ?? this.endMinutes,
  );
}

/// 表單 → 實際的請假期間（UTC）。開始已經過去時以 [now] 為開始；
/// 期間不成立（結束不晚於開始）時回傳 null
({DateTime start, DateTime end})? timeOffRange(
  TimeOffDraft draft,
  String timezone,
  DateTime now,
) {
  DateTime at(DateTime date, int minutes) => shopDayStart(
    date,
    timezone,
  ).add(Duration(minutes: minutes));

  final DateTime start;
  final DateTime end;
  if (draft.allDay) {
    start = shopDayStart(draft.startDate, timezone);
    end = at(draft.endDate, minutesPerDay);
  } else {
    start = at(draft.startDate, draft.startMinutes);
    end = at(draft.startDate, draft.endMinutes);
  }
  final clamped = start.isBefore(now) ? now.toUtc() : start;
  if (!end.isAfter(clamped)) return null;
  return (start: clamped, end: end);
}

/// 請假期間的顯示（docs/09 §3.8）：
/// 整天 `M/d（E）` 或 `M/d（E）～M/d（E）`；同一天的部分時段 `M/d（E）HH:mm～HH:mm`
/// （到午夜為止顯示 24:00）；
/// 其他 `M/d（E）HH:mm～M/d（E）HH:mm`
String timeOffRangeText(
  DateTime start,
  DateTime end,
  String timezone,
  AppLocalizations l10n,
) {
  final s = inShopTime(start, timezone);
  final e = inShopTime(end, timezone);
  final startsAtMidnight = s.hour == 0 && s.minute == 0;
  final endsAtMidnight = e.hour == 0 && e.minute == 0;
  if (startsAtMidnight && endsAtMidnight) {
    final lastDay = dateOnly(e).subtract(const Duration(days: 1));
    final first = dateWithWeekday(s, l10n);
    return dateOnly(s) == lastDay
        ? first
        : '$first～${dateWithWeekday(lastDay, l10n)}';
  }
  if (dateOnly(s) == dateOnly(e)) {
    return '${dateTimeText(s, l10n)}～${hm(e)}';
  }
  // 例：今天整天（從現在開始）→ 11/12（四）09:00～24:00
  if (endsAtMidnight &&
      dateOnly(e).subtract(const Duration(days: 1)) == dateOnly(s)) {
    return '${dateTimeText(s, l10n)}～24:00';
  }
  return '${dateTimeText(s, l10n)}～${dateTimeText(e, l10n)}';
}
