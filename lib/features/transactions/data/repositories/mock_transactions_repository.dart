import '../../../../core/error/group_access_exception.dart';
import '../../../../core/error/permission_denied_exception.dart';
import '../../../../core/mock/ledger_math.dart';
import '../../../../core/mock/mock_ledger_data.dart';
import '../../../../core/mock/mock_group_store.dart';
import '../../../../shared/enums/activity_kind.dart';
import '../../../../shared/enums/group_role.dart';
import '../../../../shared/enums/payment_method.dart';
import '../../../../shared/enums/payment_status.dart';
import '../../../../shared/models/money.dart';
import '../../../authentication/domain/entities/auth_user.dart';
import '../../domain/transaction_recording_exception.dart';
import '../../domain/transaction_validators.dart';
import '../../domain/entities/transaction_record.dart';
import '../../domain/repositories/transactions_repository.dart';

/// In-memory mock implementation of [TransactionsRepository] deriving transaction
/// records directly from canonical mock ledger entries.
class MockTransactionsRepository implements TransactionsRepository {
  /// Simulated latency before completing queries.
  final Duration latency;

  /// In-memory group data map.
  final Map<String, MockGroupData> groups;

  /// Shared mutable mock store that owns [groups] and its audit log.
  final MockGroupStore store;

  /// Returns the authenticated session user.
  final AuthUser? Function()? currentUser;

  final DateTime Function() _now;
  int _entryCounter = 0;

  /// Creates a [MockTransactionsRepository].
  ///
  /// Pass [store] when providing [groups]; stores deep-copy group maps, so a
  /// groups-only constructor would detach this repository from its writers.
  factory MockTransactionsRepository({
    Duration latency = const Duration(milliseconds: 400),
    MockGroupStore? store,
    Map<String, MockGroupData>? groups,
    AuthUser? Function()? currentUser,
    DateTime Function()? now,
  }) {
    if (store == null && groups != null) {
      throw ArgumentError(
        'Pass store: (a MockGroupStore) instead of groups: so repositories share '
        'one data set; a groups map would be copied.',
      );
    }
    final resolvedStore = store ?? MockGroupStore();
    if (store != null &&
        groups != null &&
        !identical(groups, resolvedStore.groups)) {
      throw ArgumentError('groups must be the same map as store.groups');
    }
    return MockTransactionsRepository._(
      latency: latency,
      store: resolvedStore,
      currentUser: currentUser,
      now: now ?? DateTime.now,
    );
  }

  MockTransactionsRepository._({
    required this.latency,
    required this.store,
    required this.currentUser,
    required this._now,
  }) : groups = store.groups;

  static TransactionRecord _toRecord(
    MockLedgerEntry e,
    Map<String, String> rosterMap,
    Map<String, String> reversedByEntryId,
  ) {
    return TransactionRecord(
      id: e.id,
      kind: e.kind,
      title: e.title,
      occurredAt: e.occurredAt,
      amount: Money.paisa(e.magnitudePaisa),
      status: e.status,
      memberId: e.memberId,
      memberName: e.memberId != null ? rosterMap[e.memberId] : null,
      paymentMethod: e.paymentMethod,
      note: e.note,
      reversesTransactionId: e.reversesEntryId,
      reversedByTransactionId: reversedByEntryId[e.id],
      signedAmountValue: Money.paisa(signedPaisa(e)),
    );
  }

  @override
  Future<List<TransactionRecord>> getTransactions({
    required String groupId,
  }) async {
    if (latency > Duration.zero) {
      await Future<void>.delayed(latency);
    }

    final groupData = groups[groupId];
    if (groupData == null) {
      throw const GroupAccessException();
    }

    final ledger = groupData.entries;
    final rosterMap = {for (final r in groupData.roster) r.id: r.name};
    final reversedByEntryId = {
      for (final entry in ledger)
        if (entry.reversesEntryId != null) entry.reversesEntryId!: entry.id,
    };

    final records = ledger
        .map((e) => _toRecord(e, rosterMap, reversedByEntryId))
        .toList();
    records.sort((a, b) {
      final cmp = b.occurredAt.compareTo(a.occurredAt);
      if (cmp != 0) return cmp;
      return a.id.compareTo(b.id);
    });

    return records;
  }

  @override
  Future<TransactionRecord?> getTransaction({
    required String groupId,
    required String transactionId,
  }) async {
    if (latency > Duration.zero) {
      await Future<void>.delayed(latency);
    }

    final groupData = groups[groupId];
    if (groupData == null) {
      throw const GroupAccessException();
    }

    final ledger = groupData.entries;
    final matches = ledger.where((e) => e.id == transactionId).toList();
    if (matches.isEmpty) return null;

    final rosterMap = {for (final r in groupData.roster) r.id: r.name};
    final reversedByEntryId = {
      for (final entry in ledger)
        if (entry.reversesEntryId != null) entry.reversesEntryId!: entry.id,
    };

    return _toRecord(matches.first, rosterMap, reversedByEntryId);
  }

  ({MockGroupData group, MockRosterMember member, AuthUser user})
  _authorizeTreasurer(String groupId) {
    final user = currentUser?.call();
    final group = groups[groupId];
    if (user == null || group == null) {
      throw const GroupAccessException();
    }
    MockRosterMember? member;
    for (final candidate in group.activeRoster) {
      if (candidate.userId == user.id) {
        member = candidate;
        break;
      }
    }
    if (member == null) throw const GroupAccessException();
    if (!member.roles.contains(GroupRole.treasurer)) {
      throw const PermissionDeniedException();
    }
    return (group: group, member: member, user: user);
  }

