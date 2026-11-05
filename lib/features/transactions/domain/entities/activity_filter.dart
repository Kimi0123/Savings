import '../../../../shared/enums/activity_kind.dart';
import '../../../../shared/enums/payment_status.dart';

const Object _sentinel = Object();

/// Filter criteria for querying and displaying transactions.
class ActivityFilter {
  /// Filter by kind of activity, or `null` for all kinds.
  final ActivityKind? kind;

  /// Filter by verification status, or `null` for all statuses.
  final PaymentStatus? status;

  /// Creates an [ActivityFilter] with optional constraints.
  const ActivityFilter({this.kind, this.status});

  /// An unconstrained filter allowing all transactions.
  const ActivityFilter.none() : kind = null, status = null;

  /// Returns a copy of this filter with the given fields replaced.
  ///
  /// Passing `null` to [kind] or [status] (or setting [clearKind]/[clearStatus] to `true`)
  /// explicitly clears that constraint back to `null`.
  ActivityFilter copyWith({
    Object? kind = _sentinel,
    Object? status = _sentinel,
    bool clearKind = false,
    bool clearStatus = false,
  }) {
    return ActivityFilter(
      kind: clearKind
          ? null
          : (identical(kind, _sentinel) ? this.kind : kind as ActivityKind?),
      status: clearStatus
          ? null
          : (identical(status, _sentinel)
                ? this.status
                : status as PaymentStatus?),
    );
  }

  /// Whether any filtering criteria are actively applied.
  bool get isActive => kind != null || status != null;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ActivityFilter && other.kind == kind && other.status == status);

  @override
  int get hashCode => Object.hash(kind, status);
}
