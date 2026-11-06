import '../entities/transaction_record.dart';

/// Contract for accessing transactions and ledger records.
abstract interface class TransactionsRepository {
  /// Retrieves all recorded transactions in chronological order (newest first).
  Future<List<TransactionRecord>> getTransactions({required String groupId});

  /// Retrieves a single transaction record by its unique [transactionId], or `null` if not found.
  Future<TransactionRecord?> getTransaction({
    required String groupId,
    required String transactionId,
  });
}
