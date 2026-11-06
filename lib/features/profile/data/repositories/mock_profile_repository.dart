/// Mock data; replaced by an API-backed repository later.
library;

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

  /// Creates a [MockProfileRepository].
  const MockProfileRepository({
    this.latency = const Duration(milliseconds: 400),
  });

  @override
  Future<UserProfile> getProfile() async {
    await Future<void>.delayed(latency);

    final currentUser = kMockRoster.firstWhere((m) => m.isCurrentUser);

    return UserProfile(
      name: currentUser.name,
      roles: Set<GroupRole>.unmodifiable(currentUser.roles),
      groupName: 'Himalayan Crew',
      monthlyContribution: Money.paisa(currentUser.expectedPaisa),
      dueDay: kMockDueDate.day,
      memberCount: kMockRoster.length,
      memberSince: currentUser.joinedAt,
    );
  }
}
