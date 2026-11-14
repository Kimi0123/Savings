import '../../../../shared/enums/payment_status.dart';
import '../../../../shared/models/money.dart';
import 'activity_item.dart';
import 'balance_history_point.dart';
import 'upcoming_deadline.dart';

/// Represents a member''s payment status for a specific contribution period.
class MemberPaymentStatus {
  /// Unique identifier of the group member.
  final String memberId;

  /// Display name of the group member.
  final String displayName;

  /// The contribution amount expected from this member for the period.
  final Money expectedAmount;

  /// The current state of the member''s payment submission.
  final PaymentStatus status;

  /// Creates a const [MemberPaymentStatus].
  const MemberPaymentStatus({
    required this.memberId,
    required this.displayName,
    required this.expectedAmount,
    required this.status,
  });
}

/// Comprehensive summary snapshot of group dashboard financial metrics.
class DashboardSummary {
  /// Name of the savings group.
  final String groupName;

  /// Starting date of the active contribution period (first day of the month).
  final DateTime periodStart;

  /// Due date for member contributions for the active period.
  final DateTime dueDate;

  /// The verified group balance recorded in ledger entries.
  final Money verifiedBalance;

  /// Sum of payments pending admin verification (excluded from verified balance).
  final Money pendingAmount;

  /// Group savings target for the active period.
  final Money monthlyTarget;

  /// Verified contributions accumulated in the active period.
  final Money verifiedThisPeriod;

  /// Member statuses for the active period.
  final List<MemberPaymentStatus> members;

  /// The five most recent activity entries, newest first (pending included).
  final List<ActivityItem> recentActivity;

  /// Upcoming contribution deadlines ordered by due date ascending.
  final List<UpcomingDeadline> upcomingDeadlines;

  /// Month-end verified balance history, oldest month first.
  ///
  /// Used to render the savings growth chart. Only verified entries contribute;
  /// pending entries are excluded. The last point may be a current-month
  /// "to date" value when [isCurrentMonth] is true.
  final List<BalanceHistoryPoint> balanceHistory;

  /// Date of the latest bank reconciliation, when one has been recorded.
  final DateTime? lastReconciledAt;

  /// Bank balance minus recorded balance for the latest reconciliation.
  final Money? lastReconciliationDifference;

  /// Creates a [DashboardSummary].
  const DashboardSummary({
    required this.groupName,
    required this.periodStart,
    required this.dueDate,
    required this.verifiedBalance,
    required this.pendingAmount,
    required this.monthlyTarget,
    required this.verifiedThisPeriod,
    required this.members,
    required this.recentActivity,
    required this.upcomingDeadlines,
    required this.balanceHistory,
    this.lastReconciledAt,
    this.lastReconciliationDifference,
  });

  /// Count of members whose contribution has been verified for this period.
  int get verifiedMemberCount =>
      members.where((m) => m.status == PaymentStatus.verified).length;

  /// Total number of members contributing in this group.
  int get totalMemberCount => members.length;

  /// Remaining amount needed to meet the monthly group target (never below zero).
  Money get remainingToTarget {
    final diff = monthlyTarget - verifiedThisPeriod;
    return diff.isNegative ? const Money.zero() : diff;
  }
}
