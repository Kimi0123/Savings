import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/clock_provider.dart';
import '../../../../core/providers/mock_group_store_provider.dart';
import '../../../../core/providers/retry_policy.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../authentication/domain/entities/auth_state.dart';
import '../../data/repositories/mock_members_repository.dart';
import '../../domain/entities/group_member.dart';
import '../../domain/entities/member_detail.dart';
import '../../domain/repositories/members_repository.dart';

/// Provider exposing the active [MembersRepository] implementation.
final membersRepositoryProvider = Provider<MembersRepository>((ref) {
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
