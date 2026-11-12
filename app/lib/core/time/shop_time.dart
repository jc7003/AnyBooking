import 'package:timezone/data/latest_10y.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

var _initialized = false;

/// 店家時區（例如 `Asia/Taipei`）。第一次使用時載入時區資料庫。
tz.Location shopLocation(String timezone) {
  if (!_initialized) {
    tzdata.initializeTimeZones();
    _initialized = true;
  }
  return tz.getLocation(timezone);
}

/// 把某個時間點轉成店家時區的時間（CLAUDE.md：時間顯示一律轉成店家時區）。
/// 回傳值的 year／month／day／hour／weekday 都是店家當地的值。
DateTime inShopTime(DateTime instant, String timezone) =>
    tz.TZDateTime.from(instant, shopLocation(timezone));

/// 店家時區的「今天」（只有日期，時間為 00:00）
DateTime shopToday(DateTime now, String timezone) =>
    dateOnly(inShopTime(now, timezone));

/// 只保留年月日（月曆與日期參數用）
DateTime dateOnly(DateTime t) => DateTime(t.year, t.month, t.day);

/// RPC 的日期參數 "yyyy-MM-dd"
String dateParam(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

/// 店家時區某天 00:00 的時間點，以 UTC 表示（查詢「某天的預約」用）
DateTime shopDayStart(DateTime date, String timezone) =>
    DateTime.fromMillisecondsSinceEpoch(
      tz.TZDateTime(
        shopLocation(timezone),
        date.year,
        date.month,
        date.day,
      ).millisecondsSinceEpoch,
      isUtc: true,
    );
