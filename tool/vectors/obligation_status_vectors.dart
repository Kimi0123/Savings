import 'package:broke_travelers/core/mock/mock_ledger_data.dart';
import 'package:broke_travelers/core/mock/obligation_status.dart';
import 'package:broke_travelers/shared/enums/activity_kind.dart';
import 'package:broke_travelers/shared/enums/payment_status.dart';

import 'date_serialization.dart';

Map<String, dynamic> buildObligationStatusVectors() {
  final cases = <Map<String, dynamic>>[];

  Map<String, dynamic> serializeEntry(MockLedgerEntry e) => {
    'id': e.id,
    'kind': e.kind.name,
    'magnitudePaisa': e.magnitudePaisa,
    'memberId': e.memberId,
    'occurredAt': dateTimeToMap(e.occurredAt),
    'periodMonth': dateTimeToMapOrNull(e.periodMonth),
    'reversesEntryId': e.reversesEntryId,
    'status': e.status.name,
    'title': e.title,
  };

  void addCase({
    required String name,
    required List<MockLedgerEntry> entries,
    required String memberId,
    required DateTime periodStart,
    required DateTime anchorPeriodStart,
    Map<String, dynamic>? memberMeta,
  }) {
    final status = deriveObligationStatus(
      entries: entries,
      memberId: memberId,
      periodStart: periodStart,
      anchorPeriodStart: anchorPeriodStart,
    );
    cases.add({
      'name': name,
      'input': {
        'clock': dateTimeToMap(anchorPeriodStart),
        'entries': entries.map(serializeEntry).toList(),
        'member': memberMeta ?? {'id': memberId},
        'period': dateTimeToMap(periodStart),
      },
      'expected': {'status': status.name},
    });
  }

  final novAnchor = DateTime(2026, 11, 1);
  final octPeriod = DateTime(2026, 10, 1);
  final novPeriod = DateTime(2026, 11, 1);
  final decPeriod = DateTime(2026, 12, 1);

  // 1. Pending only
  addCase(
    name: 'obligation_pending_only',
    entries: [
      MockLedgerEntry(
        id: 'e-pen',
        kind: ActivityKind.contribution,
        title: 'Pending contribution',
        occurredAt: DateTime(2026, 11, 2, 10),
        magnitudePaisa: 70000,
        status: PaymentStatus.pendingVerification,
        memberId: 'm1',
      ),
    ],
    memberId: 'm1',
    periodStart: novPeriod,
    anchorPeriodStart: novAnchor,
  );

  // 2. Verified only
  addCase(
    name: 'obligation_verified_only',
    entries: [
      MockLedgerEntry(
        id: 'e-ver',
        kind: ActivityKind.contribution,
        title: 'Verified contribution',
        occurredAt: DateTime(2026, 11, 3, 10),
        magnitudePaisa: 70000,
        status: PaymentStatus.verified,
        memberId: 'm1',
      ),
    ],
    memberId: 'm1',
    periodStart: novPeriod,
    anchorPeriodStart: novAnchor,
  );

  // 3. Pending then verified
  addCase(
    name: 'obligation_pending_then_verified',
    entries: [
      MockLedgerEntry(
        id: 'e-pen',
        kind: ActivityKind.contribution,
        title: 'Initial pending',
        occurredAt: DateTime(2026, 11, 2, 10),
        magnitudePaisa: 70000,
        status: PaymentStatus.pendingVerification,
        memberId: 'm1',
      ),
      MockLedgerEntry(
        id: 'e-ver',
        kind: ActivityKind.contribution,
        title: 'Later verified',
        occurredAt: DateTime(2026, 11, 5, 12),
        magnitudePaisa: 70000,
        status: PaymentStatus.verified,
        memberId: 'm1',
      ),
    ],
    memberId: 'm1',
    periodStart: novPeriod,
    anchorPeriodStart: novAnchor,
  );

  // 4. Verified then rejected-later
  addCase(
    name: 'obligation_verified_then_rejected_later',
    entries: [
      MockLedgerEntry(
        id: 'e-ver',
        kind: ActivityKind.contribution,
        title: 'Earlier verified',
        occurredAt: DateTime(2026, 11, 2, 10),
        magnitudePaisa: 70000,
        status: PaymentStatus.verified,
        memberId: 'm1',
      ),
      MockLedgerEntry(
        id: 'e-rej',
        kind: ActivityKind.contribution,
        title: 'Later rejected submission',
        occurredAt: DateTime(2026, 11, 10, 14),
        magnitudePaisa: 70000,
        status: PaymentStatus.rejected,
        memberId: 'm1',
      ),
    ],
    memberId: 'm1',
    periodStart: novPeriod,
    anchorPeriodStart: novAnchor,
  );

  // 5. Rejected then pending
  addCase(
    name: 'obligation_rejected_then_pending',
    entries: [
      MockLedgerEntry(
        id: 'e-rej',
        kind: ActivityKind.contribution,
        title: 'First rejected',
        occurredAt: DateTime(2026, 11, 2, 10),
        magnitudePaisa: 70000,
        status: PaymentStatus.rejected,
        memberId: 'm1',
      ),
      MockLedgerEntry(
        id: 'e-pen',
        kind: ActivityKind.contribution,
        title: 'Resubmitted pending',
        occurredAt: DateTime(2026, 11, 5, 11),
        magnitudePaisa: 70000,
        status: PaymentStatus.pendingVerification,
        memberId: 'm1',
      ),
    ],
    memberId: 'm1',
    periodStart: novPeriod,
    anchorPeriodStart: novAnchor,
  );

  // 6. Several submissions in one period (latest occurrence wins)
  addCase(
    name: 'obligation_several_submissions_latest_wins',
    entries: [
      MockLedgerEntry(
        id: 'e-1',
        kind: ActivityKind.contribution,
        title: 'First rejected',
        occurredAt: DateTime(2026, 11, 1, 9),
        magnitudePaisa: 70000,
        status: PaymentStatus.rejected,
        memberId: 'm1',
      ),
      MockLedgerEntry(
        id: 'e-2',
        kind: ActivityKind.contribution,
        title: 'Second verified',
        occurredAt: DateTime(2026, 11, 4, 15),
        magnitudePaisa: 70000,
        status: PaymentStatus.verified,
        memberId: 'm1',
      ),
      MockLedgerEntry(
        id: 'e-3',
        kind: ActivityKind.contribution,
        title: 'Third pending',
        occurredAt: DateTime(2026, 11, 8, 18),
        magnitudePaisa: 70000,
        status: PaymentStatus.pendingVerification,
        memberId: 'm1',
      ),
    ],
    memberId: 'm1',
    periodStart: novPeriod,
    anchorPeriodStart: novAnchor,
  );

  // 7. Identical timestamps (tie-break by list insertion order: later index wins)
  final tieTime = DateTime(2026, 11, 8, 12, 0);
  addCase(
    name: 'obligation_identical_timestamps_insertion_order_wins',
    entries: [
      MockLedgerEntry(
        id: 'e-tie-first',
        kind: ActivityKind.contribution,
        title: 'First inserted at tieTime',
        occurredAt: tieTime,
        magnitudePaisa: 70000,
        status: PaymentStatus.rejected,
        memberId: 'm1',
      ),
      MockLedgerEntry(
        id: 'e-tie-second',
        kind: ActivityKind.contribution,
        title: 'Second inserted at tieTime',
        occurredAt: tieTime,
        magnitudePaisa: 70000,
        status: PaymentStatus.pendingVerification,
        memberId: 'm1',
      ),
    ],
    memberId: 'm1',
    periodStart: novPeriod,
    anchorPeriodStart: novAnchor,
  );

  // 8. Overdue: past period without submission
  addCase(
    name: 'obligation_overdue_past_period_no_submission',
    entries: const [],
    memberId: 'm1',
    periodStart: octPeriod,
    anchorPeriodStart: novAnchor,
  );

  // 9. Not submitted: anchor period without submission
  addCase(
    name: 'obligation_not_submitted_anchor_period_no_submission',
    entries: const [],
    memberId: 'm1',
    periodStart: novPeriod,
    anchorPeriodStart: novAnchor,
  );

  // 10. Not submitted: future period without submission
  addCase(
    name: 'obligation_not_submitted_future_period_no_submission',
    entries: const [],
    memberId: 'm1',
    periodStart: decPeriod,
    anchorPeriodStart: novAnchor,
  );

  // 11. Catch-up payment: effectivePeriodMonth override
  final catchUpEntry = MockLedgerEntry(
    id: 'e-catchup',
    kind: ActivityKind.contribution,
    title: 'October catch-up paid in November',
    occurredAt: DateTime(2026, 11, 10, 10),
    magnitudePaisa: 70000,
    status: PaymentStatus.verified,
    memberId: 'm1',
    periodMonth: octPeriod,
  );
  addCase(
    name: 'obligation_catch_up_affects_designated_past_period',
    entries: [catchUpEntry],
    memberId: 'm1',
    periodStart: octPeriod,
    anchorPeriodStart: novAnchor,
  );
  addCase(
    name: 'obligation_catch_up_does_not_satisfy_current_period',
    entries: [catchUpEntry],
    memberId: 'm1',
    periodStart: novPeriod,
    anchorPeriodStart: novAnchor,
  );

  // 12. Ignore other members and non-contribution kinds
  addCase(
    name: 'obligation_ignores_other_members_and_non_contributions',
    entries: [
      MockLedgerEntry(
        id: 'e-m2',
        kind: ActivityKind.contribution,
        title: 'M2 contribution',
        occurredAt: DateTime(2026, 11, 3, 10),
        magnitudePaisa: 70000,
        status: PaymentStatus.verified,
        memberId: 'm2',
      ),
      MockLedgerEntry(
        id: 'e-int',
        kind: ActivityKind.interest,
        title: 'Interest credit',
        occurredAt: DateTime(2026, 11, 4, 10),
        magnitudePaisa: 5000,
        status: PaymentStatus.verified,
        memberId: 'm1',
      ),
    ],
    memberId: 'm1',
    periodStart: novPeriod,
    anchorPeriodStart: novAnchor,
  );

  // 13. Removed member without submission
  addCase(
    name: 'obligation_removed_member_without_submission',
    entries: const [],
    memberId: 'm-removed',
    periodStart: novPeriod,
    anchorPeriodStart: novAnchor,
    memberMeta: {
      'id': 'm-removed',
      'joinedAt': dateTimeToMap(DateTime(2026, 8, 1)),
      'leftAt': dateTimeToMap(DateTime(2026, 10, 15)),
    },
  );

  return {
    'schemaVersion': 1,
    'domain': 'obligation_status',
    'source': 'lib/core/mock/obligation_status.dart:deriveObligationStatus',
    'cases': cases,
  };
}
