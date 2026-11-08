import '../../shared/enums/activity_kind.dart';
import '../../shared/enums/payment_status.dart';
import 'month_math.dart';
import 'mock_ledger_data.dart';

export 'month_math.dart';

/// Derives a member's contribution status for the month containing
/// [periodStart].
///
/// The latest contribution entry in that month determines the status. Months
/// before [anchorPeriodStart] without an entry are overdue; the anchor month
/// and later months without an entry have not been submitted.
PaymentStatus deriveObligationStatus({
  required List<MockLedgerEntry> entries,
  required String memberId,
  required DateTime periodStart,
  required DateTime anchorPeriodStart,
}) {
  final start = monthStart(periodStart);
  final end = nextMonthStart(start);
  final matchingEntries =
      entries
          .where(
            (entry) =>
                entry.memberId == memberId &&
                entry.kind == ActivityKind.contribution &&
                !entry.effectivePeriodMonth.isBefore(start) &&
                entry.effectivePeriodMonth.isBefore(end),
          )
          .toList()
        ..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));

  if (matchingEntries.isNotEmpty) return matchingEntries.first.status;
  return start.isBefore(monthStart(anchorPeriodStart))
      ? PaymentStatus.overdue
      : PaymentStatus.notSubmitted;
}
