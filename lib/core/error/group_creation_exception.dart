/// Thrown when a group cannot be created for the current session.
class GroupCreationException implements Exception {
  /// Creates a const [GroupCreationException].
  const GroupCreationException();

  @override
  String toString() => 'GroupCreationException';
}
