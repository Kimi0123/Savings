/// Reasons a member's payment submission cannot be recorded.
enum PaymentSubmissionErrorCode {
  /// The member was not obligated for the requested period.
  notObligated,

  /// The requested period is malformed, unavailable, or in the future.
  periodNotOpen,

  /// A payment has already been submitted for this obligation.
  alreadySubmitted,

  /// Another active payment uses the same method and reference.
  duplicateReference,

  /// Submission details failed validation.
  invalidInput,
}

/// Safe domain exception for a rejected payment submission.
class PaymentSubmissionException implements Exception {
  /// The reason the payment submission was rejected.
  final PaymentSubmissionErrorCode code;

  /// Creates a [PaymentSubmissionException].
  const PaymentSubmissionException(this.code);

  @override
  String toString() => code.name;
}
