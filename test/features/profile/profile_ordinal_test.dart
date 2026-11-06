import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/features/profile/presentation/widgets/profile_ordinal_formatter.dart';

void main() {
  group('formatDayOrdinal', () {
    test('formats first three single digits correctly', () {
      expect(formatDayOrdinal(1), equals('1st'));
      expect(formatDayOrdinal(2), equals('2nd'));
      expect(formatDayOrdinal(3), equals('3rd'));
    });

    test('formats standard digits with th', () {
      expect(formatDayOrdinal(4), equals('4th'));
      expect(formatDayOrdinal(5), equals('5th'));
      expect(formatDayOrdinal(9), equals('9th'));
      expect(formatDayOrdinal(10), equals('10th'));
    });

    test('formats teen exceptions with th', () {
      expect(formatDayOrdinal(11), equals('11th'));
      expect(formatDayOrdinal(12), equals('12th'));
      expect(formatDayOrdinal(13), equals('13th'));
      expect(formatDayOrdinal(14), equals('14th'));
    });

    test('formats 20s correctly with 1st, 2nd, 3rd', () {
      expect(formatDayOrdinal(20), equals('20th'));
      expect(formatDayOrdinal(21), equals('21st'));
      expect(formatDayOrdinal(22), equals('22nd'));
      expect(formatDayOrdinal(23), equals('23rd'));
      expect(formatDayOrdinal(24), equals('24th'));
    });

    test('formats 30 and 31 correctly', () {
      expect(formatDayOrdinal(30), equals('30th'));
      expect(formatDayOrdinal(31), equals('31st'));
    });
  });
}
