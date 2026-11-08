/// Thrown when a group member lacks permission for an owner-only operation.
class PermissionDeniedException implements Exception {
  const PermissionDeniedException();

  @override
  String toString() => runtimeType.toString();
}
