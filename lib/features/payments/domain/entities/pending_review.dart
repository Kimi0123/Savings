import '../../../../shared/enums/payment_method.dart';
import '../../../../shared/models/money.dart';

/// A pending contribution submission presented for treasurer review.
class PendingPaymentReview {
  /// Ledger entry identifier for the pending submission.
  final String submissionId;

  /// Roster member identifier that owns the submission.
  final String memberId;

  /// Historical member name from the full roster.
  final String memberName;

  /// Period month the contribution applies to.
  final DateTime periodMonth;

  /// Amount of the recorded contribution.
  final Money amount;

  /// Payment channel, when recorded.
  final PaymentMethod? method;

  /// Reference exactly as entered by the member, when provided.
  final String? reference;

  /// Member-provided note, when provided.
  final String? note;

  /// Time the payment was submitted.
  final DateTime submittedAt;

  /// Whether this submission belongs to the current treasurer.
  final bool isOwnSubmission;

  /// Creates a [PendingPaymentReview].
  const PendingPaymentReview({
    required this.submissionId,
    required this.memberId,
    required this.memberName,
    required this.periodMonth,
    required this.amount,
    required this.method,
    required this.reference,
    required this.note,
    required this.submittedAt,
    required this.isOwnSubmission,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PendingPaymentReview &&
          other.submissionId == submissionId &&
          other.memberId == memberId &&
          other.memberName == memberName &&
          other.periodMonth == periodMonth &&
          other.amount == amount &&
          other.method == method &&
          other.reference == reference &&
          other.note == note &&
          other.submittedAt == submittedAt &&
          other.isOwnSubmission == isOwnSubmission;

  @override
  int get hashCode => Object.hash(
    submissionId,
    memberId,
    memberName,
    periodMonth,
    amount,
    method,
    reference,
    note,
    submittedAt,
    isOwnSubmission,
  );
}
