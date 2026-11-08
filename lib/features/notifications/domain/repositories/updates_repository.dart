/// Repository contract for fetching group update items.
library;

import '../entities/update_item.dart';

/// Contract for retrieving update items from any data source.
abstract interface class UpdatesRepository {
  /// Returns all update items for the current group, unsorted.
  Future<List<UpdateItem>> getUpdates({required String groupId});
}
