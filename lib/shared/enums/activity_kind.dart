/// Categorises the kind of financial activity recorded in the ledger.
enum ActivityKind {
  /// A member's regular periodic contribution.
  contribution,

  /// Interest credited by a financial institution.
  interest,

  /// A group expense paid from the shared fund.
  expense,

  /// A withdrawal of funds from the group account.
  withdrawal;

  /// Whether this kind of activity is an outflow (reduces the balance).
  bool get isOutflow => this == expense || this == withdrawal;
}
