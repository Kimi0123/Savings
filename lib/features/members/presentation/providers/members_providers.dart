import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/api/api_config.dart';
import '../../../../core/providers/clock_provider.dart';
import '../../../../core/providers/mock_group_store_provider.dart';
import '../../../../core/providers/retry_policy.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../authentication/domain/entities/auth_state.dart';
import '../../../dashboard/presentation/providers/dashboard_providers.dart';
import '../../../group/presentation/providers/group_providers.dart';
import '../../../profile/presentation/providers/profile_providers.dart';
import '../../data/repositories/api_members_repository.dart';
import '../../data/repositories/mock_members_repository.dart';
import '../../domain/entities/group_member.dart';
import '../../domain/entities/member_detail.dart';
import '../../domain/repositories/members_repository.dart';

/// Direct provider for the API-backed [MembersRepository].
final apiMembersRepositoryProvider = Provider<MembersRepository>((ref) {
  return ApiMembersRepository(client: ref.watch(apiClientProvider));
});

/// Provider exposing the active [MembersRepository] implementation.
final membersRepositoryProvider = Provider<MembersRepository>((ref) {
  final apiEnabled = ref.watch(apiEnabledProvider);
  if (apiEnabled) {
    return ref.watch(apiMembersRepositoryProvider);
  }
  final userId = ref.watch(currentUserIdProvider);
  return MockMembersRepository(
    groups: ref.watch(mockGroupStoreProvider).groups,
    currentUserId: () => userId,
    store: ref.watch(mockGroupStoreProvider),
    currentUser: () => switch (ref.read(authControllerProvider)) {
      Authenticated(:final user) => user,
      _ => null,
    },
    now: ref.watch(clockProvider),
  );
});

/// Auto-disposing provider fetching the list of group members in roster order.
final membersProvider = FutureProvider.autoDispose<List<GroupMember>>((
  ref,
) async {
  final groupId = requireGroupId(ref);
  final repository = ref.watch(membersRepositoryProvider);
  return repository.getMembers(groupId: groupId);
}, retry: noAutoRetry);

/// Auto-disposing family provider fetching details for a member identified by their id.
final memberDetailProvider = FutureProvider.autoDispose
    .family<MemberDetail?, String>((ref, memberId) async {
      final groupId = requireGroupId(ref);
      final repository = ref.watch(membersRepositoryProvider);
      return repository.getMemberDetail(groupId: groupId, memberId: memberId);
    }, retry: noAutoRetry);

/// Coordinates owner-only member changes and invalidates affected views.
class MemberManagementController extends Notifier<bool> {
  @override
  bool build() => false;

  Future<void> setTreasurerRole({
    required String memberId,
    required bool isTreasurer,
  }) => _run(
    memberId,
    () => ref
        .read(membersRepositoryProvider)
        .setTreasurerRole(
          groupId: requireGroupId(ref),
          memberId: memberId,
          isTreasurer: isTreasurer,
        ),
  );

  Future<void> removeMember(String memberId) => _run(
    memberId,
    () => ref
        .read(membersRepositoryProvider)
        .removeMember(groupId: requireGroupId(ref), memberId: memberId),
  );

  Future<void> _run(String memberId, Future<void> Function() action) async {
    if (state) return;
    state = true;
    try {
      await action();
      ref.invalidate(membersProvider);
      ref.invalidate(memberDetailProvider(memberId));
      ref.invalidate(dashboardSummaryProvider);
      ref.invalidate(profileProvider);
      ref.invalidate(groupProvider);
    } finally {
      if (ref.mounted) state = false;
    }
  }
}

final memberManagementControllerProvider =
    NotifierProvider<MemberManagementController, bool>(
      MemberManagementController.new,
    );
