import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/mock_group_store_provider.dart';
import '../../../../core/providers/retry_policy.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../data/repositories/mock_dashboard_repository.dart';
import '../../domain/entities/dashboard_summary.dart';
import '../../domain/repositories/dashboard_repository.dart';

/// Provider exposing the active [DashboardRepository] implementation.
final dashboardRepositoryProvider = Provider<DashboardRepository>((ref) {
  final store = ref.watch(mockGroupStoreProvider);
  final userId = ref.watch(currentUserIdProvider);
  return MockDashboardRepository(
    store: store,
    groups: store.groups,
    currentUserId: () => userId,
  );
});

/// Auto-disposing FutureProvider fetching the latest [DashboardSummary].
///
/// Automatic retry is disabled so failures immediately show error states
/// without scheduling background retry timers.
final dashboardSummaryProvider = FutureProvider.autoDispose<DashboardSummary>((
  ref,
) async {
  final groupId = requireGroupId(ref);
  final repository = ref.watch(dashboardRepositoryProvider);
  return repository.getDashboardSummary(groupId: groupId);
}, retry: noAutoRetry);
