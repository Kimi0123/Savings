/// Repository contract for fetching group update items.
library;

import '../entities/update_item.dart';

/// Contract for retrieving update items from any data source.
abstract interface class UpdatesRepository {
  /// Returns update items for the current group, derived per viewer and sorted newest first.
  Future<List<UpdateItem>> getUpdates({required String groupId});

  /// Marks the specified update items as read.
  Future<void> markRead({required String groupId, required List<String> ids});

  /// Marks all update items as read for the current viewer in [groupId].
  Future<void> markAllRead({required String groupId});
}
