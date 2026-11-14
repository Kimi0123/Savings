import '../../shared/enums/payment_status.dart';
import 'mock_ledger_data.dart';

/// Returns an entry's signed paisa, accounting for outflows and reversals.
int signedPaisa(MockLedgerEntry entry) =>
    entry.magnitudePaisa *
    (entry.kind.isOutflow ? -1 : 1) *
    (entry.reversesEntryId != null ? -1 : 1);

/// Computes the verified ledger balance in integer paisa.
///
/// Only entries with [PaymentStatus.verified] are included. Inflows (contributions,
/// interest) add to the balance; outflows (expenses, withdrawals) subtract from it;
/// reversals flip the original sign via [signedPaisa]. Unverified and rejected
/// entries are strictly ignored.
///
/// If [asOf] is provided, only entries whose [MockLedgerEntry.occurredAt] falls
/// on or before the inclusive end of that calendar day (`23:59:59.999999`) are
/// included. Entries occurring on subsequent calendar days are excluded.
///
/// If the resulting balance is negative, it is returned as-is without clamping
/// (posting guards that prevent negative balances operate separately).
int verifiedBalancePaisa(Iterable<MockLedgerEntry> entries, {DateTime? asOf}) {
  final cutoff = asOf == null
      ? null
      : DateTime(asOf.year, asOf.month, asOf.day, 23, 59, 59, 999, 999);
  var total = 0;
  for (final entry in entries) {
    if (entry.status != PaymentStatus.verified) continue;
    if (cutoff != null && entry.occurredAt.isAfter(cutoff)) continue;
    total += signedPaisa(entry);
  }
  return total;
}
