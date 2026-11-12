import '../../l10n/app_localizations.dart';

/// 分鐘數 → 「30 分鐘」「1 小時」「1 小時 30 分鐘」
String durationText(int minutes, AppLocalizations l10n) {
  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  if (hours == 0) return l10n.durationMinutes(rest);
  if (rest == 0) return l10n.durationHours(hours);
  return l10n.durationHoursMinutes(hours, rest);
}
