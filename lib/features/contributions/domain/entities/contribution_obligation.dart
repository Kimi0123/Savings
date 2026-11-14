import '../../../../shared/enums/payment_status.dart';
import '../../../../shared/models/money.dart';

/// A member's obligation and recorded contribution for one period.
class ContributionObligation {
  /// Unique roster entry for the obligated member.
  final String memberId;

  /// Member name as recorded in the group roster.
  final String memberName;

  /// Whether this obligation belongs to the authenticated viewer.
  final bool isCurrentUser;

  /// Amount expected from the member for this period.
  final Money expected;

  /// Latest verified or pending amount recorded for this period.
  final Money paid;

  /// Status derived from the member's latest contribution entry.
  final PaymentStatus status;

  /// Date of the latest contribution entry, if one exists.
  final DateTime? recordedAt;

  /// Creates a [ContributionObligation].
  const ContributionObligation({
    required this.memberId,
    required this.memberName,
    required this.isCurrentUser,
    required this.expected,
    required this.paid,
    required this.status,
    required this.recordedAt,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ContributionObligation &&
          other.memberId == memberId &&
          other.memberName == memberName &&
          other.isCurrentUser == isCurrentUser &&
          other.expected == expected &&
          other.paid == paid &&
          other.status == status &&
          other.recordedAt == recordedAt;

  @override
  int get hashCode => Object.hash(
    memberId,
    memberName,
    isCurrentUser,
    expected,
    paid,
    status,
    recordedAt,
  );
}
