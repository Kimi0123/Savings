import '../../../../shared/enums/activity_kind.dart';
import '../../../../shared/enums/payment_method.dart';
import '../../../../shared/models/money.dart';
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

  /// Records a verified interest or expense ledger entry.
  Future<TransactionRecord> recordTransaction({
    required String groupId,
    required ActivityKind kind,
    required Money amount,
    required DateTime occurredAt,
    required String title,
    String? note,
    PaymentMethod? method,
    String? idempotencyKey,
  });

  /// Appends a linked reversal for a verified interest or expense entry.
  Future<TransactionRecord> reverseTransaction({
    required String groupId,
    required String transactionId,
    required String reason,
    String? idempotencyKey,
  });
}
