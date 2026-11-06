import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/retry_policy.dart';
import '../../data/repositories/mock_dashboard_repository.dart';
import '../../domain/entities/dashboard_summary.dart';
import '../../domain/repositories/dashboard_repository.dart';

/// Provider exposing the active [DashboardRepository] implementation.
final dashboardRepositoryProvider = Provider<DashboardRepository>((ref) {
  return const MockDashboardRepository();
});

/// Auto-disposing FutureProvider fetching the latest [DashboardSummary].
///
/// Automatic retry is disabled so failures immediately show error states
/// without scheduling background retry timers.
final dashboardSummaryProvider = FutureProvider.autoDispose<DashboardSummary>((
  ref,
) async {
  final repository = ref.watch(dashboardRepositoryProvider);
  return repository.getDashboardSummary();
}, retry: noAutoRetry);
