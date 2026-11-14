import '../../../../shared/enums/payment_method.dart';
import '../../../../shared/enums/payment_status.dart';
import '../../../../shared/models/money.dart';
import 'rejection_reason.dart';

/// A member's recorded payment submission for one contribution period.
class PaymentSubmission {
  /// Ledger entry identifier for this submission.
  final String id;

  /// Contribution period month this payment is for.
  final DateTime periodMonth;

  /// Amount determined by the group's expected contribution.
  final Money amount;

  /// Payment channel used.
  final PaymentMethod? method;

  /// Optional reference as entered by the member.
  final String? reference;

  /// Optional member-provided note.
  final String? note;

  /// Time the payment was submitted.
  final DateTime submittedAt;

  /// Verification status of the ledger entry.
  final PaymentStatus status;

  /// Reason provided when this payment was rejected.
  final RejectionReason? rejectionReason;

  /// Optional note provided when this payment was rejected.
  final String? rejectionNote;

  /// Creates a [PaymentSubmission].
  const PaymentSubmission({
    required this.id,
    required this.periodMonth,
    required this.amount,
    required this.method,
    required this.reference,
    required this.note,
    required this.submittedAt,
    required this.status,
    this.rejectionReason,
    this.rejectionNote,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PaymentSubmission &&
          other.id == id &&
          other.periodMonth == periodMonth &&
          other.amount == amount &&
          other.method == method &&
          other.reference == reference &&
          other.note == note &&
          other.submittedAt == submittedAt &&
          other.status == status &&
          other.rejectionReason == rejectionReason &&
          other.rejectionNote == rejectionNote;

  @override
  int get hashCode => Object.hash(
    id,
    periodMonth,
    amount,
    method,
    reference,
    note,
    submittedAt,
    status,
    rejectionReason,
    rejectionNote,
  );
}
