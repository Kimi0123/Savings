import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/clock_provider.dart';
import '../../../../core/providers/mock_group_store_provider.dart';
import '../../../../core/providers/retry_policy.dart';
import '../../../authentication/domain/entities/auth_state.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../group/presentation/providers/group_providers.dart';
import '../../data/repositories/mock_reports_repository.dart';
import '../../domain/repositories/reports_repository.dart';
import '../../domain/report_entities.dart';

final reportsRepositoryProvider = Provider<ReportsRepository>((ref) {
  final store = ref.watch(mockGroupStoreProvider);
  final authState = ref.watch(authControllerProvider);
  return MockReportsRepository(
    store: store,
    groups: store.groups,
    currentUser: () => switch (authState) {
      Authenticated(:final user) => user,
      _ => null,
    },
    now: ref.watch(clockProvider),
  );
});

/// Calendar months supported by the group's reports.
final reportMonthsProvider = FutureProvider.autoDispose<List<DateTime>>((
  ref,
) async {
  final group = await ref.watch(groupProvider.future);
  final now = ref.watch(clockProvider)();
  final months = <DateTime>[];
  for (
    var month = DateTime(group.createdAt.year, group.createdAt.month);
    !month.isAfter(DateTime(now.year, now.month));
    month = DateTime(month.year, month.month + 1)
  ) {
    months.add(month);
  }
  return months;
}, retry: noAutoRetry);

final monthlyReportProvider = FutureProvider.autoDispose
    .family<MonthlyReport, DateTime>((ref, month) async {
      final repository = ref.watch(reportsRepositoryProvider);
      return repository.getMonthlyReport(
        groupId: requireGroupId(ref),
        month: month,
      );
    }, retry: noAutoRetry);

final memberReportProvider = FutureProvider.autoDispose
    .family<MemberReport, DateTime>((ref, month) async {
      final repository = ref.watch(reportsRepositoryProvider);
      return repository.getMemberReport(
        groupId: requireGroupId(ref),
        month: month,
      );
    }, retry: noAutoRetry);
