import '../../../../core/format/date_text.dart';
import '../../../../core/format/duration_text.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/business_hours.dart' show formatMinutes, parseMinutes;
import '../../domain/rule_examples.dart';
import '../../domain/shop_settings.dart';

/// M08 各設定目前值的顯示文字與即時範例（docs/09 §3.1）。
/// [now] 為店家時區的目前時間，可注入以便測試。
class RuleText {
  const RuleText(this.l10n, this.now);

  final AppLocalizations l10n;
  final DateTime now;

  // ── 目前值 ────────────────────────────────────────────────
  String window(int months) => l10n.ruleMonths(months);

  String buffer(int minutes) => l10n.durationMinutes(minutes);

  String leadTime(ShopSettings s) => switch (s.leadTimeMode) {
    LeadTimeMode.minutesBefore =>
      s.leadTimeMinutes == 0
          ? l10n.noLimit
          : l10n.ruleLeadBefore(durationText(s.leadTimeMinutes, l10n)),
    LeadTimeMode.previousDayAt => l10n.ruleLeadPrevDay(
      formatMinutes(parseMinutes(s.leadTimePrevDayAt)),
    ),
  };

  String confirmTimeout(int hours) => l10n.ruleHours(hours);

  String dailyLimit(int? limit) =>
      limit == null ? l10n.noLimit : l10n.ruleTimes(limit);

  // ── 即時範例 ──────────────────────────────────────────────
  String windowExample(int months) {
    final today = DateTime(now.year, now.month, now.day);
    return l10n.ruleWindowExample(
      dateWithWeekday(today, l10n),
      dateWithWeekday(RuleExamples.windowEnd(today, months), l10n),
    );
  }

  String bufferExample(int minutes) => l10n.ruleBufferExample(
    formatMinutes(RuleExamples.nextSlotAfterBuffer(minutes)),
  );

  /// 例：11/14（五）10:00 的時段，客人最晚要在 11/14 08:00 前預約
  /// 例：11/14（五）10:00 的時段，客人最晚要在 11/13（四）21:00 前預約
  String leadTimeExample(ShopSettings s) {
    final slot = RuleExamples.sampleSlot(now);
    final deadline = RuleExamples.leadTimeDeadline(s, slot);
    if (deadline == null) return l10n.ruleLeadNoLimitExample;
    final sameDay = RuleExamples.dayOffset(deadline, slot) == 0;
    final deadlineText = sameDay
        ? '${deadline.month}/${deadline.day} ${hm(deadline)}'
        : dateTimeText(deadline, l10n);
    return l10n.ruleLeadExample(dateTimeText(slot, l10n), deadlineText);
  }

  /// 例：客人 14:00 下單，你需在隔天 02:00 前確認；…
  String confirmTimeoutExample(int hours) {
    final orderedAt = DateTime(now.year, now.month, now.day, 14);
    final deadline = RuleExamples.confirmDeadline(hours, orderedAt);
    final day = switch (RuleExamples.dayOffset(orderedAt, deadline)) {
      0 => l10n.dayToday,
      1 => l10n.dayTomorrow,
      _ => l10n.dayAfterTomorrow,
    };
    return l10n.ruleConfirmExample(hm(orderedAt), '$day ${hm(deadline)}');
  }

  String get dailyLimitExample => l10n.ruleDailyLimitExample;
}
