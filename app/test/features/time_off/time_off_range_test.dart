import 'package:anybooking/features/time_off/domain/time_off_range.dart';
import 'package:anybooking/l10n/app_localizations_zh.dart';
import 'package:flutter_test/flutter_test.dart';

const tz = 'Asia/Taipei';

/// 台北 11/12（四）09:00
final now = DateTime.utc(2026, 11, 12, 1);
final l10n = AppLocalizationsZh();

void main() {
  group('timeOffRange (docs/09 §3.8)', () {
    test('all day: start date 00:00 to the day after the end date', () {
      final r = timeOffRange(
        TimeOffDraft(
          allDay: true,
          startDate: DateTime(2026, 11, 13),
          endDate: DateTime(2026, 11, 14),
        ),
        tz,
        now,
      )!;
      expect(r.start, DateTime.utc(2026, 11, 12, 16));
      expect(r.end, DateTime.utc(2026, 11, 14, 16));
    });

    test('all day today starts now', () {
      final r = timeOffRange(
        TimeOffDraft(
          allDay: true,
          startDate: DateTime(2026, 11, 12),
          endDate: DateTime(2026, 11, 12),
        ),
        tz,
        now,
      )!;
      expect(r.start, now);
      expect(r.end, DateTime.utc(2026, 11, 12, 16));
    });

    test('part of a day uses the chosen times', () {
      final r = timeOffRange(
        TimeOffDraft(
          allDay: false,
          startDate: DateTime(2026, 11, 13),
          endDate: DateTime(2026, 11, 13),
          startMinutes: 12 * 60,
          endMinutes: 15 * 60,
        ),
        tz,
        now,
      )!;
      expect(r.start, DateTime.utc(2026, 11, 13, 4));
      expect(r.end, DateTime.utc(2026, 11, 13, 7));
    });

    test('invalid ranges return null', () {
      final base = TimeOffDraft(
        allDay: false,
        startDate: DateTime(2026, 11, 13),
        endDate: DateTime(2026, 11, 13),
        startMinutes: 15 * 60,
        endMinutes: 15 * 60,
      );
      expect(timeOffRange(base, tz, now), isNull);
      // 結束日早於開始日
      expect(
        timeOffRange(
          base.copyWith(allDay: true, endDate: DateTime(2026, 11, 12)),
          tz,
          now,
        ),
        isNull,
      );
      // 今天已經過去的時段
      expect(
        timeOffRange(
          base.copyWith(
            startDate: DateTime(2026, 11, 12),
            startMinutes: 6 * 60,
            endMinutes: 8 * 60,
          ),
          tz,
          now,
        ),
        isNull,
      );
    });
  });

  group('timeOffRangeText', () {
    test('one whole day', () {
      expect(
        timeOffRangeText(
          DateTime.utc(2026, 11, 12, 16),
          DateTime.utc(2026, 11, 13, 16),
          tz,
          l10n,
        ),
        '11/13（五）',
      );
    });

    test('several whole days', () {
      expect(
        timeOffRangeText(
          DateTime.utc(2026, 11, 12, 16),
          DateTime.utc(2026, 11, 14, 16),
          tz,
          l10n,
        ),
        '11/13（五）～11/14（六）',
      );
    });

    test('part of a day', () {
      expect(
        timeOffRangeText(
          DateTime.utc(2026, 11, 13, 4),
          DateTime.utc(2026, 11, 13, 7),
          tz,
          l10n,
        ),
        '11/13（五）12:00～15:00',
      );
    });

    test('starting now and ending at midnight', () {
      expect(
        timeOffRangeText(now, DateTime.utc(2026, 11, 12, 16), tz, l10n),
        '11/12（四）09:00～24:00',
      );
    });

    test('across days', () {
      expect(
        timeOffRangeText(
          DateTime.utc(2026, 11, 13, 4),
          DateTime.utc(2026, 11, 14, 4),
          tz,
          l10n,
        ),
        '11/13（五）12:00～11/14（六）12:00',
      );
    });
  });
}
