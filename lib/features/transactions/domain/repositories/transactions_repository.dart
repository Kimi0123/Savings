import '../entities/transaction_record.dart';

/// Contract for accessing transactions and ledger records.
abstract interface class TransactionsRepository {
  /// Retrieves all recorded transactions in chronological order (newest first).
  Future<List<TransactionRecord>> getTransactions();

  /// Retrieves a single transaction record by its unique [id], or `null` if not found.
  Future<TransactionRecord?> getTransaction(String id);
}
