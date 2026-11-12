import 'package:anybooking/features/shop/domain/rule_examples.dart';
import 'package:anybooking/features/shop/domain/shop_settings.dart';
import 'package:anybooking/features/shop/ui/rules/rule_text.dart';
import 'package:anybooking/l10n/app_localizations_zh.dart';
import 'package:flutter_test/flutter_test.dart';

ShopSettings settings({
  LeadTimeMode mode = LeadTimeMode.minutesBefore,
  int leadMinutes = 120,
  String prevDayAt = '21:00:00',
}) => ShopSettings(
  shopId: 's',
  bookingWindowMonths: 3,
  bufferMinutes: 10,
  leadTimeMode: mode,
  leadTimeMinutes: leadMinutes,
  leadTimePrevDayAt: prevDayAt,
  confirmTimeoutHours: 12,
  dailyLimitPerCustomer: 1,
);

void main() {
  // 2025/11/13（四）；範例時段為隔天 11/14（五）10:00，與 docs/09 §3.1 的範例一致
  final now = DateTime(2025, 11, 13, 9, 30);
  final text = RuleText(AppLocalizationsZh(), now);

  group('lead time (最晚下單)', () {
    test('minutes before: deadline on the same day', () {
      expect(
        text.leadTimeExample(settings()),
        '例：11/14（五）10:00 的時段，客人最晚要在 11/14 08:00 前預約',
      );
    });

    test('minutes before: 24 hours crosses to the previous day', () {
      expect(
        text.leadTimeExample(settings(leadMinutes: 1440)),
        '例：11/14（五）10:00 的時段，客人最晚要在 11/13（四）10:00 前預約',
      );
    });

    test('previous day at 21:00', () {
      expect(
        text.leadTimeExample(settings(mode: LeadTimeMode.previousDayAt)),
        '例：11/14（五）10:00 的時段，客人最晚要在 11/13（四）21:00 前預約',
      );
    });

    test('0 minutes means no limit', () {
      final s = settings(leadMinutes: 0);
      expect(
        RuleExamples.leadTimeDeadline(s, DateTime(2025, 11, 14, 10)),
        isNull,
      );
      expect(text.leadTimeExample(s), '例：客人可以預約到時段開始前');
      expect(text.leadTime(s), '不限制');
    });

    test('current value labels', () {
      expect(text.leadTime(settings()), '開始前 2 小時');
      expect(text.leadTime(settings(leadMinutes: 30)), '開始前 30 分鐘');
      expect(
        text.leadTime(settings(mode: LeadTimeMode.previousDayAt)),
        '前一天 21:00',
      );
    });

    test('sample slot crosses month end', () {
      expect(
        RuleExamples.sampleSlot(DateTime(2025, 11, 30, 23)),
        DateTime(2025, 12, 1, 10),
      );
    });
  });

  group('confirm timeout (確認期限)', () {
    test('12 hours: next day 02:00 (docs example)', () {
      expect(
        text.confirmTimeoutExample(12),
        '例：客人 14:00 下單，你需在隔天 02:00 前確認；若預約時間更早，則需在預約開始前確認',
      );
    });

    test('1 hour stays on the same day', () {
      expect(text.confirmTimeoutExample(1), contains('你需在當天 15:00 前確認'));
    });

    test('24 and 48 hours', () {
      expect(text.confirmTimeoutExample(24), contains('你需在隔天 14:00 前確認'));
      expect(text.confirmTimeoutExample(48), contains('你需在後天 14:00 前確認'));
    });
  });

  group('buffer (時段間緩衝)', () {
    test('rounds up to the next :00 or :30 after the buffer', () {
      expect(RuleExamples.nextSlotAfterBuffer(0), 10 * 60 + 30);
      expect(RuleExamples.nextSlotAfterBuffer(5), 11 * 60);
      expect(RuleExamples.nextSlotAfterBuffer(10), 11 * 60);
      expect(RuleExamples.nextSlotAfterBuffer(30), 11 * 60);
    });

    test('docs example: 10 minutes → 11:00', () {
      expect(
        text.bufferExample(10),
        '例：30 分鐘的服務 10:00 開始，下一個可預約時間為 11:00（緩衝結束後對齊整點或半點）',
      );
    });
  });

  group('booking window (可預約範圍)', () {
    test('adds months', () {
      expect(
        RuleExamples.windowEnd(DateTime(2025, 11, 13), 3),
        DateTime(2026, 2, 13),
      );
      expect(text.windowExample(3), '例：今天是 11/13（四），客人最遠可以預約到 2/13（五）');
    });

    test('clamps to the last day of shorter months like PostgreSQL', () {
      expect(
        RuleExamples.windowEnd(DateTime(2026, 1, 31), 1),
        DateTime(2026, 2, 28),
      );
      expect(
        RuleExamples.windowEnd(DateTime(2027, 11, 30), 3),
        DateTime(2028, 2, 29),
      );
    });
  });

  test('daily limit labels and fixed example', () {
    expect(text.dailyLimit(null), '不限制');
    expect(text.dailyLimit(3), '3 次');
    expect(text.dailyLimitExample, '以預約的服務日期計算，待確認與已確認都會計入');
  });
}
