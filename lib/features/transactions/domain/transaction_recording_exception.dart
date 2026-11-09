/// Stable failure categories for recording or reversing a ledger transaction.
enum TransactionRecordingErrorCode {
  /// Input does not satisfy transaction rules.
  invalidInput,

  /// The requested expense or reversal would make the balance negative.
  insufficientBalance,

  /// The requested transaction does not exist in this group.
  notFound,

  /// The requested transaction is not eligible for reversal.
  notReversible,

  /// The requested transaction already has a reversal.
  alreadyReversed,
}

/// Safe error thrown when a mock transaction write cannot be completed.
class TransactionRecordingException implements Exception {
  /// The non-sensitive reason the operation failed.
  final TransactionRecordingErrorCode code;

  /// Creates a [TransactionRecordingException].
  const TransactionRecordingException(this.code);

  @override
  String toString() => code.name;
}
