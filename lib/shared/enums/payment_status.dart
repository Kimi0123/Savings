/// Status describing a member's contribution payment state for a given period.
enum PaymentStatus {
  /// Payment has not been submitted yet.
  notSubmitted,

  /// Payment has been submitted and is awaiting admin verification.
  pendingVerification,

  /// Payment has been verified and credited to the balance.
  verified,

  /// Payment submission was rejected.
  rejected,

  /// Payment deadline passed without a verified submission.
  overdue;

  /// User-visible human-readable label for the status.
  String get label {
    switch (this) {
      case PaymentStatus.notSubmitted:
        return 'Not submitted';
      case PaymentStatus.pendingVerification:
        return 'Pending verification';
      case PaymentStatus.verified:
        return 'Verified';
      case PaymentStatus.rejected:
        return 'Rejected';
      case PaymentStatus.overdue:
        return 'Overdue';
    }
  }
}
