import '../../../../core/error/group_access_exception.dart';
import '../../../../core/error/group_creation_exception.dart';
import '../../../../core/mock/mock_group_store.dart';
import '../../../../core/mock/mock_ledger_data.dart';
import '../../../../shared/enums/group_role.dart';
import '../../../../shared/models/money.dart';
import '../../domain/entities/group.dart';
import '../../../authentication/domain/entities/auth_user.dart';
import '../../domain/repositories/groups_repository.dart';

/// Mock implementation of [GroupsRepository] using in-memory mock group data.
class MockGroupsRepository implements GroupsRepository {
  /// Artificial delay simulating network latency.
  final Duration latency;

  /// In-memory group data map.
  final Map<String, MockGroupData> groups;
  final MockGroupStore? store;
  final AuthUser? Function()? currentUser;
  final DateTime Function()? now;

  /// Creates a [MockGroupsRepository].
  MockGroupsRepository({
    this.latency = const Duration(milliseconds: 400),
    Map<String, MockGroupData>? groups,
    this.store,
    this.currentUser,
    this.now,
  }) : groups = groups ?? store?.groups ?? kMockGroups;

  @override
  Future<Group> getGroup({required String groupId}) async {
    if (latency > Duration.zero) {
      await Future<void>.delayed(latency);
    }

    final groupData = groups[groupId];
    if (groupData == null) {
      throw const GroupAccessException();
    }

    return Group(
      id: groupData.id,
      name: groupData.name,
      monthlyContribution: Money.paisa(groupData.expectedPaisa),
      dueDay: groupData.dueDay,
      createdAt: groupData.createdAt,
      memberCount: groupData.roster.length,
    );
  }

  @override
  Future<Group> createGroup({
    required String name,
    required Money monthlyContribution,
    required int dueDay,
  }) async {
    if (latency > Duration.zero) {
      await Future<void>.delayed(latency);
    }
    final user = currentUser?.call();
    if (user == null) {
      throw const GroupAccessException();
    }
    final groupStore = store;
    if (groupStore == null ||
        groupStore.membershipByUserId.containsKey(user.id)) {
      throw const GroupCreationException();
    }
    final createdAt = (now ?? DateTime.now)();
    final id = groupStore.nextGroupId();
    final data = MockGroupData(
      id: id,
      name: name,
      expectedPaisa: monthlyContribution.paisa,
      dueDay: dueDay,
      createdAt: createdAt,
      entries: const [],
      roster: [
        MockRosterMember(
          id: 'm-$id-owner',
          name: user.name,
          roles: const {GroupRole.owner, GroupRole.treasurer},
          joinedAt: createdAt,
          isCurrentUser: true,
          expectedPaisa: monthlyContribution.paisa,
          userId: user.id,
        ),
      ],
    );
    groupStore.addGroup(data, ownerUserId: user.id);
    return Group(
      id: id,
      name: name,
      monthlyContribution: monthlyContribution,
      dueDay: dueDay,
      createdAt: createdAt,
      memberCount: 1,
    );
  }
}
