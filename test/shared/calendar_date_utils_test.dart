import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/shared/utils/calendar_date_utils.dart';

void main() {
  group('CalendarDateUtils.daysBetween', () {
    test('same day yields 0 regardless of time of day', () {
      final morning = DateTime(2026, 11, 5, 8, 30);
      final evening = DateTime(2026, 11, 5, 22, 15);

      expect(CalendarDateUtils.daysBetween(morning, evening), equals(0));
      expect(CalendarDateUtils.daysBetween(evening, morning), equals(0));
      expect(CalendarDateUtils.daysBetween(morning, morning), equals(0));
    });

    test('+3 days difference', () {
      final from = DateTime(2026, 11, 2, 23, 59);
      final to = DateTime(2026, 11, 5, 0, 1);

      expect(CalendarDateUtils.daysBetween(from, to), equals(3));
    });

    test('-2 days difference (overdue)', () {
      final from = DateTime(2026, 11, 7, 1, 0);
      final to = DateTime(2026, 11, 5, 23, 0);

      expect(CalendarDateUtils.daysBetween(from, to), equals(-2));
    });

    test('month boundary calculation across months and leap days', () {
      final oct31 = DateTime(2026, 10, 31, 23, 0);
      final nov1 = DateTime(2026, 11, 1, 1, 0);
      expect(CalendarDateUtils.daysBetween(oct31, nov1), equals(1));

      final feb28 = DateTime(2028, 2, 28, 12, 0); // Leap year 2028
      final mar1 = DateTime(2028, 3, 1, 12, 0);
      expect(
        CalendarDateUtils.daysBetween(feb28, mar1),
        equals(2),
      ); // feb 29 + mar 1

      final yearEnd = DateTime(2026, 12, 31, 23, 59);
      final newYear = DateTime(2027, 1, 1, 0, 1);
      expect(CalendarDateUtils.daysBetween(yearEnd, newYear), equals(1));
    });

    test('pair of local times near midnight', () {
      // 1 minute before midnight to 1 minute after midnight
      final beforeMidnight = DateTime(2026, 11, 5, 23, 59);
      final afterMidnight = DateTime(2026, 11, 6, 0, 1);
      expect(
        CalendarDateUtils.daysBetween(beforeMidnight, afterMidnight),
        equals(1),
      );

      // Same calendar day: 00:00:01 vs 23:59:59
      final earlyMorning = DateTime(2026, 11, 5, 0, 0, 1);
      final lateNight = DateTime(2026, 11, 5, 23, 59, 59);
      expect(CalendarDateUtils.daysBetween(earlyMorning, lateNight), equals(0));
    });
  });

  group('CalendarDateUtils.relativeDueLabel', () {
    test('0 days yields "Due today"', () {
      expect(CalendarDateUtils.relativeDueLabel(0), equals('Due today'));
    });

    test('1 day yields "Due in 1 day" (singular)', () {
      expect(CalendarDateUtils.relativeDueLabel(1), equals('Due in 1 day'));
    });

    test('multiple days future yields "Due in N days" (plural)', () {
      expect(CalendarDateUtils.relativeDueLabel(3), equals('Due in 3 days'));
      expect(CalendarDateUtils.relativeDueLabel(10), equals('Due in 10 days'));
    });

    test('-1 day yields "1 day overdue" (singular)', () {
      expect(CalendarDateUtils.relativeDueLabel(-1), equals('1 day overdue'));
    });

    test('multiple days past yields "N days overdue" (plural)', () {
      expect(CalendarDateUtils.relativeDueLabel(-2), equals('2 days overdue'));
      expect(CalendarDateUtils.relativeDueLabel(-5), equals('5 days overdue'));
    });
  });
}
