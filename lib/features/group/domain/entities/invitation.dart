/// Lifecycle state of a group invitation.
enum InvitationStatus {
  pending,
  accepted,
  revoked,
  expired;

  String get label => switch (this) {
    pending => 'Pending',
    accepted => 'Accepted',
    revoked => 'Revoked',
    expired => 'Expired',
  };
}

/// A single-use invitation credential for joining a group.
class Invitation {
  final String id;
  final String groupId;
  final String code;
  final InvitationStatus status;
  final DateTime createdAt;
  final DateTime expiresAt;

  const Invitation({
    required this.id,
    required this.groupId,
    required this.code,
    required this.status,
    required this.createdAt,
    required this.expiresAt,
  });

  @override
  bool operator ==(Object other) =>
      other is Invitation &&
      other.id == id &&
      other.groupId == groupId &&
      other.code == code &&
      other.status == status &&
      other.createdAt == createdAt &&
      other.expiresAt == expiresAt;

  @override
  int get hashCode =>
      Object.hash(id, groupId, code, status, createdAt, expiresAt);

  @override
  String toString() =>
      'Invitation(id: $id, groupId: $groupId, status: $status)';
}