  int _verifiedBalancePaisa(MockGroupData group) => group.entries
      .where((entry) => entry.status == PaymentStatus.verified)
      .fold(0, (total, entry) => total + signedPaisa(entry));

  void _requireBalance(MockGroupData group, int effectPaisa) {
    if (_verifiedBalancePaisa(group) + effectPaisa < 0) {
      throw const TransactionRecordingException(
        TransactionRecordingErrorCode.insufficientBalance,
      );
    }
  }

  String _nextEntryId() {
    while (true) {
      _entryCounter++;
      final id = 'tx-$_entryCounter';
      if (!groups.values.any(
        (group) => group.entries.any((entry) => entry.id == id),
      )) {
        return id;
      }
    }
  }

  void _replaceEntries(MockGroupData group, List<MockLedgerEntry> entries) {
    groups[group.id] = MockGroupData(
      id: group.id,
      name: group.name,
      expectedPaisa: group.expectedPaisa,
      dueDay: group.dueDay,
      createdAt: group.createdAt,
      roster: group.roster,
      entries: List.of(entries),
    );
  }

  void _audit({
    required String groupId,
    required String actorUserId,
    required String action,
    required String entryId,
    required String before,
    required String after,
  }) {
    store.auditLog.add(
      MockAuditEntry(
        id: 'audit-${store.auditLog.length + 1}',
        groupId: groupId,
        actorUserId: actorUserId,
        action: action,
        field: 'transaction:$entryId',
        before: before,
        after: after,
        at: _now(),
      ),
    );
  }

  @override
  Future<TransactionRecord> recordTransaction({
    required String groupId,
    required ActivityKind kind,
    required Money amount,
    required DateTime occurredAt,
    required String title,
    String? note,
    PaymentMethod? method,
  }) async {
    if (latency > Duration.zero) await Future<void>.delayed(latency);
    final authorized = _authorizeTreasurer(groupId);
    final userId = authorized.user.id;
    final now = _now();
    final trimmedTitle = title.trim();
    final trimmedNote = note?.trim();
    if (!isRecordableKind(kind) ||
        amount.paisa <= 0 ||
        amount.paisa > 1000000000 ||
        validateTransactionTitle(trimmedTitle) != null ||
        validateTransactionNote(trimmedNote) != null ||
        occurredAt.isAfter(now) ||
        occurredAt.isBefore(now.subtract(const Duration(days: 366)))) {
      throw const TransactionRecordingException(
        TransactionRecordingErrorCode.invalidInput,
      );
    }
    final signedEffect = kind.isOutflow ? -amount.paisa : amount.paisa;
    _requireBalance(authorized.group, signedEffect);
    final entry = MockLedgerEntry(
      id: _nextEntryId(),
      kind: kind,
      title: trimmedTitle,
      occurredAt: occurredAt,
      magnitudePaisa: amount.paisa,
      status: PaymentStatus.verified,
      paymentMethod: method,
      note: trimmedNote?.isEmpty == true ? null : trimmedNote,
    );
    _replaceEntries(authorized.group, [...authorized.group.entries, entry]);
    _audit(
      groupId: groupId,
      actorUserId: userId,
      action: 'transaction.recorded',
      entryId: entry.id,
      before: 'none',
      after: 'verified',
    );
    return _toRecord(entry, {
      for (final member in authorized.group.roster) member.id: member.name,
    }, const {});
  }

  @override
  Future<TransactionRecord> reverseTransaction({
    required String groupId,
    required String transactionId,
    required String reason,
  }) async {
    if (latency > Duration.zero) await Future<void>.delayed(latency);
    final authorized = _authorizeTreasurer(groupId);
    final userId = authorized.user.id;
    final group = authorized.group;
    MockLedgerEntry? original;
    for (final entry in group.entries) {
      if (entry.id == transactionId) {
        original = entry;
        break;
      }
    }
    if (original == null) {
      throw const TransactionRecordingException(
        TransactionRecordingErrorCode.notFound,
      );
    }
    if (original.reversesEntryId != null ||
        (original.kind != ActivityKind.expense &&
            original.kind != ActivityKind.interest) ||
        original.status != PaymentStatus.verified) {
      throw const TransactionRecordingException(
        TransactionRecordingErrorCode.notReversible,
      );
    }
    if (group.entries.any((entry) => entry.reversesEntryId == original!.id)) {
      throw const TransactionRecordingException(
        TransactionRecordingErrorCode.alreadyReversed,
      );
    }
    final trimmedReason = reason.trim();
    if (validateReversalReason(trimmedReason) != null) {
      throw const TransactionRecordingException(
        TransactionRecordingErrorCode.invalidInput,
      );
    }
    final effect = -signedPaisa(original);
    _requireBalance(group, effect);
    final reversalId = _nextEntryId();
    const prefix = 'Reversal: ';
    const maxTitleLength = 60 - prefix.length;
    final title =
        '$prefix${original.title.substring(0, original.title.length.clamp(0, maxTitleLength))}';
    final reversal = MockLedgerEntry(
      id: reversalId,
      kind: original.kind,
      title: title,
      occurredAt: _now(),
      magnitudePaisa: original.magnitudePaisa,
      status: PaymentStatus.verified,
      memberId: original.memberId,
      paymentMethod: original.paymentMethod,
      note: trimmedReason,
      periodMonth: original.periodMonth,
      reversesEntryId: original.id,
    );
    _replaceEntries(group, [...group.entries, reversal]);
    _audit(
      groupId: groupId,
      actorUserId: userId,
      action: 'transaction.reversed',
      entryId: reversal.id,
      before: 'none',
      after: original.id,
    );
    final rosterMap = {
      for (final member in group.roster) member.id: member.name,
    };
    return _toRecord(reversal, rosterMap, {original.id: reversal.id});
  }
}
