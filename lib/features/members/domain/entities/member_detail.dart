import '../../../../shared/enums/payment_status.dart';
import '../../../../shared/models/money.dart';
import 'group_member.dart';

/// A record of a member's contribution for a specific calendar month.
class MemberContributionRecord {
  /// First day of the calendar month for this contribution cycle.
  final DateTime month;

  /// Expected contribution amount for the month.
  final Money expected;

  /// Amount paid towards this contribution cycle (zero if nothing recorded).
  final Money paid;

  /// Payment status for this contribution cycle.
  final PaymentStatus status;

  /// Calendar date when the payment was recorded, if any entry exists.
  final DateTime? recordedAt;

  /// Creates a const [MemberContributionRecord].
  const MemberContributionRecord({
    required this.month,
    required this.expected,
    required this.paid,
    required this.status,
    this.recordedAt,
  });
}

/// Detailed profile and historical contribution summary for a specific group member.
class MemberDetail {
  /// The member's profile and current-period overview.
  final GroupMember member;

  /// Cumulative sum of verified contributions recorded for this member.
  final Money verifiedTotal;

  /// Sum of contributions submitted by this member awaiting verification.
  final Money pendingTotal;

  /// Total number of monthly periods where this member's contribution is verified.
  final int verifiedMonthCount;

  /// Chronological contribution records, newest month first.
  final List<MemberContributionRecord> history;

  /// Creates a const [MemberDetail].
  const MemberDetail({
    required this.member,
    required this.verifiedTotal,
    required this.pendingTotal,
    required this.verifiedMonthCount,
    required this.history,
  });
}
