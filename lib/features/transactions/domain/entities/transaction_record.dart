import '../../../../shared/enums/activity_kind.dart';
import '../../../../shared/enums/payment_method.dart';
import '../../../../shared/enums/payment_status.dart';
import '../../../../shared/models/money.dart';

/// Represents a distinct financial transaction or ledger entry in the system.
///
/// Holds the positive magnitude [amount], while [signedAmount] accounts for
/// outflows (negative) versus inflows (positive).
class TransactionRecord {
  /// Unique identifier of this transaction.
  final String id;

  /// Kind of financial activity (contribution, expense, etc.).
  final ActivityKind kind;

  /// Human-readable title describing the transaction.
  final String title;

  /// Timestamp when the transaction occurred.
  final DateTime occurredAt;

  /// Monetary magnitude of the transaction (always positive).
  final Money amount;

  /// Verification status of this transaction.
  final PaymentStatus status;

  /// Identifier of the group member associated with this transaction, if any.
  final String? memberId;

  /// Plain name of the associated group member, if any.
  final String? memberName;

  /// Payment channel used for this transaction, if any.
  final PaymentMethod? paymentMethod;

  /// Optional memo or additional notes regarding this transaction.
  final String? note;

  /// Id of the original transaction when this record reverses it.
  final String? reversesTransactionId;

  /// Id of a transaction that reverses this record.
  final String? reversedByTransactionId;

  /// Signed amount derived by the ledger repository, when supplied.
  final Money? signedAmountValue;

  /// Creates a const [TransactionRecord].
  const TransactionRecord({
    required this.id,
    required this.kind,
    required this.title,
    required this.occurredAt,
    required this.amount,
    required this.status,
    this.memberId,
    this.memberName,
    this.paymentMethod,
    this.note,
    this.reversesTransactionId,
    this.reversedByTransactionId,
    this.signedAmountValue,
  });

  /// Whether this record reverses another transaction.
  bool get isReversal => reversesTransactionId != null;

  /// Signed representation of the amount, accounting for reversals.
  Money get signedAmount =>
      signedAmountValue ?? (kind.isOutflow == isReversal ? amount : -amount);

  /// Whether this transaction is verified and contributes to the active verified balance.
  bool get countsTowardVerifiedBalance => status == PaymentStatus.verified;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TransactionRecord &&
          other.id == id &&
          other.kind == kind &&
          other.title == title &&
          other.occurredAt == occurredAt &&
          other.amount == amount &&
          other.status == status &&
          other.memberId == memberId &&
          other.memberName == memberName &&
          other.paymentMethod == paymentMethod &&
          other.note == note &&
          other.reversesTransactionId == reversesTransactionId &&
          other.reversedByTransactionId == reversedByTransactionId &&
          other.signedAmountValue == signedAmountValue;

  @override
  int get hashCode => Object.hash(
    id,
    kind,
    title,
    occurredAt,
    amount,
    status,
    memberId,
    memberName,
    paymentMethod,
    note,
    reversesTransactionId,
    reversedByTransactionId,
    signedAmountValue,
  );
}
