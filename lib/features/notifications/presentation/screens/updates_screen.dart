import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/providers/clock_provider.dart';
import '../../../../shared/widgets/app_empty_state.dart';
import '../../../../shared/widgets/app_error_state.dart';
import '../../domain/entities/update_item.dart';
import '../providers/updates_providers.dart';
import '../widgets/update_kind_icon.dart';

/// Screen presenting the list of group updates and announcements.
class UpdatesScreen extends ConsumerWidget {
  /// Creates a const [UpdatesScreen].
  const UpdatesScreen({super.key});

  Future<void> _handleRefresh(WidgetRef ref) async {
    ref.invalidate(updatesProvider);
    try {
      await ref.read(updatesProvider.future);
    } catch (_) {
      // AsyncValue.when handles the error state cleanly.
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final updatesAsync = ref.watch(updatesProvider);
    final unreadCount = ref.watch(unreadCountProvider);
    final now = ref.watch(clockProvider)();

    return Scaffold(
      appBar: AppBar(
        title: MediaQuery.withClampedTextScaling(
          maxScaleFactor: AppSpacing.textScaleAdaptiveThreshold,
          child: const Text('Updates'),
        ),
        actions: [
          if (unreadCount > 0)
            MediaQuery.withClampedTextScaling(
              maxScaleFactor: AppSpacing.textScaleAdaptiveThreshold,
              child: TextButton(
                onPressed: () {
                  // Access the data value safely via switch.
                  final asyncValue = updatesAsync;
                  if (asyncValue is AsyncData<List<UpdateItem>>) {
                    ref
                        .read(readUpdateIdsProvider.notifier)
                        .markAllRead(
                          asyncValue.value.map((UpdateItem e) => e.id),
                        );
                  }
                },
                child: const Text('Mark all read'),
              ),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => _handleRefresh(ref),
        child: updatesAsync.when(
          loading: () => const _UpdatesSkeleton(),
          error: (err, stack) => LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: SizedBox(
                height: constraints.maxHeight,
                child: AppErrorState(
                  message:
                      "We couldn't load your updates. Check your connection and try again.",
                  onRetry: () => ref.invalidate(updatesProvider),
                ),
              ),
            ),
          ),
          data: (items) {
            if (items.isEmpty) {
              return LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  child: SizedBox(
                    height: constraints.maxHeight,
                    child: const AppEmptyState(
                      icon: LucideIcons.bell,
                      title: 'No updates yet',
                      message: 'Announcements and reminders will appear here.',
                    ),
                  ),
                ),
              );
            }
            final readIds = ref.watch(readUpdateIdsProvider);
            return ListView.separated(
              itemCount: items.length,
              separatorBuilder: (context, index) =>
                  const Divider(height: AppSpacing.dividerHeight),
              itemBuilder: (context, index) {
                final item = items[index];
                final isEffectivelyRead =
                    item.isRead || readIds.contains(item.id);
                return _UpdateRow(
                  item: item,
                  isRead: isEffectivelyRead,
                  now: now,
                  onTap: () {
                    if (!isEffectivelyRead) {
                      ref
                          .read(readUpdateIdsProvider.notifier)
                          .markRead(item.id);
                    }
                    _navigateToTarget(context, item.target);
                  },
                );
              },
            );
          },
        ),
      ),
    );
  }

  void _navigateToTarget(BuildContext context, UpdateTarget target) {
    try {
      switch (target) {
        case UpdateTargetPayments():
          context.push(RouteNames.myPaymentsPath);
        case UpdateTargetVerifyPayments():
          context.push(RouteNames.verifyPaymentsPath);
        case UpdateTargetApprovalDetail(:final approvalId):
          context.push(RouteNames.approvalDetailPath(approvalId));
        case UpdateTargetReconciliation():
          context.push(RouteNames.reconciliationPath);
        case UpdateTargetContributions():
          context.push(RouteNames.contributionsPath);
        case UpdateTargetNone():
          break;
      }
    } catch (_) {
      // In case route navigation cannot be performed or permissions changed.
    }
  }
}

/// A single update row in the updates list.
class _UpdateRow extends StatelessWidget {
  final UpdateItem item;
  final bool isRead;
  final DateTime now;
  final VoidCallback onTap;

  const _UpdateRow({
    required this.item,
    required this.isRead,
    required this.now,
    required this.onTap,
  });

  String _formatDate(DateTime date) {
    if (date.year == now.year) {
      return DateFormat('d MMM').format(date);
    }
    return DateFormat('d MMM y').format(date);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dateLabel = _formatDate(item.createdAt);

    // Semantics label: ("Unread, <title>, <date>")
    final semanticsLabel = isRead
        ? '${item.title}, $dateLabel'
        : 'Unread, ${item.title}, $dateLabel';
    final hasTarget = item.target is! UpdateTargetNone;

    return Semantics(
      label: semanticsLabel,
      button: true,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSpacing.minTapTarget),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.s16,
              vertical: AppSpacing.s12,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Unread indicator dot
                SizedBox(
                  width: AppSpacing.unreadDotSize + AppSpacing.s8,
                  child: isRead
                      ? null
                      : Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.s8),
                          child: Semantics(
                            label: 'Unread',
                            child: Container(
                              width: AppSpacing.unreadDotSize,
                              height: AppSpacing.unreadDotSize,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: theme.colorScheme.primary,
                              ),
                            ),
                          ),
                        ),
                ),
                UpdateKindIcon(kind: item.kind),
                const SizedBox(width: AppSpacing.s12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: AppSpacing.s8,
                        children: [
                          Text(
                            item.kind.label,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            dateLabel,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.s4),
                      Text(
                        item.title,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: isRead
                              ? FontWeight.w400
                              : FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.s4),
                      Text(
                        item.body,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                if (hasTarget) ...[
                  const SizedBox(width: AppSpacing.s8),
                  Icon(
                    Icons.chevron_right,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Skeleton loading state for the updates list.
class _UpdatesSkeleton extends StatelessWidget {
  const _UpdatesSkeleton();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final baseColor = theme.colorScheme.surfaceContainer;

    return ListView.separated(
      itemCount: AppSpacing.skeletonRowCount,
      separatorBuilder: (ctx, idx) =>
          const Divider(height: AppSpacing.dividerHeight),
      itemBuilder: (ctx, idx) => Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s16,
          vertical: AppSpacing.s12,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(width: AppSpacing.unreadDotSize + AppSpacing.s8),
            CircleAvatar(
              radius: AppSpacing.iconAvatarRadius,
              backgroundColor: baseColor,
            ),
            const SizedBox(width: AppSpacing.s12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    height: AppSpacing.s12,
                    width: AppSpacing.skeletonTextWidthMedium,
                    decoration: BoxDecoration(
                      color: baseColor,
                      borderRadius: BorderRadius.circular(
                        AppSpacing.radiusControl,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s8),
                  Container(
                    height: AppSpacing.s12,
                    width: AppSpacing.activityAmountMaxWidth,
                    decoration: BoxDecoration(
                      color: baseColor,
                      borderRadius: BorderRadius.circular(
                        AppSpacing.radiusControl,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
