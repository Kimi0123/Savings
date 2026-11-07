/// Mock data; replaced by an API-backed repository later.
library;

import '../../../../core/error/group_access_exception.dart';
import '../../../../core/mock/mock_ledger_data.dart';
import '../../../../shared/enums/group_role.dart';
import '../../../../shared/models/money.dart';
import '../../domain/entities/user_profile.dart';
import '../../domain/repositories/profile_repository.dart';

/// In-memory mock implementation of [ProfileRepository] deriving all profile
/// data from the canonical mock roster and ledger constants.
class MockProfileRepository implements ProfileRepository {
  /// Simulated latency before completing queries.
  final Duration latency;

  /// In-memory group data map.
  final Map<String, MockGroupData> groups;
  final String? Function()? currentUserId;

  /// Creates a [MockProfileRepository].
  MockProfileRepository({
    this.latency = const Duration(milliseconds: 400),
    Map<String, MockGroupData>? groups,
    String? Function()? currentUserId,
  }) : groups = groups ?? kMockGroups,
       currentUserId = currentUserId ?? (() => 'u-demo');

  @override
  Future<UserProfile> getProfile({required String groupId}) async {
    if (latency > Duration.zero) {
      await Future<void>.delayed(latency);
    }

    final groupData = groups[groupId];
    if (groupData == null) {
      throw const GroupAccessException();
    }

    final viewerId = currentUserId?.call();
    final matches = groupData.activeRoster
        .where((m) => m.userId == viewerId)
        .toList();
    if (viewerId == null || matches.isEmpty) throw const GroupAccessException();
    final currentUser = matches.single;

    return UserProfile(
      name: currentUser.name,
      roles: Set<GroupRole>.unmodifiable(currentUser.roles),
      groupName: groupData.name,
      monthlyContribution: Money.paisa(groupData.expectedPaisa),
      dueDay: groupData.dueDay,
      memberCount: groupData.activeRoster.length,
      memberSince: currentUser.joinedAt,
    );
  }
}
