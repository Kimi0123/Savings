/// Domain entity representing a user's profile within a savings group.
library;

import '../../../../shared/enums/group_role.dart';
import '../../../../shared/models/money.dart';

/// Immutable snapshot of the logged-in user's profile and group membership.
class UserProfile {
  /// The member's display name.
  final String name;

  /// Set of roles held by this member within the group.
  final Set<GroupRole> roles;

  /// Name of the savings group.
  final String groupName;

  /// The expected monthly contribution amount for this member.
  final Money monthlyContribution;

  /// Day of the month on which contributions are due (1–31).
  final int dueDay;

  /// Total number of members currently in the group.
  final int memberCount;

  /// The date on which this member joined the group.
  final DateTime memberSince;

  /// Creates a [UserProfile].
  const UserProfile({
    required this.name,
    required this.roles,
    required this.groupName,
    required this.monthlyContribution,
    required this.dueDay,
    required this.memberCount,
    required this.memberSince,
  });

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! UserProfile) return false;
    return other.name == name &&
        _setsEqual(other.roles, roles) &&
        other.groupName == groupName &&
        other.monthlyContribution == monthlyContribution &&
        other.dueDay == dueDay &&
        other.memberCount == memberCount &&
        other.memberSince == memberSince;
  }

  static bool _setsEqual(Set<GroupRole> a, Set<GroupRole> b) {
    if (a.length != b.length) return false;
    return a.every(b.contains);
  }

  @override
  int get hashCode => Object.hash(
    name,
    Object.hashAll(roles.toList()..sort((a, b) => a.index.compareTo(b.index))),
    groupName,
    monthlyContribution,
    dueDay,
    memberCount,
    memberSince,
  );

  @override
  String toString() =>
      'UserProfile(name: $name, roles: $roles, groupName: $groupName)';
}
