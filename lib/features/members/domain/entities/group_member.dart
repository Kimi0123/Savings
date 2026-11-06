import '../../../../shared/enums/group_role.dart';
import '../../../../shared/enums/payment_status.dart';

/// Represents a member of the savings group with their assigned roles
/// and contribution status for the current active period.
class GroupMember {
  /// Unique identifier of the member.
  final String id;

  /// Plain display name of the member (without "(you)" suffix).
  final String displayName;

  /// Set of roles held by this member in the savings group.
  final Set<GroupRole> roles;

  /// Calendar date when the member joined the group.
  final DateTime joinedAt;

  /// Whether this member corresponds to the currently authenticated user.
  final bool isCurrentUser;

  /// Status of the member's payment for the active contribution period.
  final PaymentStatus currentPeriodStatus;

  /// Creates a const [GroupMember].
  const GroupMember({
    required this.id,
    required this.displayName,
    required this.roles,
    required this.joinedAt,
    required this.isCurrentUser,
    required this.currentPeriodStatus,
  });
}
