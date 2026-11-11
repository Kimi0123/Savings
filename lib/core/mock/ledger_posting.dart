import '../error/ledger_posting_exception.dart';
import '../../shared/enums/activity_kind.dart';
import '../../shared/enums/payment_method.dart';
import '../../shared/enums/payment_status.dart';
import 'ledger_math.dart';
import 'mock_group_store.dart';
import 'mock_ledger_data.dart';

/// Appends a verified ledger entry and records its audit event.
///
/// The entry is posted only when the resulting verified balance is non-negative.
MockLedgerEntry postVerifiedEntry({
  required MockGroupStore store,
  required String groupId,
  required ActivityKind kind,
  required int magnitudePaisa,
  required DateTime occurredAt,
  required DateTime postedAt,
  required String title,
  String? note,
  PaymentMethod? method,
  String? memberId,
  DateTime? periodMonth,
  String? reversesEntryId,
  required String actorUserId,
  required String auditAction,
  required String auditField,
  required String auditBefore,
  required String Function(MockLedgerEntry posted) auditAfter,
}) {
  final group = store.groups[groupId];
  if (group == null) {
    throw const LedgerPostingException(
      LedgerPostingErrorCode.insufficientBalance,
    );
  }
  final effect =
      (kind.isOutflow ? -magnitudePaisa : magnitudePaisa) *
      (reversesEntryId == null ? 1 : -1);
  final balance = group.entries
      .where((entry) => entry.status == PaymentStatus.verified)
      .fold(0, (total, entry) => total + signedPaisa(entry));
  if (balance + effect < 0) {
    throw const LedgerPostingException(
      LedgerPostingErrorCode.insufficientBalance,
    );
  }

  var counter = 0;
  String entryId;
  do {
    counter++;
    entryId = 'tx-$counter';
  } while (store.groups.values.any(
    (candidate) => candidate.entries.any((entry) => entry.id == entryId),
  ));
  final entry = MockLedgerEntry(
    id: entryId,
    kind: kind,
    title: title,
    occurredAt: occurredAt,
    magnitudePaisa: magnitudePaisa,
    status: PaymentStatus.verified,
    paymentMethod: method,
    note: note,
    memberId: memberId,
    periodMonth: periodMonth,
    reversesEntryId: reversesEntryId,
  );
  store.groups[groupId] = MockGroupData(
    id: group.id,
    name: group.name,
    expectedPaisa: group.expectedPaisa,
    dueDay: group.dueDay,
    createdAt: group.createdAt,
    roster: group.roster,
    entries: [...group.entries, entry],
  );
  var auditCounter = store.auditLog.length + 1;
  while (store.auditLog.any((audit) => audit.id == 'audit-$auditCounter')) {
    auditCounter++;
  }
  store.auditLog.add(
    MockAuditEntry(
      id: 'audit-$auditCounter',
      groupId: groupId,
      actorUserId: actorUserId,
      action: auditAction,
      field: auditField.endsWith(':') ? '$auditField$entryId' : auditField,
      before: auditBefore,
      after: auditAfter(entry),
      at: postedAt,
    ),
  );
  return entry;
}
