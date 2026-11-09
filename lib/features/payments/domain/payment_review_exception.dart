/// Reasons a pending payment review cannot be completed.
enum PaymentReviewErrorCode {
  /// No contribution submission with the requested identifier exists.
  notFound,

  /// The submission has already been verified or rejected.
  alreadyReviewed,

  /// A treasurer attempted to review their own payment while another treasurer
  /// is active.
  ownSubmission,

  /// Rejection input failed validation.
  invalidInput,
}

/// Safe domain exception for a rejected payment review operation.
class PaymentReviewException implements Exception {
  /// The reason the payment review operation was rejected.
  final PaymentReviewErrorCode code;

  /// Creates a [PaymentReviewException].
  const PaymentReviewException(this.code);

  @override
  String toString() => code.name;
}
