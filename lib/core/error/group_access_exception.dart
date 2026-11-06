/// Exception thrown when a user or session attempts to access an unauthorized or unknown group.
library;

/// Thrown when the session cannot access the requested group (server will return 403/404).
///
/// Contains no group ID, user ID, or sensitive details in toString or exception state.
class GroupAccessException implements Exception {
  /// Creates a const [GroupAccessException].
  const GroupAccessException();

  @override
  String toString() => 'GroupAccessException';
}
