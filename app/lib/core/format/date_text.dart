import '../../l10n/app_localizations.dart';

/// 星期的單字（ISO：1=一 … 7=日）
String weekdayShort(int weekday, AppLocalizations l10n) => switch (weekday) {
  1 => l10n.weekdayShort1,
  2 => l10n.weekdayShort2,
  3 => l10n.weekdayShort3,
  4 => l10n.weekdayShort4,
  5 => l10n.weekdayShort5,
  6 => l10n.weekdayShort6,
  _ => l10n.weekdayShort7,
};

/// "HH:mm"
String hm(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

/// "M/d（E）"
String dateWithWeekday(DateTime t, AppLocalizations l10n) =>
    '${t.month}/${t.day}（${weekdayShort(t.weekday, l10n)}）';

/// 時間顯示的標準格式 "M/d（E）HH:mm"（CLAUDE.md）
String dateTimeText(DateTime t, AppLocalizations l10n) =>
    '${dateWithWeekday(t, l10n)}${hm(t)}';
