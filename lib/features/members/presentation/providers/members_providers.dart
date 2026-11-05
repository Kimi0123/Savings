import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/retry_policy.dart';
import '../../data/repositories/mock_members_repository.dart';
import '../../domain/entities/group_member.dart';
import '../../domain/entities/member_detail.dart';
import '../../domain/repositories/members_repository.dart';

/// Provider exposing the active [MembersRepository] implementation.
final membersRepositoryProvider = Provider<MembersRepository>((ref) {
  return const MockMembersRepository();
});

/// Auto-disposing provider fetching the list of group members in roster order.
final membersProvider = FutureProvider.autoDispose<List<GroupMember>>((
  ref,
) async {
  final repository = ref.watch(membersRepositoryProvider);
  return repository.getMembers();
}, retry: noAutoRetry);

/// Auto-disposing family provider fetching details for a member identified by their id.
final memberDetailProvider = FutureProvider.autoDispose
    .family<MemberDetail?, String>((ref, memberId) async {
      final repository = ref.watch(membersRepositoryProvider);
      return repository.getMemberDetail(memberId);
    }, retry: noAutoRetry);
