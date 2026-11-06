import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/mock_group_store_provider.dart';
import '../../../../core/providers/clock_provider.dart';
import '../../../../core/providers/retry_policy.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../authentication/domain/entities/auth_state.dart';
import '../../data/repositories/mock_groups_repository.dart';
import '../../domain/entities/group.dart';
import '../../domain/repositories/groups_repository.dart';

/// Provider exposing the active [GroupsRepository] implementation.
final groupsRepositoryProvider = Provider<GroupsRepository>((ref) {
  final store = ref.watch(mockGroupStoreProvider);
  return MockGroupsRepository(
    groups: store.groups,
    store: store,
    currentUser: () => switch (ref.read(authControllerProvider)) {
      Authenticated(:final user) => user,
      _ => null,
    },
    now: ref.watch(clockProvider),
  );
});

/// Auto-disposing provider fetching the active group details for the current session.
final groupProvider = FutureProvider.autoDispose<Group>((ref) async {
  final groupId = requireGroupId(ref);
  final repository = ref.watch(groupsRepositoryProvider);
  return repository.getGroup(groupId: groupId);
}, retry: noAutoRetry);
