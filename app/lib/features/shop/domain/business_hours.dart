import 'package:freezed_annotation/freezed_annotation.dart';

part 'business_hours.freezed.dart';

/// 一個營業時段 [open, close)，以「當天 0 點起的分鐘數」表示（docs/03 §3）。
@freezed
abstract class HourRange with _$HourRange {
  const HourRange._();

  const factory HourRange({required int open, required int close}) = _HourRange;

  /// 由資料庫的 time 字串（"10:00" 或 "10:00:00"）建立
  factory HourRange.parse(String open, String close) =>
      HourRange(open: parseMinutes(open), close: parseMinutes(close));

  /// 開始與結束都在 :00／:30，且結束晚於開始
  bool get isValid =>
      open % 30 == 0 &&
      close % 30 == 0 &&
      open >= 0 &&
      close <= minutesPerDay &&
      close > open;

  /// 左閉右開：[10:00, 12:00) 與 [12:00, 14:00) 不重疊
  bool overlaps(HourRange other) => open < other.close && other.open < close;
}

const minutesPerDay = 24 * 60;

/// 時間選單：00:00、00:30 … 24:00（24:00 只用於結束時間）
final timeOptions = List<int>.unmodifiable([
  for (var m = 0; m <= minutesPerDay; m += 30) m,
]);

int parseMinutes(String text) {
  final parts = text.split(':');
  return int.parse(parts[0]) * 60 + int.parse(parts[1]);
}

/// 分鐘數 → "HH:mm"
String formatMinutes(int minutes) {
  final h = (minutes ~/ 60).toString().padLeft(2, '0');
  final m = (minutes % 60).toString().padLeft(2, '0');
  return '$h:$m';
}

/// 星期（ISO：1=週一 … 7=週日）
const weekdays = [1, 2, 3, 4, 5, 6, 7];

/// 某一天的問題
enum DayHoursIssue { invalidRange, overlap }

/// 整週的營業時段。每天的時段依開始時間排序。
@freezed
abstract class WeekHours with _$WeekHours {
  const WeekHours._();

  const factory WeekHours({
    @Default(<int, List<HourRange>>{}) Map<int, List<HourRange>> days,
  }) = _WeekHours;

  List<HourRange> of(int weekday) => days[weekday] ?? const [];

  WeekHours withDay(int weekday, List<HourRange> ranges) {
    final sorted = [...ranges]..sort((a, b) => a.open.compareTo(b.open));
    return WeekHours(days: {...days, weekday: List.unmodifiable(sorted)});
  }

  /// 「套用到其他天」：把 [from] 的時段覆蓋到 [targets]
  WeekHours copyDay(int from, Iterable<int> targets) {
    var result = this;
    for (final target in targets) {
      if (target != from) result = result.withDay(target, of(from));
    }
    return result;
  }

  /// 該天的問題；沒有問題回傳 null
  DayHoursIssue? issueOf(int weekday) {
    final ranges = of(weekday);
    if (ranges.any((r) => !r.isValid)) return DayHoursIssue.invalidRange;
    for (var i = 0; i < ranges.length; i++) {
      for (var j = i + 1; j < ranges.length; j++) {
        if (ranges[i].overlaps(ranges[j])) return DayHoursIssue.overlap;
      }
    }
    return null;
  }

  bool get isValid => weekdays.every((d) => issueOf(d) == null);

  int get rangeCount => days.values.fold(0, (sum, r) => sum + r.length);

  /// 新增時段的預設值：當天沒有時段 → 10:00–19:00；
  /// 否則接在最後一段之後 1 小時（超過 24:00 時回傳 null，不新增）
  HourRange? suggestNext(int weekday) {
    final ranges = of(weekday);
    if (ranges.isEmpty) return const HourRange(open: 600, close: 1140);
    final lastClose = ranges.last.close;
    if (lastClose + 60 > minutesPerDay) return null;
    return HourRange(open: lastClose, close: lastClose + 60);
  }
}
