import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/api/api_config.dart';
import '../../../../core/providers/mock_group_store_provider.dart';
import '../../../../core/providers/clock_provider.dart';
import '../../../../core/providers/retry_policy.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../authentication/domain/entities/auth_state.dart';
import '../../../dashboard/presentation/providers/dashboard_providers.dart';
import '../../../notifications/presentation/providers/updates_providers.dart';
import '../../../profile/presentation/providers/profile_providers.dart';
import '../../data/repositories/api_groups_repository.dart';
import '../../data/repositories/mock_groups_repository.dart';
import '../../domain/entities/group.dart';
import '../../domain/repositories/groups_repository.dart';

/// Direct provider for the API-backed [GroupsRepository].
final apiGroupsRepositoryProvider = Provider<GroupsRepository>((ref) {
  return ApiGroupsRepository(client: ref.watch(apiClientProvider));
});

/// Provider exposing the active [GroupsRepository] implementation.
final groupsRepositoryProvider = Provider<GroupsRepository>((ref) {
  final apiEnabled = ref.watch(apiEnabledProvider);
  if (apiEnabled) {
    return ref.watch(apiGroupsRepositoryProvider);
  }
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

class UpdateGroupSettingsController extends Notifier<bool> {
  @override
  bool build() => false;
  Future<void> update({required String name, required int dueDay}) async {
    if (state) {
      return;
    }
    state = true;
    try {
      await ref
          .read(groupsRepositoryProvider)
          .updateGroupSettings(
            groupId: requireGroupId(ref),
            name: name,
            dueDay: dueDay,
          );
      ref.invalidate(groupProvider);
      ref.invalidate(profileProvider);
      ref.invalidate(dashboardSummaryProvider);
      ref.invalidate(updatesProvider);
    } finally {
      if (ref.mounted) {
        state = false;
      }
    }
  }
}

final updateGroupSettingsControllerProvider =
    NotifierProvider<UpdateGroupSettingsController, bool>(
      UpdateGroupSettingsController.new,
    );
