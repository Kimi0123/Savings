import '../../../../core/error/group_access_exception.dart';
import '../../../../core/mock/ledger_math.dart';
import '../../../../core/mock/mock_ledger_data.dart';
import '../../../../shared/models/money.dart';
import '../../domain/entities/transaction_record.dart';
import '../../domain/repositories/transactions_repository.dart';

/// In-memory mock implementation of [TransactionsRepository] deriving transaction
/// records directly from canonical mock ledger entries.
class MockTransactionsRepository implements TransactionsRepository {
  /// Simulated latency before completing queries.
  final Duration latency;

  /// In-memory group data map.
  final Map<String, MockGroupData> groups;

  /// Creates a [MockTransactionsRepository].
  MockTransactionsRepository({
    this.latency = const Duration(milliseconds: 400),
    Map<String, MockGroupData>? groups,
  }) : groups = groups ?? kMockGroups;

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
}
