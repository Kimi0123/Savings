/// Domain entity representing an authenticated user in Broke Travelers.
library;

/// Represents an authenticated user.
///
/// Contains identity and profile attributes. Passwords are never stored or
/// exposed in this entity.
class AuthUser {
  /// Unique user identifier.
  final String id;

  /// Display name of the user.
  final String name;

  /// User email address.
  final String email;

  /// Identifier of the group this user belongs to, or null if they have not
  /// created or joined a group yet.
  final String? groupId;

  /// Creates a const [AuthUser].
  const AuthUser({
    required this.id,
    required this.name,
    required this.email,
    this.groupId,
  });

  /// Whether the user is currently associated with a savings group.
  bool get hasGroup => groupId != null && groupId!.isNotEmpty;

  /// Creates a copy of this [AuthUser] with the given fields replaced.
  AuthUser copyWith({
    String? id,
    String? name,
    String? email,
    String? groupId,
    bool clearGroupId = false,
  }) {
    return AuthUser(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      groupId: clearGroupId ? null : (groupId ?? this.groupId),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AuthUser &&
        other.id == id &&
        other.name == name &&
        other.email == email &&
        other.groupId == groupId;
  }

  @override
  int get hashCode => Object.hash(id, name, email, groupId);

  @override
  String toString() =>
      'AuthUser(id: $id, name: $name, email: $email, groupId: $groupId)';
}
