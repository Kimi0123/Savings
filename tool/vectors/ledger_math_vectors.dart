import 'package:broke_travelers/core/mock/ledger_math.dart';
import 'package:broke_travelers/core/mock/mock_ledger_data.dart';
import 'package:broke_travelers/shared/enums/activity_kind.dart';
import 'package:broke_travelers/shared/enums/payment_status.dart';

import 'date_serialization.dart';

Map<String, dynamic> buildLedgerMathVectors() {
  final cases = <Map<String, dynamic>>[];

  // 1. signedPaisa for every ActivityKind, without and with reversesEntryId
  final kinds = [
    ActivityKind.contribution,
    ActivityKind.interest,
    ActivityKind.expense,
    ActivityKind.withdrawal,
  ];

  for (final kind in kinds) {
    // Normal entry
    final normalEntry = MockLedgerEntry(
      id: 'e-${kind.name}',
      kind: kind,
      title: '${kind.name} entry',
      occurredAt: DateTime(2026, 11, 1, 10, 0),
      magnitudePaisa: 50000,
      status: PaymentStatus.verified,
    );
    cases.add({
      'name': 'signed_paisa_${kind.name}',
      'input': {
        'entry': {
          'id': normalEntry.id,
          'kind': normalEntry.kind.name,
          'magnitudePaisa': normalEntry.magnitudePaisa,
          'occurredAt': dateTimeToMap(normalEntry.occurredAt),
          'reversesEntryId': null,
          'status': normalEntry.status.name,
          'title': normalEntry.title,
        },
      },
      'expected': {'signedPaisa': signedPaisa(normalEntry)},
    });

    // Reversal entry
    final reversalEntry = MockLedgerEntry(
      id: 'e-${kind.name}-rev',
      kind: kind,
      title: 'Reversal of ${kind.name}',
      occurredAt: DateTime(2026, 11, 2, 10, 0),
      magnitudePaisa: 50000,
      status: PaymentStatus.verified,
      reversesEntryId: 'e-${kind.name}',
    );
    cases.add({
      'name': 'signed_paisa_${kind.name}_reversal',
      'input': {
        'entry': {
          'id': reversalEntry.id,
          'kind': reversalEntry.kind.name,
          'magnitudePaisa': reversalEntry.magnitudePaisa,
          'occurredAt': dateTimeToMap(reversalEntry.occurredAt),
          'reversesEntryId': reversalEntry.reversesEntryId,
          'status': reversalEntry.status.name,
          'title': reversalEntry.title,
        },
      },
      'expected': {'signedPaisa': signedPaisa(reversalEntry)},
    });
  }

  // Helper to serialize an entry for verifiedBalancePaisa test cases
  Map<String, dynamic> serializeEntry(MockLedgerEntry e) => {
    'id': e.id,
    'kind': e.kind.name,
    'magnitudePaisa': e.magnitudePaisa,
    'occurredAt': dateTimeToMap(e.occurredAt),
    'reversesEntryId': e.reversesEntryId,
    'status': e.status.name,
    'title': e.title,
  };

  // 2. verifiedBalancePaisa: empty
  cases.add({
    'name': 'verified_balance_empty',
    'input': {'asOf': null, 'entries': <Map<String, dynamic>>[]},
    'expected': {'balancePaisa': verifiedBalancePaisa(const [])},
  });

  // 3. verifiedBalancePaisa: only pending/rejected ignored
  final unverifiedEntries = [
    MockLedgerEntry(
      id: 'e-pen',
      kind: ActivityKind.contribution,
      title: 'Pending',
      occurredAt: DateTime(2026, 11, 1, 10),
      magnitudePaisa: 70000,
      status: PaymentStatus.pendingVerification,
    ),
    MockLedgerEntry(
      id: 'e-rej',
      kind: ActivityKind.contribution,
      title: 'Rejected',
      occurredAt: DateTime(2026, 11, 2, 11),
      magnitudePaisa: 70000,
      status: PaymentStatus.rejected,
    ),
  ];
  cases.add({
    'name': 'verified_balance_ignores_pending_and_rejected',
    'input': {
      'asOf': null,
      'entries': unverifiedEntries.map(serializeEntry).toList(),
    },
    'expected': {'balancePaisa': verifiedBalancePaisa(unverifiedEntries)},
  });

  // 4. verifiedBalancePaisa: mixed inflow/outflow
  final mixedEntries = [
    MockLedgerEntry(
      id: 'e-con',
      kind: ActivityKind.contribution,
      title: 'Contribution',
      occurredAt: DateTime(2026, 11, 1, 9),
      magnitudePaisa: 100000,
      status: PaymentStatus.verified,
    ),
    MockLedgerEntry(
      id: 'e-int',
      kind: ActivityKind.interest,
      title: 'Bank interest',
      occurredAt: DateTime(2026, 11, 2, 10),
      magnitudePaisa: 5000,
      status: PaymentStatus.verified,
    ),
    MockLedgerEntry(
      id: 'e-exp',
      kind: ActivityKind.expense,
      title: 'Shared dinner',
      occurredAt: DateTime(2026, 11, 3, 19),
      magnitudePaisa: 30000,
      status: PaymentStatus.verified,
    ),
    MockLedgerEntry(
      id: 'e-wth',
      kind: ActivityKind.withdrawal,
      title: 'ATM Cash out',
      occurredAt: DateTime(2026, 11, 4, 15),
      magnitudePaisa: 20000,
      status: PaymentStatus.verified,
    ),
  ];
  cases.add({
    'name': 'verified_balance_mixed_inflow_and_outflow',
    'input': {
      'asOf': null,
      'entries': mixedEntries.map(serializeEntry).toList(),
    },
    'expected': {'balancePaisa': verifiedBalancePaisa(mixedEntries)},
  });

  // 5. verifiedBalancePaisa: reversal entries
  final reversalEntries = [
    MockLedgerEntry(
      id: 'e-exp-orig',
      kind: ActivityKind.expense,
      title: 'Accidental expense',
      occurredAt: DateTime(2026, 11, 1, 12),
      magnitudePaisa: 25000,
      status: PaymentStatus.verified,
    ),
    MockLedgerEntry(
      id: 'e-exp-rev',
      kind: ActivityKind.expense,
      title: 'Expense refund reversal',
      occurredAt: DateTime(2026, 11, 2, 12),
      magnitudePaisa: 25000,
      status: PaymentStatus.verified,
      reversesEntryId: 'e-exp-orig',
    ),
    MockLedgerEntry(
      id: 'e-con-base',
      kind: ActivityKind.contribution,
      title: 'Base contribution',
      occurredAt: DateTime(2026, 11, 3, 12),
      magnitudePaisa: 50000,
      status: PaymentStatus.verified,
    ),
  ];
  cases.add({
    'name': 'verified_balance_with_reversals',
    'input': {
      'asOf': null,
      'entries': reversalEntries.map(serializeEntry).toList(),
    },
    'expected': {'balancePaisa': verifiedBalancePaisa(reversalEntries)},
  });

  // 6. verifiedBalancePaisa: asOf at 23:59:59.999 included and next day 00:00 excluded
  final asOfDate = DateTime(2026, 11, 5);
  final boundaryEntries = [
    MockLedgerEntry(
      id: 'e-in-cutoff',
      kind: ActivityKind.contribution,
      title: 'Included at last ms of day',
      occurredAt: DateTime(2026, 11, 5, 23, 59, 59, 999),
      magnitudePaisa: 40000,
      status: PaymentStatus.verified,
    ),
    MockLedgerEntry(
      id: 'e-out-cutoff',
      kind: ActivityKind.contribution,
      title: 'Excluded at midnight next day',
      occurredAt: DateTime(2026, 11, 6, 0, 0, 0, 0),
      magnitudePaisa: 60000,
      status: PaymentStatus.verified,
    ),
  ];
  cases.add({
    'name': 'verified_balance_as_of_boundary_end_of_day',
    'input': {
      'asOf': dateTimeToMap(asOfDate),
      'entries': boundaryEntries.map(serializeEntry).toList(),
    },
    'expected': {
      'balancePaisa': verifiedBalancePaisa(boundaryEntries, asOf: asOfDate),
    },
  });

  // 7. verifiedBalancePaisa: entry exactly at asOf
  final exactDate = DateTime(2026, 11, 5, 14, 30);
  final exactEntries = [
    MockLedgerEntry(
      id: 'e-exact',
      kind: ActivityKind.contribution,
      title: 'Exact asOf day entry',
      occurredAt: exactDate,
      magnitudePaisa: 35000,
      status: PaymentStatus.verified,
    ),
  ];
  cases.add({
    'name': 'verified_balance_as_of_exact_day',
    'input': {
      'asOf': dateTimeToMap(exactDate),
      'entries': exactEntries.map(serializeEntry).toList(),
    },
    'expected': {
      'balancePaisa': verifiedBalancePaisa(exactEntries, asOf: exactDate),
    },
  });

  // 8. verifiedBalancePaisa: negative result returned as is
  final negativeEntries = [
    MockLedgerEntry(
      id: 'e-overdraft',
      kind: ActivityKind.expense,
      title: 'Emergency advance',
      occurredAt: DateTime(2026, 11, 1, 10),
      magnitudePaisa: 80000,
      status: PaymentStatus.verified,
    ),
  ];
  cases.add({
    'name': 'verified_balance_negative_returned_as_is',
    'input': {
      'asOf': null,
      'entries': negativeEntries.map(serializeEntry).toList(),
    },
    'expected': {'balancePaisa': verifiedBalancePaisa(negativeEntries)},
  });

  return {
    'schemaVersion': 1,
    'domain': 'ledger_math',
    'source': 'lib/core/mock/ledger_math.dart:signedPaisa,verifiedBalancePaisa',
    'cases': cases,
  };
}
