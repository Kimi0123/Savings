/// Thrown when a group settings update fails server-side validation.
class GroupValidationException implements Exception {
  const GroupValidationException();
  @override
  String toString() => runtimeType.toString();
}
