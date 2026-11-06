import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../mock/mock_group_store.dart';

/// Shared mock group store for the local-only data layer.
final mockGroupStoreProvider = Provider<MockGroupStore>(
  (ref) => MockGroupStore(),
);
