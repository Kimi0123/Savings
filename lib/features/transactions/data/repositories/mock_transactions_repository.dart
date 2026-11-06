/// Mock data; replaced by an API-backed repository later.
library;

import '../../../../core/mock/mock_ledger_data.dart';
import '../../../../shared/models/money.dart';
import '../../domain/entities/transaction_record.dart';
import '../../domain/repositories/transactions_repository.dart';

/// In-memory mock implementation of [TransactionsRepository] deriving transaction
/// records directly from canonical mock ledger entries.
class MockTransactionsRepository implements TransactionsRepository {
  /// Simulated latency before completing queries.
  final Duration latency;

  /// Optional custom ledger entries for testing; falls back to [kMockDefaultEntries].
  final List<MockLedgerEntry>? entries;

  /// Creates a [MockTransactionsRepository].
  const MockTransactionsRepository({
    this.latency = const Duration(milliseconds: 400),
    this.entries,
  });

  static TransactionRecord _toRecord(
    MockLedgerEntry e,
    Map<String, String> rosterMap,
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
    );
  }

  @override
  Future<List<TransactionRecord>> getTransactions() async {
    if (latency > Duration.zero) {
      await Future<void>.delayed(latency);
    }

    final ledger = entries ?? kMockDefaultEntries;
    final rosterMap = {for (final r in kMockRoster) r.id: r.name};

    final records = ledger.map((e) => _toRecord(e, rosterMap)).toList();
    records.sort((a, b) {
      final cmp = b.occurredAt.compareTo(a.occurredAt);
      if (cmp != 0) return cmp;
      return a.id.compareTo(b.id);
    });

    return records;
  }

  @override
  Future<TransactionRecord?> getTransaction(String id) async {
    if (latency > Duration.zero) {
      await Future<void>.delayed(latency);
    }

    final ledger = entries ?? kMockDefaultEntries;
    final matches = ledger.where((e) => e.id == id).toList();
    if (matches.isEmpty) return null;

    final rosterMap = {for (final r in kMockRoster) r.id: r.name};

    return _toRecord(matches.first, rosterMap);
  }
}
