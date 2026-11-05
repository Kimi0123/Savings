import '../../../../shared/enums/payment_status.dart';
import '../../../../shared/models/money.dart';

/// Categorises the kind of financial activity recorded in the ledger.
enum ActivityKind {
  /// A member''s regular periodic contribution.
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

/// A single recorded financial activity entry.
class ActivityItem {
  /// Unique identifier for this entry.
  final String id;

  /// The category of this financial activity.
  final ActivityKind kind;

  /// Human-readable description of the activity.
  final String title;

  /// Calendar date and time when this activity occurred.
  final DateTime occurredAt;

  /// Magnitude of the transaction — always a positive [Money] value.
  ///
  /// Use [signedAmount] to obtain the signed value.
  final Money amount;

  /// The verification status of this entry.
  final PaymentStatus status;

  /// Creates a const [ActivityItem].
  const ActivityItem({
    required this.id,
    required this.kind,
    required this.title,
    required this.occurredAt,
    required this.amount,
    required this.status,
  });

  /// Returns the amount as a signed value: negative for outflows, positive for inflows.
  Money get signedAmount => kind.isOutflow ? -amount : amount;
}
