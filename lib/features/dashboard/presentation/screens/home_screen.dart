import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../app/routes/route_names.dart';
import '../../../../shared/widgets/app_error_state.dart';
import '../../../approvals/presentation/providers/approvals_providers.dart';
import '../providers/dashboard_providers.dart';
import '../widgets/balance_card.dart';
import '../widgets/contribution_progress_card.dart';
import '../widgets/dashboard_skeleton.dart';
import '../widgets/member_payment_status_list.dart';
import '../widgets/recent_activity_card.dart';
import '../widgets/savings_growth_chart.dart';
import '../widgets/upcoming_deadlines_card.dart';

/// Primary dashboard screen representing the Home tab.
class HomeScreen extends ConsumerWidget {
  /// Creates a const [HomeScreen].
  const HomeScreen({super.key});

  Future<void> _handleRefresh(WidgetRef ref) async {
    ref.invalidate(dashboardSummaryProvider);
    try {
      await ref.read(dashboardSummaryProvider.future);
    } catch (_) {
      // Errors will be captured and presented by AsyncValue.when
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summaryAsync = ref.watch(dashboardSummaryProvider);
    final appBarTitle = summaryAsync.value?.groupName ?? 'Home';

    return Scaffold(
      appBar: AppBar(title: Text(appBarTitle)),
      body: RefreshIndicator(
        onRefresh: () => _handleRefresh(ref),
        child: summaryAsync.when(
          loading: () => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: AppSpacing.screenPadding,
            children: const [DashboardSkeleton()],
          ),
          error: (error, _) => LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: AppSpacing.screenPadding,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: constraints.maxHeight - AppSpacing.s32,
                  ),
                  child: Center(
                    child: AppErrorState(
                      message:
                          "We couldn't load your group's data. Check your connection and try again.",
                      onRetry: () => ref.invalidate(dashboardSummaryProvider),
                    ),
                  ),
                ),
              );
            },
          ),
          data: (summary) => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: AppSpacing.screenPadding,
            children: [
              BalanceCard(
                verifiedBalance: summary.verifiedBalance,
                pendingAmount: summary.pendingAmount,
                lastReconciledAt: summary.lastReconciledAt,
                lastReconciliationDifference:
                    summary.lastReconciliationDifference,
              ),
              const SizedBox(height: AppSpacing.s16),
              SavingsGrowthChart(points: summary.balanceHistory),
              const SizedBox(height: AppSpacing.s16),
              ContributionProgressCard(summary: summary),
              const SizedBox(height: AppSpacing.s16),
              MemberPaymentStatusList(members: summary.members),
              const SizedBox(height: AppSpacing.s16),
              UpcomingDeadlinesCard(deadlines: summary.upcomingDeadlines),
              const SizedBox(height: AppSpacing.s16),
              const _ApprovalsCard(),
              const SizedBox(height: AppSpacing.s16),
              RecentActivityCard(items: summary.recentActivity),
            ],
          ),
        ),
      ),
    );
  }
}

class _ApprovalsCard extends ConsumerWidget {
  const _ApprovalsCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final approvals = ref.watch(approvalsProvider);
    final openCount = approvals.whenOrNull(
      data: (requests) =>
          requests.where((request) => request.status.name == 'open').length,
    );
    return Semantics(
      button: true,
      hint: 'opens approvals',
      child: Card(
        child: InkWell(
          onTap: () => context.push(RouteNames.approvalsPath),
          borderRadius: BorderRadius.circular(AppSpacing.s12),
          child: Padding(
            padding: AppSpacing.screenPadding,
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Approvals',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      if (openCount != null)
                        Text(
                          openCount == 0
                              ? 'No open requests'
                              : '$openCount open',
                        ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
