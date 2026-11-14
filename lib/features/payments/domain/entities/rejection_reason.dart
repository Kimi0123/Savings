/// A treasurer's reason for rejecting a submitted payment.
enum RejectionReason {
  /// The member's payment was not received outside the app.
  notReceived,

  /// The amount received did not match the recorded contribution.
  wrongAmount,

  /// The submitted reference could not be located.
  referenceNotFound,

  /// Another reason not represented by the specific options.
  other;

  /// User-facing label for this rejection reason.
  String get label => switch (this) {
    RejectionReason.notReceived => 'Payment not received',
    RejectionReason.wrongAmount => 'Wrong amount',
    RejectionReason.referenceNotFound => 'Reference not found',
    RejectionReason.other => 'Other',
  };
}
