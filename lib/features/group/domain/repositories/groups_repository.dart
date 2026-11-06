import '../entities/group.dart';

/// Contract for fetching group information.
abstract interface class GroupsRepository {
  /// Retrieves the [Group] identified by [groupId].
  ///
  /// Throws [GroupAccessException] if the group does not exist or cannot be accessed.
  Future<Group> getGroup({required String groupId});
}
