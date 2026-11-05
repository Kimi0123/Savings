import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/mock_dashboard_repository.dart';
import '../../domain/entities/dashboard_summary.dart';
import '../../domain/repositories/dashboard_repository.dart';

/// Provider exposing the active [DashboardRepository] implementation.
final dashboardRepositoryProvider = Provider<DashboardRepository>((ref) {
  return const MockDashboardRepository();
});

/// Auto-disposing FutureProvider fetching the latest [DashboardSummary].
final dashboardSummaryProvider = FutureProvider.autoDispose<DashboardSummary>((
  ref,
) async {
  final repository = ref.watch(dashboardRepositoryProvider);
  return repository.getDashboardSummary();
});
