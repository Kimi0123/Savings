/// Roles assigned to members in a savings group.
enum GroupRole {
  /// The creator/primary administrator of the savings group.
  owner,

  /// The member responsible for managing group funds and verifying payments.
  treasurer,

  /// A regular contributing participant in the savings group.
  member;

  /// Human-readable label for this role.
  String get label {
    switch (this) {
      case GroupRole.owner:
        return 'Owner';
      case GroupRole.treasurer:
        return 'Treasurer';
      case GroupRole.member:
        return 'Member';
    }
  }
}
