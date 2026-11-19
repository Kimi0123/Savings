import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/api/api_config.dart';
import '../../../../core/api/api_exception.dart';
import '../../../../core/api/idempotency_tracker.dart';
import '../../../../core/providers/clock_provider.dart';
import '../../../../core/providers/mock_group_store_provider.dart';
import '../../../../core/providers/retry_policy.dart';
import '../../../authentication/domain/entities/auth_state.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../group/presentation/providers/group_providers.dart';
import '../../../dashboard/presentation/providers/dashboard_providers.dart';
import '../../../notifications/presentation/providers/updates_providers.dart';
import '../../data/repositories/api_reconciliation_repository.dart';
import '../../data/repositories/api_reports_repository.dart';
import '../../data/repositories/mock_reports_repository.dart';
import '../../domain/repositories/reports_repository.dart';
import '../../domain/report_entities.dart';
import '../../../../shared/enums/activity_kind.dart';
import '../../../../shared/models/money.dart';
import '../../data/repositories/mock_reconciliation_repository.dart';
import '../../domain/reconciliation.dart';
import '../../domain/repositories/reconciliation_repository.dart';

/// Direct provider for the API-backed [ReportsRepository].
final apiReportsRepositoryProvider = Provider<ReportsRepository>((ref) {
  return ApiReportsRepository(client: ref.watch(apiClientProvider));
});

/// Direct provider for the mock [ReportsRepository].
final mockReportsRepositoryProvider = Provider<ReportsRepository>((ref) {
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

final reportsRepositoryProvider = Provider<ReportsRepository>((ref) {
  if (ref.watch(apiEnabledProvider)) {
    return ref.watch(apiReportsRepositoryProvider);
  }
  return ref.watch(mockReportsRepositoryProvider);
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

final reportYearsProvider = FutureProvider.autoDispose<List<DateTime>>((
  ref,
) async {
  final months = await ref.watch(reportMonthsProvider.future);
  final years = <int>{for (final month in months) month.year}.toList()..sort();
  return [for (final year in years) DateTime(year)];
}, retry: noAutoRetry);

final annualReportProvider = FutureProvider.autoDispose
    .family<AnnualReport, DateTime>((ref, year) async {
      final repository = ref.watch(reportsRepositoryProvider);
      final now = ref.watch(clockProvider)();
      return repository.getAnnualReport(
        groupId: requireGroupId(ref),
        year: year.year,
        lastMonth: DateTime(year.year, year.year == now.year ? now.month : 12),
      );
    }, retry: noAutoRetry);

final outflowReportProvider = FutureProvider.autoDispose
    .family<OutflowReport, ({int year, ActivityKind kind})>((ref, args) async {
      final repository = ref.watch(reportsRepositoryProvider);
      return repository.getOutflowReport(
        groupId: requireGroupId(ref),
        year: args.year,
        kind: args.kind,
      );
    }, retry: noAutoRetry);

/// Direct provider for the API-backed [ReconciliationRepository].
final apiReconciliationRepositoryProvider = Provider<ReconciliationRepository>((
  ref,
) {
  return ApiReconciliationRepository(client: ref.watch(apiClientProvider));
});

/// Direct provider for the mock [ReconciliationRepository].
final mockReconciliationRepositoryProvider = Provider<ReconciliationRepository>(
  (ref) {
    final store = ref.watch(mockGroupStoreProvider);
    final authState = ref.watch(authControllerProvider);
    return MockReconciliationRepository(
      store: store,
      currentUser: () => switch (authState) {
        Authenticated(:final user) => user,
        _ => null,
      },
      now: ref.watch(clockProvider),
    );
  },
);

final reconciliationRepositoryProvider = Provider<ReconciliationRepository>((
  ref,
) {
  if (ref.watch(apiEnabledProvider)) {
    return ref.watch(apiReconciliationRepositoryProvider);
  }
  return ref.watch(mockReconciliationRepositoryProvider);
});

final reconciliationsProvider =
    FutureProvider.autoDispose<List<Reconciliation>>((ref) async {
      final repository = ref.watch(reconciliationRepositoryProvider);
      return repository.getReconciliations(groupId: requireGroupId(ref));
    }, retry: noAutoRetry);

final recordedBalanceProvider = FutureProvider.autoDispose
    .family<Money, DateTime>((ref, date) async {
      final repository = ref.watch(reconciliationRepositoryProvider);
      return repository.getRecordedBalance(
        groupId: requireGroupId(ref),
        date: date,
      );
    }, retry: noAutoRetry);

class RecordReconciliationController extends Notifier<bool> {
  final _slot = IdempotencySlot();

  @override
  bool build() => false;

  Future<void> record({
    required DateTime statementDate,
    required Money bankBalance,
    String? note,
    String? idempotencyKey,
  }) async {
    if (state) return;
    state = true;
    final fingerprint =
        '${statementDate.year}-${statementDate.month}-${statementDate.day}|${bankBalance.paisa}|${note?.trim() ?? ''}';
    final key = idempotencyKey ?? _slot.getOrCreateKey(fingerprint);
    try {
      await ref
          .read(reconciliationRepositoryProvider)
          .recordReconciliation(
            groupId: requireGroupId(ref),
            statementDate: statementDate,
            bankBalance: bankBalance,
            note: note,
            idempotencyKey: key,
          );
      _slot.reset();
      if (ref.mounted) {
        ref.invalidate(reconciliationsProvider);
        ref.invalidate(recordedBalanceProvider);
        ref.invalidate(dashboardSummaryProvider);
        ref.invalidate(updatesProvider);
      }
    } on ApiException catch (e) {
      if (isUnknownOutcome(e)) {
        _slot.onUnknownOutcome();
      } else {
        _slot.reset();
      }
      rethrow;
    } catch (_) {
      _slot.reset();
      rethrow;
    } finally {
      if (ref.mounted) state = false;
    }
  }
}

final recordReconciliationControllerProvider =
    NotifierProvider<RecordReconciliationController, bool>(
      RecordReconciliationController.new,
    );
