import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/core/api/api_exception.dart';
import 'package:broke_travelers/core/api/npt_instant.dart';

void main() {
  group('parseNptMonthInstant', () {
    test('maps UTC instant at NPT midnight to correct 1st of month', () {
      // 2026-10-31 18:15:00 UTC + 5h45m = 2026-11-01 00:00:00 NPT
      final result = parseNptMonthInstant('2026-10-31T18:15:00.000Z');
      expect(result, equals(DateTime(2026, 11, 1)));
    });

    test('maps instant 1 second before NPT midnight to previous month', () {
      // 2026-10-31 18:14:59 UTC + 5h45m = 2026-10-31 23:59:59 NPT
      final result = parseNptMonthInstant('2026-10-31T18:14:59.000Z');
      expect(result, equals(DateTime(2026, 10, 1)));
    });

    test('is timezone-independent under simulated timezone offsets', () {
      // Simulated offset +05:45 (Nepal)
      final nepal = parseNptMonthInstant('2026-11-01T00:00:00.000+05:45');
      expect(nepal, equals(DateTime(2026, 11, 1)));

      // Simulated offset -08:00 (US Pacific: 10:15 -08:00 is 18:15 UTC -> midnight NPT Nov 1)
      final usPacific = parseNptMonthInstant('2026-10-31T10:15:00.000-08:00');
      expect(usPacific, equals(DateTime(2026, 11, 1)));

      // Simulated offset +00:00 (UTC)
      final utc = parseNptMonthInstant('2026-10-31T18:15:00.000Z');
      expect(utc, equals(DateTime(2026, 11, 1)));
    });

    test('handles month-end boundary in NPT', () {
      // 2026-11-30 18:14:59.999Z -> 2026-11-30 23:59:59.999 NPT -> November
      expect(
        parseNptMonthInstant('2026-11-30T18:14:59.999Z'),
        equals(DateTime(2026, 11, 1)),
      );
      // 2026-11-30 18:15:00.000Z -> 2026-12-01 00:00:00 NPT -> December
      expect(
        parseNptMonthInstant('2026-11-30T18:15:00.000Z'),
        equals(DateTime(2026, 12, 1)),
      );
    });

    test('throws ApiException(invalid_response) on malformed string', () {
      expect(
        () => parseNptMonthInstant('not-a-date'),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'invalid_response'),
        ),
      );
    });
  });

  group('parseNptDateInstant', () {
    test('maps UTC instant to correct NPT calendar day', () {
      // 2026-11-14 20:00:00 UTC + 5h45m = 2026-11-15 01:45:00 NPT
      final result = parseNptDateInstant('2026-11-14T20:00:00.000Z');
      expect(result, equals(DateTime(2026, 11, 15)));
    });

    test('respects day boundary at 18:15 UTC', () {
      // 18:14:59 UTC = 23:59:59 NPT -> day 14
      expect(
        parseNptDateInstant('2026-11-14T18:14:59.000Z'),
        equals(DateTime(2026, 11, 14)),
      );
      // 18:15:00 UTC = 00:00:00 NPT -> day 15
      expect(
        parseNptDateInstant('2026-11-14T18:15:00.000Z'),
        equals(DateTime(2026, 11, 15)),
      );
    });

    test('throws ApiException(invalid_response) on malformed string', () {
      expect(
        () => parseNptDateInstant('invalid'),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'invalid_response'),
        ),
      );
    });
  });

  group('parseUtcInstant', () {
    test('parses ISO instant into UTC DateTime', () {
      final result = parseUtcInstant('2026-11-15T10:30:00.000Z');
      expect(result.isUtc, isTrue);
      expect(result.year, equals(2026));
      expect(result.month, equals(11));
      expect(result.day, equals(15));
      expect(result.hour, equals(10));
      expect(result.minute, equals(30));
    });

    test('throws ApiException(invalid_response) on malformed string', () {
      expect(
        () => parseUtcInstant('invalid'),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'invalid_response'),
        ),
      );
    });
  });

  group('serializeOccurredAt', () {
    test('serializes local date picker date to UTC midnight ISO string', () {
      final localDate = DateTime(2026, 11, 15, 14, 30, 45);
      final serialized = serializeOccurredAt(localDate);
      expect(serialized, equals('2026-11-15T00:00:00.000Z'));
    });

    test(
      'is timezone-independent for different local date representations',
      () {
        final date1 = DateTime(2026, 3, 1);
        final date2 = DateTime.utc(2026, 3, 1, 23, 59);
        expect(serializeOccurredAt(date1), equals('2026-03-01T00:00:00.000Z'));
        expect(serializeOccurredAt(date2), equals('2026-03-01T00:00:00.000Z'));
      },
    );
  });
}
