/// Riverpod providers for the notifications/updates feature.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/api/api_config.dart';
import '../../../../core/providers/clock_provider.dart';
import '../../../../core/providers/mock_group_store_provider.dart';
import '../../../../core/providers/retry_policy.dart';
import '../../../authentication/domain/entities/auth_state.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../data/repositories/api_updates_repository.dart';
import '../../data/repositories/mock_updates_repository.dart';
import '../../domain/entities/update_item.dart';
import '../../domain/repositories/updates_repository.dart';

/// Direct provider for the API-backed [UpdatesRepository].
final apiUpdatesRepositoryProvider = Provider<UpdatesRepository>((ref) {
  return ApiUpdatesRepository(client: ref.watch(apiClientProvider));
});

/// Direct provider for the mock [UpdatesRepository].
final mockUpdatesRepositoryProvider = Provider<UpdatesRepository>((ref) {
  final store = ref.watch(mockGroupStoreProvider);
  final authState = ref.watch(authControllerProvider);
  return MockUpdatesRepository(
    store: store,
    groups: store.groups,
    currentUser: () => switch (authState) {
      Authenticated(:final user) => user,
      _ => null,
    },
    now: ref.watch(clockProvider),
  );
});

/// Provider exposing the active [UpdatesRepository] instance.
final updatesRepositoryProvider = Provider<UpdatesRepository>((ref) {
  if (ref.watch(apiEnabledProvider)) {
    return ref.watch(apiUpdatesRepositoryProvider);
  }
  return ref.watch(mockUpdatesRepositoryProvider);
});

/// Auto-disposing provider fetching all update items, sorted newest first.
final updatesProvider = FutureProvider.autoDispose<List<UpdateItem>>((
  ref,
) async {
  final groupId = requireGroupId(ref);
  final repository = ref.watch(updatesRepositoryProvider);
  return repository.getUpdates(groupId: groupId);
}, retry: noAutoRetry);

/// In-memory notifier tracking which update item IDs have been read in this session.
///
/// NOT auto-disposing: read state must survive tab switches and screen rebuilds.
class ReadUpdateIdsNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() {
    ref.watch(currentUserIdProvider);
    return {};
  }

  /// Marks a single update item as read.
  void markRead(String id, {String? groupId}) {
    state = {...state, id};
    final gid = groupId ?? _safeGroupId();
    if (gid != null) {
      ref
          .read(updatesRepositoryProvider)
          .markRead(groupId: gid, ids: [id])
          .catchError((_) {});
    }
  }

  /// Marks all supplied update IDs as read.
  void markAllRead(Iterable<String> ids, {String? groupId}) {
    state = {...state, ...ids};
    final gid = groupId ?? _safeGroupId();
    if (gid != null) {
      ref
          .read(updatesRepositoryProvider)
          .markAllRead(groupId: gid)
          .catchError((_) {});
    }
  }

  String? _safeGroupId() {
    try {
      return requireGroupId(ref);
    } catch (_) {
      return null;
    }
  }
}

/// Provider holding the in-memory set of read update item IDs for this session.
final readUpdateIdsProvider =
    NotifierProvider<ReadUpdateIdsNotifier, Set<String>>(
      ReadUpdateIdsNotifier.new,
    );

/// Manages the computation and caching of the unread updates count.
///
/// Retains the last known unread count across reloads/refreshes so the bottom
/// navigation badge does not flicker to 0, while resetting to 0 on error.
class UnreadCountNotifier extends Notifier<int> {
  int _lastKnownCount = 0;

  @override
  int build() {
    final updatesAsync = ref.watch(updatesProvider);
    final readIds = ref.watch(readUpdateIdsProvider);

    return updatesAsync.when(
      data: (items) {
        _lastKnownCount = items
            .where((item) => !item.isRead && !readIds.contains(item.id))
            .length;
        return _lastKnownCount;
      },
      loading: () => _lastKnownCount,
      error: (err, stack) {
        _lastKnownCount = 0;
        return 0;
      },
    );
  }
}

/// Provider exposing the count of currently unread updates.
final unreadCountProvider = NotifierProvider<UnreadCountNotifier, int>(
  UnreadCountNotifier.new,
);
