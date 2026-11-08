import '../../../../shared/enums/payment_status.dart';
import '../../../../shared/models/money.dart';
import 'contribution_obligation.dart';

/// Aggregate ledger and obligation data for one calendar month.
class ContributionPeriodSummary {
  /// Period identifier formatted as `YYYY-MM`.
  final String id;

  /// First day of the period month.
  final DateTime month;

  /// Calendar date on which contributions are due.
  final DateTime dueDate;

  /// Total amount expected from obligated members.
  final Money expectedTotal;

  /// All verified contribution entries recorded during the period.
  final Money verifiedReceived;

  /// All pending contribution entries recorded during the period.
  final Money pendingTotal;

  /// Number of members obligated for this period.
  final int obligatedCount;

  /// Number of obligated members whose status is verified.
  final int verifiedObligationCount;

  /// Whether this is the current contribution period.
  final bool isCurrent;

  /// Aggregate status across all member obligations.
  final PaymentStatus aggregateStatus;

  /// Creates a [ContributionPeriodSummary].
  const ContributionPeriodSummary({
    required this.id,
    required this.month,
    required this.dueDate,
    required this.expectedTotal,
    required this.verifiedReceived,
    required this.pendingTotal,
    required this.obligatedCount,
    required this.verifiedObligationCount,
    required this.isCurrent,
    required this.aggregateStatus,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ContributionPeriodSummary &&
          other.id == id &&
          other.month == month &&
          other.dueDate == dueDate &&
          other.expectedTotal == expectedTotal &&
          other.verifiedReceived == verifiedReceived &&
          other.pendingTotal == pendingTotal &&
          other.obligatedCount == obligatedCount &&
          other.verifiedObligationCount == verifiedObligationCount &&
          other.isCurrent == isCurrent &&
          other.aggregateStatus == aggregateStatus;

  @override
  int get hashCode => Object.hash(
    id,
    month,
    dueDate,
    expectedTotal,
    verifiedReceived,
    pendingTotal,
    obligatedCount,
    verifiedObligationCount,
    isCurrent,
    aggregateStatus,
  );
}

/// A period summary together with its individual member obligations.
class ContributionPeriodDetail {
  /// Summary values for the period.
  final ContributionPeriodSummary summary;

  /// Obligations in roster order.
  final List<ContributionObligation> obligations;

  /// Creates a [ContributionPeriodDetail].
  const ContributionPeriodDetail({
    required this.summary,
    required this.obligations,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ContributionPeriodDetail &&
          other.summary == summary &&
          _listEquals(other.obligations, obligations);

  @override
  int get hashCode => Object.hash(summary, Object.hashAll(obligations));
}

bool _listEquals(
  List<ContributionObligation> first,
  List<ContributionObligation> second,
) {
  if (identical(first, second)) return true;
  if (first.length != second.length) return false;
  for (var index = 0; index < first.length; index++) {
    if (first[index] != second[index]) return false;
  }
  return true;
}
