import '../../../../core/error/group_access_exception.dart';
import '../../../../core/mock/mock_ledger_data.dart';
import '../../../../shared/models/money.dart';
import '../../domain/entities/group.dart';
import '../../domain/repositories/groups_repository.dart';

/// Mock implementation of [GroupsRepository] using in-memory mock group data.
class MockGroupsRepository implements GroupsRepository {
  /// Artificial delay simulating network latency.
  final Duration latency;

  /// In-memory group data map.
  final Map<String, MockGroupData> groups;

  /// Creates a [MockGroupsRepository].
  MockGroupsRepository({
    this.latency = const Duration(milliseconds: 400),
    Map<String, MockGroupData>? groups,
  }) : groups = groups ?? kMockGroups;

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
}
