import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/core/mock/mock_ledger_data.dart';
import 'package:broke_travelers/core/mock/obligation_status.dart';
import 'package:broke_travelers/shared/enums/activity_kind.dart';
import 'package:broke_travelers/shared/enums/payment_status.dart';

MockLedgerEntry _entry({
  required String id,
  required DateTime date,
  required PaymentStatus status,
  String memberId = 'm1',
  ActivityKind kind = ActivityKind.contribution,
  DateTime? periodMonth,
}) => MockLedgerEntry(
  id: id,
  kind: kind,
  title: id,
  occurredAt: date,
  magnitudePaisa: 70000,
  status: status,
  memberId: memberId,
  periodMonth: periodMonth,
);

void main() {
  group('deriveObligationStatus', () {
    final anchor = DateTime(2026, 11, 1);

    PaymentStatus derive(List<MockLedgerEntry> entries, {DateTime? period}) =>
        deriveObligationStatus(
          entries: entries,
          memberId: 'm1',
          periodStart: period ?? DateTime(2026, 11, 1),
          anchorPeriodStart: anchor,
        );

    test('returns verified, pending, and rejected entry statuses', () {
      expect(
        derive([
          _entry(
            id: 'verified',
            date: DateTime(2026, 11, 2),
            status: PaymentStatus.verified,
          ),
        ]),
        PaymentStatus.verified,
      );
      expect(
        derive([
          _entry(
            id: 'pending',
            date: DateTime(2026, 11, 2),
            status: PaymentStatus.pendingVerification,
          ),
        ]),
        PaymentStatus.pendingVerification,
      );
      expect(
        derive([
          _entry(
            id: 'rejected',
            date: DateTime(2026, 11, 2),
            status: PaymentStatus.rejected,
          ),
        ]),
        PaymentStatus.rejected,
      );
    });

    test('latest contribution entry in the month wins', () {
      expect(
        derive([
          _entry(
            id: 'later',
            date: DateTime(2026, 11, 20),
            status: PaymentStatus.pendingVerification,
          ),
          _entry(
            id: 'earlier',
            date: DateTime(2026, 11, 3),
            status: PaymentStatus.verified,
          ),
        ]),
        PaymentStatus.pendingVerification,
      );
    });

    test('later appended entry wins when occurrence times are equal', () {
      final submittedAt = DateTime(2026, 11, 8);
      expect(
        derive([
          _entry(
            id: 'rejected-at-same-time',
            date: submittedAt,
            status: PaymentStatus.rejected,
          ),
          _entry(
            id: 'pending-at-same-time',
            date: submittedAt,
            status: PaymentStatus.pendingVerification,
          ),
        ]),
        PaymentStatus.pendingVerification,
      );
    });

    test('uses the explicit period month rather than occurrence month', () {
      final catchUp = _entry(
        id: 'october-catch-up',
        date: DateTime(2026, 11, 8),
        periodMonth: DateTime(2026, 10, 1),
        status: PaymentStatus.verified,
      );
      expect(
        derive([catchUp], period: DateTime(2026, 10, 1)),
        PaymentStatus.verified,
      );
      expect(
        derive([catchUp], period: DateTime(2026, 11, 1)),
        PaymentStatus.notSubmitted,
      );
    });

    test('no entry is overdue in a past month and not submitted in anchor', () {
      expect(
        derive(const [], period: DateTime(2026, 10, 1)),
        PaymentStatus.overdue,
      );
      expect(derive(const []), PaymentStatus.notSubmitted);
    });

    test('ignores entries from other months, members, and activity kinds', () {
      expect(
        derive([
          _entry(
            id: 'prior-month',
            date: DateTime(2026, 10, 31),
            status: PaymentStatus.verified,
          ),
          _entry(
            id: 'next-month',
            date: DateTime(2026, 12, 1),
            status: PaymentStatus.verified,
          ),
          _entry(
            id: 'other-member',
            date: DateTime(2026, 11, 5),
            status: PaymentStatus.verified,
            memberId: 'm2',
          ),
          _entry(
            id: 'interest',
            date: DateTime(2026, 11, 6),
            status: PaymentStatus.verified,
            kind: ActivityKind.interest,
          ),
        ]),
        PaymentStatus.notSubmitted,
      );
    });

    test('handles the December to January boundary', () {
      expect(nextMonthStart(DateTime(2026, 12, 30)), DateTime(2027, 1, 1));
      expect(monthStart(DateTime(2027, 1, 31)), DateTime(2027, 1, 1));
      expect(
        derive([
          _entry(
            id: 'december-entry',
            date: DateTime(2026, 12, 31),
            status: PaymentStatus.verified,
          ),
        ], period: DateTime(2027, 1, 1)),
        PaymentStatus.notSubmitted,
      );
    });
  });
}
