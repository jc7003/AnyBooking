import '../../../l10n/app_localizations.dart';
import '../domain/booking.dart';

/// 預約狀態的名稱
String bookingStatusLabel(BookingStatus status, AppLocalizations l10n) =>
    switch (status) {
      BookingStatus.pending => l10n.statusPending,
      BookingStatus.confirmed => l10n.statusConfirmed,
      BookingStatus.rejected => l10n.statusRejected,
      BookingStatus.expired => l10n.statusExpired,
      BookingStatus.cancelled => l10n.statusCancelled,
      BookingStatus.completed => l10n.statusCompleted,
      BookingStatus.noShow => l10n.statusNoShow,
    };

/// 剩餘時間「2 小時 15 分」「15 分」；不到 1 分鐘顯示「不到 1 分鐘」
String remainingText(Duration left, AppLocalizations l10n) {
  final minutes = left.inMinutes;
  if (minutes < 1) return l10n.remainingUnderMinute;
  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  if (hours == 0) return l10n.remainingMinutes(rest);
  return l10n.remainingHoursMinutes(hours, rest);
}
