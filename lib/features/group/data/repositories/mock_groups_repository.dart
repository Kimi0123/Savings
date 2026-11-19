import '../../../../core/error/group_access_exception.dart';
import '../../../../core/error/group_creation_exception.dart';
import '../../../../core/error/group_validation_exception.dart';
import '../../../../core/error/permission_denied_exception.dart';
import '../../../../core/mock/mock_group_store.dart';
import '../../../../core/mock/mock_ledger_data.dart';
import '../../../../shared/enums/group_role.dart';
import '../../../../shared/models/money.dart';
import '../../domain/entities/group.dart';
import '../../domain/group_validators.dart';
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
      memberCount: groupData.activeRoster.length,
    );
  }

  @override
  Future<Group> createGroup({
    required String name,
    required Money monthlyContribution,
    required int dueDay,
    String? idempotencyKey,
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

  @override
  Future<Group> updateGroupSettings({
    required String groupId,
    required String name,
    required int dueDay,
  }) async {
    if (latency > Duration.zero) {
      await Future<void>.delayed(latency);
    }
    final user = currentUser?.call();
    final groupStore = store;
    final data = groups[groupId];
    if (user == null || groupStore == null || data == null) {
      throw const GroupAccessException();
    }
    final member = data.activeRoster
        .where((member) => member.userId == user.id)
        .firstOrNull;
    if (member == null) {
      throw const GroupAccessException();
    }
    if (!member.roles.contains(GroupRole.owner)) {
      throw const PermissionDeniedException();
    }
    final trimmedName = name.trim();
    if (validateGroupName(trimmedName) != null ||
        validateDueDay(dueDay) != null) {
      throw const GroupValidationException();
    }
    if (trimmedName == data.name && dueDay == data.dueDay) {
      return getGroup(groupId: groupId);
    }
    final at = (now ?? DateTime.now)();
    void audit(String field, String before, String after) =>
        groupStore.auditLog.add(
          MockAuditEntry(
            id: 'audit-${groupStore.auditLog.length + 1}',
            groupId: groupId,
            actorUserId: user.id,
            action: 'update',
            field: field,
            before: before,
            after: after,
            at: at,
          ),
        );
    if (trimmedName != data.name) {
      audit('group.name', data.name, trimmedName);
    }
    if (dueDay != data.dueDay) {
      audit('group.dueDay', '${data.dueDay}', '$dueDay');
    }
    groups[groupId] = MockGroupData(
      id: data.id,
      name: trimmedName,
      expectedPaisa: data.expectedPaisa,
      dueDay: dueDay,
      createdAt: data.createdAt,
      roster: List.of(data.roster),
      entries: List.of(data.entries),
    );
    return getGroup(groupId: groupId);
  }
}
