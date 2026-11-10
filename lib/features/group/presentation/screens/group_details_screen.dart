import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../app/routes/route_names.dart';
import '../../../../shared/enums/group_role.dart';
import '../../../../shared/utils/day_ordinal.dart';
import '../../../../shared/widgets/app_error_state.dart';
import '../../../members/presentation/widgets/role_chip.dart';
import '../../../profile/domain/entities/user_profile.dart';
import '../../../profile/presentation/providers/profile_providers.dart';
import '../../domain/entities/group.dart';
import '../providers/group_providers.dart';

/// Screen displaying detailed, read-only information about the active group.
class GroupDetailsScreen extends ConsumerWidget {
  /// Creates a const [GroupDetailsScreen].
  const GroupDetailsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groupAsync = ref.watch(groupProvider);
    final profileAsync = ref.watch(profileProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Group details')),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(groupProvider);
          ref.invalidate(profileProvider);
        },
        child: groupAsync.when(
          loading: () => const _GroupDetailsSkeleton(),
          error: (err, stack) => LayoutBuilder(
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
                          "We couldn't load your group. Check your connection and try again.",
                      onRetry: () {
                        ref.invalidate(groupProvider);
                        ref.invalidate(profileProvider);
                      },
                    ),
                  ),
                ),
              );
            },
          ),
          data: (group) =>
              _GroupDetailsContent(group: group, profileAsync: profileAsync),
        ),
      ),
    );
  }
}

class _GroupDetailsContent extends StatelessWidget {
  final Group group;
  final AsyncValue<UserProfile> profileAsync;

  const _GroupDetailsContent({required this.group, required this.profileAsync});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dueDateLabel = '${formatDayOrdinal(group.dueDay)} of each month';
    final createdLabel = DateFormat('d MMMM y').format(group.createdAt);

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: AppSpacing.screenPadding,
      children: [
        // ── 1. Group Name Card ─────────────────────────────────────────
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.s16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Group name',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.s4),
                Text(
                  group.name,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.s16),

        // ── 2. Settings & Schedule Card ────────────────────────────────
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.s16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Savings rules', style: theme.textTheme.titleMedium),
                const SizedBox(height: AppSpacing.s12),
                _DetailRow(
                  label: 'Monthly contribution',
                  value: group.monthlyContribution.formatted,
                ),
                const Divider(height: AppSpacing.dividerHeight),
                _DetailRow(label: 'Due date', value: dueDateLabel),
                const Divider(height: AppSpacing.dividerHeight),
                _DetailRow(label: 'Members', value: '${group.memberCount}'),
                const Divider(height: AppSpacing.dividerHeight),
                _DetailRow(label: 'Created', value: createdLabel),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.s16),

        profileAsync.when(
          data: (profile) => Column(
            children: [
              _RolesCard(roles: profile.roles),
              if (profile.roles.contains(GroupRole.owner)) ...[
                const SizedBox(height: AppSpacing.s16),
                ListTile(
                  title: const Text('Invitations'),
                  trailing: const Icon(Icons.chevron_right),
                  minTileHeight: AppSpacing.minTapTarget,
                  onTap: () => context.push(RouteNames.groupInvitationsPath),
                ),
                ListTile(
                  title: const Text('Edit group settings'),
                  trailing: const Icon(Icons.chevron_right),
                  minTileHeight: AppSpacing.minTapTarget,
                  onTap: () => context.push(RouteNames.groupSettingsPath),
                ),
              ],
              const Divider(height: AppSpacing.dividerHeight),
              ListTile(
                title: const Text('Reports'),
                trailing: const Icon(Icons.chevron_right),
                minTileHeight: AppSpacing.minTapTarget,
                onTap: () => context.push(RouteNames.reportsPath),
              ),
            ],
          ),
          loading: _RolesSkeleton.new,
          error: (_, _) => const SizedBox.shrink(),
        ),
      ],
    );
  }
}

class _RolesCard extends StatelessWidget {
  final Set<GroupRole> roles;

  const _RolesCard({required this.roles});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Your role', style: theme.textTheme.titleMedium),
            const SizedBox(height: AppSpacing.s8),
            if (roles.isEmpty)
              Text(
                'No roles assigned',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              )
            else
              Wrap(
                spacing: AppSpacing.s8,
                runSpacing: AppSpacing.s8,
                children: [for (final role in roles) RoleChip(role: role)],
              ),
          ],
        ),
      ),
    );
  }
}

class _RolesSkeleton extends StatelessWidget {
  const _RolesSkeleton();

  @override
  Widget build(BuildContext context) {
    final baseColor = Theme.of(context).colorScheme.surfaceContainer;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: AppSpacing.s16,
              width: AppSpacing.skeletonTextWidthShort,
              decoration: BoxDecoration(
                color: baseColor,
                borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
              ),
            ),
            const SizedBox(height: AppSpacing.s8),
            Container(
              height: AppSpacing.chipMinHeight,
              width: AppSpacing.skeletonChipWidth,
              decoration: BoxDecoration(
                color: baseColor,
                borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _DetailRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final isLargeText = textScale >= AppSpacing.textScaleAdaptiveThreshold;

    if (isLargeText) {
      return ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppSpacing.minTapTarget),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.s8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.s4),
              Text(
                value,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSpacing.minTapTarget),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.s8),
          Flexible(
            child: Text(
              value,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.end,
            ),
          ),
        ],
      ),
    );
  }
}

class _GroupDetailsSkeleton extends StatelessWidget {
  const _GroupDetailsSkeleton();

  @override
  Widget build(BuildContext context) {
    final baseColor = Theme.of(context).colorScheme.surfaceContainer;

    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: AppSpacing.screenPadding,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.s16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  height: AppSpacing.s12,
                  width: AppSpacing.skeletonTextWidthShort,
                  decoration: BoxDecoration(
                    color: baseColor,
                    borderRadius: BorderRadius.circular(
                      AppSpacing.radiusControl,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.s8),
                Container(
                  height: AppSpacing.s20,
                  width: AppSpacing.skeletonTextWidthMedium,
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
        ),
        const SizedBox(height: AppSpacing.s16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.s16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  height: AppSpacing.s16,
                  width: AppSpacing.skeletonTextWidthMedium,
                  decoration: BoxDecoration(
                    color: baseColor,
                    borderRadius: BorderRadius.circular(
                      AppSpacing.radiusControl,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.s16),
                for (var i = 0; i < 4; i++) ...[
                  if (i > 0) const Divider(height: AppSpacing.dividerHeight),
                  ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: AppSpacing.minTapTarget,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          height: AppSpacing.s12,
                          width: AppSpacing.skeletonTextWidthShort,
                          decoration: BoxDecoration(
                            color: baseColor,
                            borderRadius: BorderRadius.circular(
                              AppSpacing.radiusControl,
                            ),
                          ),
                        ),
                        Container(
                          height: AppSpacing.s12,
                          width: AppSpacing.skeletonTextWidthShort,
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
              ],
            ),
          ),
        ),
      ],
    );
  }
}
