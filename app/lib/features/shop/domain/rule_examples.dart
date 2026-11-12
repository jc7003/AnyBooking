import 'shop_settings.dart';

/// M08 預約規則「即時範例」的計算（docs/09 §3.1）。
///
/// 全部以店家時區的「牆上時間」計算（DateTime 不帶時區），
/// 以 [now] 注入目前時間，方便測試。文字組合在 UI 層（rule_example_text.dart）。
abstract final class RuleExamples {
  /// 範例時段：明天 10:00
  static DateTime sampleSlot(DateTime now) =>
      DateTime(now.year, now.month, now.day + 1, 10);

  /// 最晚下單的截止時間；「開始前 0 分鐘（不限制）」回傳 null
  static DateTime? leadTimeDeadline(ShopSettings settings, DateTime slot) {
    switch (settings.leadTimeMode) {
      case LeadTimeMode.minutesBefore:
        if (settings.leadTimeMinutes == 0) return null;
        return slot.subtract(Duration(minutes: settings.leadTimeMinutes));
      case LeadTimeMode.previousDayAt:
        final parts = settings.leadTimePrevDayAt.split(':');
        return DateTime(
          slot.year,
          slot.month,
          slot.day - 1,
          int.parse(parts[0]),
          int.parse(parts[1]),
        );
    }
  }

  /// 確認期限範例：客人在 [orderedAt] 下單，期限 = 下單時間 + N 小時
  /// （若預約開始時間更早，則以開始時間為準；範例文字另外說明）
  static DateTime confirmDeadline(int timeoutHours, DateTime orderedAt) =>
      orderedAt.add(Duration(hours: timeoutHours));

  /// 下單時間與期限相差幾天（0 = 當天、1 = 隔天、2 = 後天）
  static int dayOffset(DateTime from, DateTime to) => DateTime(
    to.year,
    to.month,
    to.day,
  ).difference(DateTime(from.year, from.month, from.day)).inDays;

  /// 緩衝範例：30 分鐘的服務 10:00 開始，下一個可預約時間 =
  /// 結束（10:30）+ 緩衝，向上對齊整點或半點（docs/05 的 ceil_to_30min）。
  /// 回傳當天 0 點起的分鐘數。
  static int nextSlotAfterBuffer(int bufferMinutes) {
    const start = 10 * 60;
    const duration = 30;
    final end = start + duration + bufferMinutes;
    return (end + 29) ~/ 30 * 30;
  }

  /// 可預約範圍：今天 + N 個月。月底對齊與 PostgreSQL 相同
  /// （1/31 + 1 個月 = 2/28 或 2/29），不會跑到下個月。
  static DateTime windowEnd(DateTime today, int months) {
    final monthIndex = today.month - 1 + months;
    final year = today.year + monthIndex ~/ 12;
    final month = monthIndex % 12 + 1;
    final lastDay = DateTime(year, month + 1, 0).day;
    final day = today.day > lastDay ? lastDay : today.day;
    return DateTime(year, month, day);
  }
}
