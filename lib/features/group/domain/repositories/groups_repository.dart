import '../entities/group.dart';
import '../../../../shared/models/money.dart';

/// Contract for fetching group information.
abstract interface class GroupsRepository {
  /// Retrieves the [Group] identified by [groupId].
  ///
  /// Throws [GroupAccessException] if the group does not exist or cannot be accessed.
  Future<Group> getGroup({required String groupId});

  /// Creates a group for the authenticated session user.
  Future<Group> createGroup({
    required String name,
    required Money monthlyContribution,
    required int dueDay,
    String? idempotencyKey,
  });

  Future<Group> updateGroupSettings({
    required String groupId,
    required String name,
    required int dueDay,
  });
}
