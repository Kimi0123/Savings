/// Riverpod providers for the notifications/updates feature.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/retry_policy.dart';
import '../../data/repositories/mock_updates_repository.dart';
import '../../domain/entities/update_item.dart';
import '../../domain/repositories/updates_repository.dart';

/// Provider exposing the active [UpdatesRepository] instance.
final updatesRepositoryProvider = Provider<UpdatesRepository>((ref) {
  return const MockUpdatesRepository();
});

/// Auto-disposing provider fetching all update items, sorted newest first.
final updatesProvider = FutureProvider.autoDispose<List<UpdateItem>>((
  ref,
) async {
  final repository = ref.watch(updatesRepositoryProvider);
  return repository.getUpdates();
}, retry: noAutoRetry);

/// In-memory notifier tracking which update item IDs have been read in this session.
///
/// NOT auto-disposing: read state must survive tab switches and screen rebuilds.
class ReadUpdateIdsNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() => {};

  /// Marks a single update item as read.
  void markRead(String id) {
    state = {...state, id};
  }

  /// Marks all supplied update IDs as read.
  void markAllRead(Iterable<String> ids) {
    state = {...state, ...ids};
  }
}

/// Provider holding the in-memory set of read update item IDs for this session.
final readUpdateIdsProvider =
    NotifierProvider<ReadUpdateIdsNotifier, Set<String>>(
      ReadUpdateIdsNotifier.new,
    );

/// Derived provider computing the count of currently-unread updates.
///
/// Returns 0 during loading or on error so the badge does not show stale data.
final unreadCountProvider = Provider<int>((ref) {
  final updatesAsync = ref.watch(updatesProvider);
  final readIds = ref.watch(readUpdateIdsProvider);
  return updatesAsync.when(
    data: (items) {
      return items
          .where((item) => !item.isRead && !readIds.contains(item.id))
          .length;
    },
    loading: () => 0,
    error: (err, stack) => 0,
  );
});
