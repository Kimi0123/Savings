/// Payment methods used for savings contributions and group transactions.
enum PaymentMethod {
  /// eSewa digital wallet.
  esewa,

  /// Khalti digital wallet.
  khalti,

  /// Direct bank transfer.
  bankTransfer,

  /// Physical cash payment.
  cash;

  /// User-visible human-readable label for the payment method.
  String get label {
    switch (this) {
      case PaymentMethod.esewa:
        return 'eSewa';
      case PaymentMethod.khalti:
        return 'Khalti';
      case PaymentMethod.bankTransfer:
        return 'Bank transfer';
      case PaymentMethod.cash:
        return 'Cash';
    }
  }
}
