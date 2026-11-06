import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../shared/widgets/app_empty_state.dart';
import '../../../../shared/widgets/app_error_state.dart';
import '../../../../shared/widgets/app_status_chip.dart';
import '../../domain/entities/group_member.dart';
import '../providers/members_providers.dart';
import '../widgets/member_avatar.dart';
import '../widgets/role_chip.dart';

/// Screen displaying the list of all members in the savings group.
class MembersScreen extends ConsumerWidget {
  /// Creates a const [MembersScreen].
  const MembersScreen({super.key});

  Future<void> _handleRefresh(WidgetRef ref) async {
    ref.invalidate(membersProvider);
    try {
      await ref.read(membersProvider.future);
    } catch (_) {
      // Errors will be captured and presented by AsyncValue.when
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final membersAsync = ref.watch(membersProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Members')),
      body: RefreshIndicator(
        onRefresh: () => _handleRefresh(ref),
        child: membersAsync.when(
          loading: () => const _MembersSkeleton(),
          error: (error, stack) => LayoutBuilder(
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
                          "We couldn't load your group's members. Check your connection and try again.",
                      onRetry: () => ref.invalidate(membersProvider),
                    ),
                  ),
                ),
              );
            },
          ),
          data: (members) {
            if (members.isEmpty) {
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [
                  SizedBox(height: AppSpacing.s64),
                  AppEmptyState(
                    icon: LucideIcons.users,
                    title: 'No members yet',
                    message: 'Group members will appear here.',
                  ),
                ],
              );
            }

            final countLabel = '${members.length} members';

            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: AppSpacing.screenPadding,
              children: [
                Text(
                  countLabel,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.s12),
                Card(
                  child: Column(
                    children: [
                      for (int i = 0; i < members.length; i++) ...[
                        if (i > 0) const Divider(height: 1),
                        _MemberRow(member: members[i]),
                      ],
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _MemberRow extends StatelessWidget {
  final GroupMember member;

  const _MemberRow({required this.member});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final isLargeText = textScale >= AppSpacing.textScaleAdaptiveThreshold;

    final displayName = member.isCurrentUser
        ? '${member.displayName} (you)'
        : member.displayName;

    final rolesLabel = member.roles.map((r) => r.label).join(', ');
    final semanticsLabel =
        '$displayName, $rolesLabel, ${member.currentPeriodStatus.label}';

    return Semantics(
      label: semanticsLabel,
      button: true,
      container: true,
      child: InkWell(
        onTap: () => context.go(RouteNames.memberDetailPath(member.id)),
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSpacing.minTapTarget),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.s16,
              vertical: AppSpacing.s12,
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final stackStatus =
                    isLargeText ||
                    constraints.maxWidth < AppSpacing.compactWidthBreakpoint;
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    MemberAvatar(
                      name: member.displayName,
                      size: MemberAvatarSize.regular,
                    ),
                    const SizedBox(width: AppSpacing.s12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            displayName,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (member.roles.isNotEmpty) ...[
                            const SizedBox(height: AppSpacing.s4),
                            Wrap(
                              spacing: AppSpacing.s4,
                              runSpacing: AppSpacing.s4,
                              children: member.roles
                                  .map((role) => RoleChip(role: role))
                                  .toList(),
                            ),
                          ],
                          if (stackStatus) ...[
                            const SizedBox(height: AppSpacing.s8),
                            AppStatusChip(status: member.currentPeriodStatus),
                          ],
                        ],
                      ),
                    ),
                    if (!stackStatus) ...[
                      const SizedBox(width: AppSpacing.s8),
                      AppStatusChip(status: member.currentPeriodStatus),
                    ],
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _MembersSkeleton extends StatelessWidget {
  const _MembersSkeleton();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final placeholderColor = theme.colorScheme.surfaceContainer;

    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: AppSpacing.screenPadding,
      children: [
        Container(
          width: AppSpacing.s64,
          height: AppSpacing.s16,
          decoration: BoxDecoration(
            color: placeholderColor,
            borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
          ),
        ),
        const SizedBox(height: AppSpacing.s12),
        Card(
          child: Column(
            children: [
              for (int i = 0; i < 4; i++) ...[
                if (i > 0) const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.s16,
                    vertical: AppSpacing.s12,
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: AppSpacing.memberAvatarRadiusRegular,
                        backgroundColor: placeholderColor,
                      ),
                      const SizedBox(width: AppSpacing.s12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: AppSpacing.skeletonTextWidthMedium,
                              height: AppSpacing.s16,
                              decoration: BoxDecoration(
                                color: placeholderColor,
                                borderRadius: BorderRadius.circular(
                                  AppSpacing.radiusControl,
                                ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.s8),
                            Container(
                              width: AppSpacing.skeletonTextWidthShort,
                              height: AppSpacing.s16,
                              decoration: BoxDecoration(
                                color: placeholderColor,
                                borderRadius: BorderRadius.circular(
                                  AppSpacing.radiusControl,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.s8),
                      Container(
                        width: AppSpacing.skeletonChipWidth,
                        height: AppSpacing.chipMinHeight,
                        decoration: BoxDecoration(
                          color: placeholderColor,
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
      ],
    );
  }
}
