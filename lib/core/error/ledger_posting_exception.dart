/// Stable failure categories for shared mock ledger posting.
enum LedgerPostingErrorCode { insufficientBalance }

/// Safe error thrown when a verified ledger entry cannot be posted.
class LedgerPostingException implements Exception {
  /// The non-sensitive reason posting failed.
  final LedgerPostingErrorCode code;

  /// Creates a [LedgerPostingException].
  const LedgerPostingException(this.code);

  @override
  String toString() => code.name;
}
