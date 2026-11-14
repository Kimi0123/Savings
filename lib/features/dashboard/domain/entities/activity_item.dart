import '../../../../shared/enums/activity_kind.dart';
import '../../../../shared/enums/payment_status.dart';
import '../../../../shared/models/money.dart';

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

  /// Signed amount derived from the canonical ledger entry, when provided.
  final Money? signedAmountValue;

  /// Creates a const [ActivityItem].
  const ActivityItem({
    required this.id,
    required this.kind,
    required this.title,
    required this.occurredAt,
    required this.amount,
    required this.status,
    this.signedAmountValue,
  });

  /// Returns the amount as a signed value: negative for outflows, positive for inflows.
  Money get signedAmount =>
      signedAmountValue ?? (kind.isOutflow ? -amount : amount);
}
