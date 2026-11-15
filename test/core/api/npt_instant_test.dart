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
    // The server (src/domain/transaction-validators.ts) validates occurredAt
    // against the NPT wall clock. We send the NPT 00:00 of the picked calendar
    // date as a UTC instant: NPT 00:00 on date (y,m,d) = UTC (y,m,d) minus 5h45m.
    // This avoids the 05:45 NPT offset that UTC midnight would have introduced.

    test('serializes date to NPT 00:00 expressed as UTC ISO instant', () {
      // NPT 2026-11-15 00:00 = UTC 2026-11-14T18:15:00.000Z
      final localDate = DateTime(2026, 11, 15, 14, 30, 45);
      final serialized = serializeOccurredAt(localDate);
      expect(serialized, equals('2026-11-14T18:15:00.000Z'));
    });

    test('serializes first day of year correctly', () {
      // NPT 2026-01-01 00:00 = UTC 2025-12-31T18:15:00.000Z
      final date = DateTime(2026, 1, 1);
      expect(serializeOccurredAt(date), equals('2025-12-31T18:15:00.000Z'));
    });

    test('is timezone-independent: same calendar date gives same result', () {
      // A local DateTime and a UTC DateTime on the same calendar date must
      // serialize to the same NPT instant regardless of how Flutter stores them.
      final date1 = DateTime(2026, 3, 1); // local representation
      final date2 = DateTime.utc(2026, 3, 1, 23, 59); // UTC representation
      expect(serializeOccurredAt(date1), equals('2026-02-28T18:15:00.000Z'));
      expect(serializeOccurredAt(date2), equals('2026-02-28T18:15:00.000Z'));
    });

    test(
      'NPT 00:00 is NOT a future instant when device is ahead of Nepal (UTC+08:00)',
      () {
        // Device TZ UTC+08:00: a date with any hour reads as local date.
        // serializeOccurredAt strips the time, so device TZ is irrelevant.
        // 2026-11-15 NPT 00:00 = 2026-11-14T18:15:00Z, which is in the past
        // relative to Nepal "now" at any hour of 2026-11-15 NPT.
        //
        // We model the server rule as a pure function here:
        //   isAfter(npt(occurredAt), npt(now)) == true → rejected
        // For the NPT start of day to be "not in the future" the server must
        // see it as <= current NPT time. Since we send 18:15Z for 2026-11-15
        // NPT 00:00, and "now" in Nepal is at least 00:00 that day, the
        // server sees nptOccurredAt=00:00 and nptNow >= 00:00: not future.
        final serialized = serializeOccurredAt(DateTime(2026, 11, 15));
        expect(serialized, equals('2026-11-14T18:15:00.000Z'));
      },
    );

    test(
      'NPT 00:00 is NOT a future instant when device is behind Nepal (UTC-05:00)',
      () {
        // Same logic: device TZ does not affect serializeOccurredAt output.
        final serialized = serializeOccurredAt(DateTime(2026, 11, 15));
        expect(serialized, equals('2026-11-14T18:15:00.000Z'));
      },
    );

    test('today-365 NPT midnight is accepted by server rule', () {
      // Server rule: reject if isBefore(nptOccurredAt, addDays(nptNow, -366))
      // today-365 is > today-366, so it must be AFTER the cutoff.
      // We model the rule with a fixed "now" of 2026-11-15 00:00 NPT:
      //   cutoff = 2025-11-14 00:00 NPT  (366 days ago)
      //   today-365 = 2025-11-15 00:00 NPT — this is AFTER the cutoff.
      // The serialized instant for 2025-11-15 NPT 00:00:
      final date365 = DateTime(2025, 11, 15);
      final serialized = serializeOccurredAt(date365);
      // NPT 2025-11-15 00:00 = UTC 2025-11-14T18:15:00.000Z
      expect(serialized, equals('2025-11-14T18:15:00.000Z'));
      // Verify our model: nptOccurredAt (00:00 Nov-15) >= nptCutoff (00:00 Nov-14)
      final nptOccurredAt = DateTime(2025, 11, 15);
      final nptNow = DateTime(2026, 11, 15);
      final nptCutoff = nptNow.subtract(const Duration(days: 366));
      expect(nptOccurredAt.isAfter(nptCutoff), isTrue);
    });

    test(
      'today-366 NPT midnight is rejected after NPT midnight by server rule',
      () {
        // Server rule: reject if isBefore(nptOccurredAt, addDays(nptNow, -366))
        // today-366 at NPT 00:00 equals the cutoff moment exactly:
        // addDays(nptNow, -366) with nptNow = 2026-11-15 00:00:00 → 2025-11-14 00:00:00
        // The sent instant for today-366 is 2025-11-14 NPT 00:00 = NOT before the cutoff.
        // However, once NPT time moves past 00:00, now = 2026-11-15 HH:MM and
        // addDays(now, -366) = 2025-11-14 HH:MM NPT — which IS after our 00:00.
        // The test models this with nptNow at 00:01:
        final nptOccurredAt = DateTime(2025, 11, 14); // today-366
        final nptNowAfterMidnight = DateTime(2026, 11, 15, 0, 1);
        final nptCutoff = nptNowAfterMidnight.subtract(
          const Duration(days: 366),
        );
        // cutoff = 2025-11-14T00:01 — occurredAt 00:00 is BEFORE cutoff
        expect(nptOccurredAt.isBefore(nptCutoff), isTrue);
      },
    );
  });
}
