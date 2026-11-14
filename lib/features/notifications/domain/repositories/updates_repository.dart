/// Repository contract for fetching group update items.
library;

import '../entities/update_item.dart';

/// Contract for retrieving update items from any data source.
abstract interface class UpdatesRepository {
  /// Returns update items for the current group, derived per viewer and sorted newest first.
  Future<List<UpdateItem>> getUpdates({required String groupId});
}
