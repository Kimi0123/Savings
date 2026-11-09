import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../shared/enums/group_role.dart';
import '../../../../shared/widgets/app_empty_state.dart';
import '../../../../shared/widgets/app_error_state.dart';
import '../../../../shared/widgets/app_status_chip.dart';
import '../../../payments/presentation/providers/payments_providers.dart';
import '../../../profile/domain/entities/user_profile.dart';
import '../../../profile/presentation/providers/profile_providers.dart';
import '../../domain/entities/contribution_period.dart';
import '../providers/contributions_providers.dart';

const _loadError =
    "We couldn't load contributions. Check your connection and try again.";

/// Displays contribution periods and the viewer's contribution history.
class ContributionsScreen extends ConsumerWidget {
  /// Creates a [ContributionsScreen].
  const ContributionsScreen({super.key});

  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(contributionPeriodsProvider);
    ref.invalidate(viewerContributionSummaryProvider);
    try {
      await Future.wait([
        ref.read(contributionPeriodsProvider.future),
        ref.read(viewerContributionSummaryProvider.future),
      ]);
    } catch (_) {
      // The providers retain the failure for the screen's fixed error state.
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final periods = ref.watch(contributionPeriodsProvider);
    final viewer = ref.watch(viewerContributionSummaryProvider);
    final profile = ref.watch(profileProvider);
    final isLoading = periods.isLoading || viewer.isLoading;
    final hasError = periods.hasError || viewer.hasError;

    return Scaffold(
      appBar: AppBar(title: const Text('Contributions')),
      body: RefreshIndicator(
        onRefresh: () => _refresh(ref),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: AppSpacing.screenPadding,
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppSpacing.authContentMaxWidth,
                ),
                child: isLoading
                    ? const _ContributionsSkeleton()
                    : hasError
                    ? AppErrorState(
                        message: _loadError,
                        onRetry: () {
                          ref.invalidate(contributionPeriodsProvider);
                          ref.invalidate(viewerContributionSummaryProvider);
                        },
                      )
                    : _ContributionsContent(
                        periods: periods.requireValue,
                        viewer: viewer.requireValue,
                        profile: profile,
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ContributionsContent extends StatelessWidget {
  final List<ContributionPeriodSummary> periods;
  final ViewerContributionSummary? viewer;
  final AsyncValue<UserProfile> profile;

  const _ContributionsContent({
    required this.periods,
    required this.viewer,
    required this.profile,
  });

  @override
  Widget build(BuildContext context) {
    if (periods.isEmpty) {
      return const AppEmptyState(
        icon: Icons.calendar_month_outlined,
        title: 'No contribution periods yet',
        message: 'Contribution periods will appear here.',
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (viewer != null) ...[
          _ViewerContributionsCard(viewer: viewer!),
          const SizedBox(height: AppSpacing.s16),
        ],
        const _MyPaymentsButton(),
        const SizedBox(height: AppSpacing.s16),
        _VerifyPaymentsButton(profile: profile),
        const SizedBox(height: AppSpacing.s16),
        for (final period in periods) ...[
          _PeriodCard(period: period),
          const SizedBox(height: AppSpacing.s12),
        ],
      ],
    );
  }
}

class _VerifyPaymentsButton extends ConsumerWidget {
  final AsyncValue<UserProfile> profile;

  const _VerifyPaymentsButton({required this.profile});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isTreasurer = profile.when(
      data: (value) => value.roles.contains(GroupRole.treasurer),
      loading: () => false,
      error: (_, _) => false,
    );
    if (!isTreasurer) return const SizedBox.shrink();

    final reviews = ref.watch(pendingReviewsProvider);
    final countLabel = reviews.when(
      data: (items) =>
          items.isEmpty ? 'Nothing waiting' : '${items.length} waiting',
      loading: () => 'Loading',
      error: (_, _) => 'Count unavailable',
    );
    return Card(
      child: Semantics(
        button: true,
        label: 'Verify payments, $countLabel',
        child: InkWell(
          onTap: () => context.push(RouteNames.verifyPaymentsPath),
          borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.s16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(
                  height: AppSpacing.minTapTarget,
                  child: Row(
                    children: [
                      Expanded(child: Text('Verify payments')),
                      Icon(Icons.chevron_right),
                    ],
                  ),
                ),
                Text(countLabel),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MyPaymentsButton extends StatelessWidget {
  const _MyPaymentsButton();

  @override
  Widget build(BuildContext context) => Card(
    child: Semantics(
      button: true,
      label: 'My payments',
      child: InkWell(
        onTap: () => context.push(RouteNames.myPaymentsPath),
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        child: const Padding(
          padding: EdgeInsets.all(AppSpacing.s16),
          child: SizedBox(
            height: AppSpacing.minTapTarget,
            child: Row(
              children: [
                Expanded(child: Text('My payments')),
                Icon(Icons.chevron_right),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _ViewerContributionsCard extends StatelessWidget {
  final ViewerContributionSummary viewer;

  const _ViewerContributionsCard({required this.viewer});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Your contributions',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.s12),
            Text('${viewer.verifiedTotal.formatted} verified'),
            if (viewer.currentStatus case final status?)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.s8),
                child: AppStatusChip(status: status),
              ),
          ],
        ),
      ),
    );
  }
}

class _PeriodCard extends StatelessWidget {
  final ContributionPeriodSummary period;

  const _PeriodCard({required this.period});

  @override
  Widget build(BuildContext context) {
    final monthTitle = DateFormat('MMMM y').format(period.month);
    final verifiedText =
        '${period.verifiedObligationCount} of ${period.obligatedCount} members verified';
    final receivedText =
        '${period.verifiedReceived.formatted} received of ${period.expectedTotal.formatted}';
    final progress = period.expectedTotal.paisa == 0
        ? 0.0
        : (period.verifiedReceived.paisa / period.expectedTotal.paisa)
              .clamp(0.0, 1.0)
              .toDouble();
    final semanticsLabel =
        '$monthTitle, ${period.aggregateStatus.label}, $verifiedText, $receivedText';

    return Semantics(
      button: true,
      label: semanticsLabel,
      child: Card(
        child: InkWell(
          onTap: () =>
              context.push(RouteNames.contributionPeriodPath(period.id)),
          borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.s16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: AppSpacing.s8,
                  runSpacing: AppSpacing.s8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      monthTitle,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    AppStatusChip(status: period.aggregateStatus),
                    if (period.isCurrent)
                      Text(
                        'Current',
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.s8),
                Text('Due ${DateFormat('d MMM y').format(period.dueDate)}'),
                const SizedBox(height: AppSpacing.s8),
                Text(verifiedText),
                const SizedBox(height: AppSpacing.s4),
                Text(receivedText),
                const SizedBox(height: AppSpacing.s8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: AppSpacing.progressBarHeight,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ContributionsSkeleton extends StatelessWidget {
  const _ContributionsSkeleton();

  @override
  Widget build(BuildContext context) {
    final placeholderColor = Theme.of(context).colorScheme.surfaceContainerHigh;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var index = 0; index < AppSpacing.skeletonRowCount; index++) ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.s16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: AppSpacing.skeletonTextWidthMedium,
                    height: AppSpacing.s16,
                    color: placeholderColor,
                  ),
                  const SizedBox(height: AppSpacing.s12),
                  Container(
                    width: AppSpacing.skeletonTextWidthShort,
                    height: AppSpacing.s12,
                    color: placeholderColor,
                  ),
                  const SizedBox(height: AppSpacing.s12),
                  const LinearProgressIndicator(),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.s12),
        ],
      ],
    );
  }
}
