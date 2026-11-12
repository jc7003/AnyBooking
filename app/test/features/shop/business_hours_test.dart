import 'package:anybooking/features/shop/domain/business_hours.dart';
import 'package:flutter_test/flutter_test.dart';

HourRange r(String open, String close) => HourRange.parse(open, close);

void main() {
  group('HourRange', () {
    test('parses database time strings', () {
      expect(
        r('10:00:00', '19:30:00'),
        const HourRange(open: 600, close: 1170),
      );
      expect(r('13:00', '24:00:00').close, minutesPerDay);
    });

    test('must be on :00 or :30 and close after open', () {
      expect(r('10:00', '12:00').isValid, isTrue);
      expect(r('10:00', '24:00').isValid, isTrue);
      expect(r('10:15', '12:00').isValid, isFalse);
      expect(r('12:00', '12:00').isValid, isFalse);
      expect(r('13:00', '12:00').isValid, isFalse);
    });

    test('ranges are half-open: touching ranges do not overlap', () {
      expect(r('10:00', '12:00').overlaps(r('12:00', '14:00')), isFalse);
      expect(r('10:00', '12:30').overlaps(r('12:00', '14:00')), isTrue);
      expect(r('10:00', '18:00').overlaps(r('12:00', '13:00')), isTrue);
    });

    test('formatMinutes pads hours and minutes', () {
      expect(formatMinutes(0), '00:00');
      expect(formatMinutes(570), '09:30');
      expect(formatMinutes(minutesPerDay), '24:00');
    });

    test('time options run from 00:00 to 24:00 every 30 minutes', () {
      expect(timeOptions.first, 0);
      expect(timeOptions.last, minutesPerDay);
      expect(timeOptions, hasLength(49));
    });
  });

  group('WeekHours', () {
    test('keeps each day sorted by open time', () {
      final week = const WeekHours().withDay(2, [
        r('13:00', '19:00'),
        r('10:00', '12:00'),
      ]);
      expect(week.of(2).map((x) => x.open), [600, 780]);
      expect(week.of(3), isEmpty);
      expect(week.rangeCount, 2);
    });

    test('detects overlapping ranges on a day', () {
      final week = const WeekHours()
          .withDay(1, [r('10:00', '14:00'), r('13:00', '18:00')])
          .withDay(2, [r('10:00', '12:00'), r('12:00', '18:00')]);
      expect(week.issueOf(1), DayHoursIssue.overlap);
      expect(week.issueOf(2), isNull);
      expect(week.isValid, isFalse);
    });

    test('reports invalid ranges before overlaps', () {
      final week = const WeekHours().withDay(1, [r('12:00', '10:00')]);
      expect(week.issueOf(1), DayHoursIssue.invalidRange);
    });

    test('copyDay overwrites targets and skips the source', () {
      final week = const WeekHours()
          .withDay(1, [r('10:00', '12:00'), r('13:00', '19:00')])
          .withDay(3, [r('08:00', '09:00')])
          .copyDay(1, [1, 3, 5]);
      expect(week.of(3), week.of(1));
      expect(week.of(5), week.of(1));
      expect(week.of(1), hasLength(2));
      expect(week.rangeCount, 6);
    });

    test('suggestNext defaults to 10:00–19:00, then appends 1 hour', () {
      var week = const WeekHours();
      expect(week.suggestNext(1), r('10:00', '19:00'));
      week = week.withDay(1, [r('10:00', '12:00')]);
      expect(week.suggestNext(1), r('12:00', '13:00'));
      week = week.withDay(1, [r('10:00', '23:30')]);
      expect(week.suggestNext(1), isNull);
    });
  });
}
