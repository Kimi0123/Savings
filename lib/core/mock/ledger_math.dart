import 'mock_ledger_data.dart';

/// Returns an entry's signed paisa, accounting for outflows and reversals.
int signedPaisa(MockLedgerEntry entry) =>
    entry.magnitudePaisa *
    (entry.kind.isOutflow ? -1 : 1) *
    (entry.reversesEntryId != null ? -1 : 1);
