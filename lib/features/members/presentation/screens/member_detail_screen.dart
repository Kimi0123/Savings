import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/error/group_access_exception.dart';
import '../../../../core/error/member_removal_blocked_exception.dart';
import '../../../../core/error/permission_denied_exception.dart';
import '../../../../features/profile/presentation/providers/profile_providers.dart';
import '../../../../shared/enums/group_role.dart';
import '../../../../shared/enums/payment_status.dart';
import '../../../../shared/widgets/app_empty_state.dart';
import '../../../../shared/widgets/app_error_state.dart';
import '../../../../shared/widgets/app_status_chip.dart';
import '../../domain/entities/group_member.dart';
import '../../domain/entities/member_detail.dart';
import '../providers/members_providers.dart';
import '../widgets/member_avatar.dart';
import '../widgets/role_chip.dart';

/// Screen presenting a detailed profile, contribution summary,
/// and complete payment history for a specific group member.
class MemberDetailScreen extends ConsumerWidget {
  /// Unique identifier of the member.
  final String memberId;

  /// Creates a const [MemberDetailScreen].
  const MemberDetailScreen({super.key, required this.memberId});

  Future<void> _handleRefresh(WidgetRef ref) async {
    ref.invalidate(memberDetailProvider(memberId));
    try {
      await ref.read(memberDetailProvider(memberId).future);
    } catch (_) {
      // Errors will be captured and presented by AsyncValue.when
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailAsync = ref.watch(memberDetailProvider(memberId));

    final appBarTitle = detailAsync.value?.member.displayName ?? 'Member';

    return Scaffold(
      appBar: AppBar(title: Text(appBarTitle)),
      body: RefreshIndicator(
        onRefresh: () => _handleRefresh(ref),
        child: detailAsync.when(
          loading: () => const _MemberDetailSkeleton(),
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
                          "We couldn't load member details. Check your connection and try again.",
                      onRetry: () =>
                          ref.invalidate(memberDetailProvider(memberId)),
                    ),
                  ),
                ),
              );
            },
          ),
          data: (detail) {
            if (detail == null) {
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [
                  SizedBox(height: AppSpacing.s64),
                  AppEmptyState(
                    icon: LucideIcons.userX,
                    title: 'Member not found',
                    message: 'This member could not be found in your group.',
                  ),
                ],
              );
            }

            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: AppSpacing.screenPadding,
              children: [
                _ProfileCard(member: detail.member),
                const SizedBox(height: AppSpacing.s16),
                _SummaryCard(detail: detail),
                const SizedBox(height: AppSpacing.s16),
                _HistoryCard(history: detail.history),
                const SizedBox(height: AppSpacing.s16),
                _ManageMemberCard(member: detail.member),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ManageMemberCard extends ConsumerStatefulWidget {
  final GroupMember member;

  const _ManageMemberCard({required this.member});

  @override
  ConsumerState<_ManageMemberCard> createState() => _ManageMemberCardState();
}

class _ManageMemberCardState extends ConsumerState<_ManageMemberCard> {
  String? _error;

  Future<void> _changeTreasurer(bool value) async {
    final member = widget.member;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          value
              ? 'Make ${member.displayName} a treasurer?'
              : 'Remove treasurer role from ${member.displayName}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _error = null);
    try {
      await ref
          .read(memberManagementControllerProvider.notifier)
          .setTreasurerRole(memberId: member.id, isTreasurer: value);
    } catch (error) {
      if (mounted) setState(() => _error = _messageFor(error));
    }
  }

  Future<void> _remove() async {
    final member =
        ref.watch(memberDetailProvider(widget.member.id)).value?.member ??
        widget.member;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Remove ${member.displayName} from the group?'),
        content: const Text(
          "Their recorded payments stay in the group's records. Nothing is refunded or changed.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _error = null);
    try {
      await ref
          .read(memberManagementControllerProvider.notifier)
          .removeMember(member.id);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Member removed')));
      Navigator.of(context).pop();
    } catch (error) {
      if (mounted) setState(() => _error = _messageFor(error));
    }
  }

  String _messageFor(Object error) {
    if (error is MemberRemovalBlockedException) {
      return switch (error.reason) {
        MemberRemovalBlockReason.pendingPayments =>
          'This member has payments waiting for verification. Resolve them before removing the member.',
        MemberRemovalBlockReason.lastTreasurer =>
          'Assign another treasurer first.',
        MemberRemovalBlockReason.isOwner => "The owner can't be removed.",
      };
    }
    if (error is PermissionDeniedException || error is GroupAccessException) {
      return "You can't manage this group's members.";
    }
    return "We couldn't update the member. Please try again.";
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(profileProvider);
    if (!profile.hasValue ||
        !profile.requireValue.roles.contains(GroupRole.owner)) {
      return const SizedBox.shrink();
    }
    final member = widget.member;
    final submitting = ref.watch(memberManagementControllerProvider);
    final isTreasurer = member.roles.contains(GroupRole.treasurer);
    final isOwner = member.roles.contains(GroupRole.owner);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Manage member',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.s12),
              Semantics(liveRegion: true, child: Text(_error!)),
            ],
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Treasurer'),
              subtitle: const Text(
                'Treasurers verify payments and record transactions.',
              ),
              value: isTreasurer,
              onChanged: submitting ? null : _changeTreasurer,
            ),
            if (!isOwner) ...[
              const SizedBox(height: AppSpacing.s8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: submitting ? null : _remove,
                  child: const Text('Remove from group'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ProfileCard extends StatelessWidget {
  final GroupMember member;

  const _ProfileCard({required this.member});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final displayName = member.isCurrentUser
        ? '${member.displayName} (you)'
        : member.displayName;
    final joinedLabel =
        'Member since ${DateFormat('d MMM y').format(member.joinedAt)}';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s16),
        child: Column(
          children: [
            MemberAvatar(
              name: member.displayName,
              size: MemberAvatarSize.large,
            ),
            const SizedBox(height: AppSpacing.s12),
            Text(
              displayName,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
            if (member.roles.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.s8),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: AppSpacing.s4,
                runSpacing: AppSpacing.s4,
                children: [
                  for (final role in member.roles) RoleChip(role: role),
                ],
              ),
            ],
            const SizedBox(height: AppSpacing.s8),
            Text(
              joinedLabel,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final MemberDetail detail;

  const _SummaryCard({required this.detail});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final monthCountSuffix = detail.verifiedMonthCount == 1
        ? 'month'
        : 'months';
    final monthsVerifiedText =
        '${detail.verifiedMonthCount} $monthCountSuffix verified';

    final hasPending = detail.pendingTotal.paisa > 0;
    final pendingNote = hasPending
        ? 'Not included in verified total'
        : 'No pending payments';

    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final isLargeText = textScale >= AppSpacing.textScaleAdaptiveThreshold;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Verified contributions
            Text(
              'Verified contributions',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.s4),
            Text(
              detail.verifiedTotal.formatted,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: AppSpacing.s4),
            Text(
              monthsVerifiedText,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.s12),
            const Divider(height: 1),
            const SizedBox(height: AppSpacing.s12),

            // Pending verification
            Text(
              'Pending verification',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.s4),
            Text(
              detail.pendingTotal.formatted,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppSpacing.s4),
            Text(
              pendingNote,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.s12),
            const Divider(height: 1),
            const SizedBox(height: AppSpacing.s12),

            // Current period status
            LayoutBuilder(
              builder: (context, constraints) {
                final stack =
                    isLargeText ||
                    constraints.maxWidth < AppSpacing.compactWidthBreakpoint;
                if (stack) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "This period's status",
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.s8),
                      AppStatusChip(status: detail.member.currentPeriodStatus),
                    ],
                  );
                }
                return Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        "This period's status",
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.s8),
                    AppStatusChip(status: detail.member.currentPeriodStatus),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryCard extends StatelessWidget {
  final List<MemberContributionRecord> history;

  const _HistoryCard({required this.history});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Contribution history', style: theme.textTheme.titleMedium),
        const SizedBox(height: AppSpacing.s12),
        Card(
          child: Column(
            children: [
              for (int i = 0; i < history.length; i++) ...[
                if (i > 0) const Divider(height: 1),
                _HistoryRow(record: history[i]),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _HistoryRow extends StatelessWidget {
  final MemberContributionRecord record;

  const _HistoryRow({required this.record});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final isLargeText = textScale >= AppSpacing.textScaleAdaptiveThreshold;

    final monthTitle = DateFormat('MMMM y').format(record.month);
    final isPaid =
        record.status == PaymentStatus.verified ||
        record.status == PaymentStatus.pendingVerification;
    final amountText = isPaid ? record.paid.formatted : '—';
    final dateSubtitle = record.recordedAt != null
        ? DateFormat('d MMM').format(record.recordedAt!)
        : null;

    final trailingColumn = Column(
      crossAxisAlignment: isLargeText
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          amountText,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        if (dateSubtitle != null) ...[
          const SizedBox(height: AppSpacing.s4),
          Text(
            dateSubtitle,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSpacing.minTapTarget),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s16,
          vertical: AppSpacing.s12,
        ),
        child: isLargeText
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    monthTitle,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s8),
                  AppStatusChip(status: record.status),
                  const SizedBox(height: AppSpacing.s8),
                  trailingColumn,
                ],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          monthTitle,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.s4),
                        AppStatusChip(status: record.status),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s8),
                  trailingColumn,
                ],
              ),
      ),
    );
  }
}

class _MemberDetailSkeleton extends StatelessWidget {
  const _MemberDetailSkeleton();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final placeholderColor = theme.colorScheme.surfaceContainer;

    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: AppSpacing.screenPadding,
      children: [
        // Profile card skeleton
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.s16),
            child: Column(
              children: [
                CircleAvatar(
                  radius: AppSpacing.memberAvatarRadiusLarge,
                  backgroundColor: placeholderColor,
                ),
                const SizedBox(height: AppSpacing.s12),
                Container(
                  width: AppSpacing.skeletonTextWidthMedium,
                  height: AppSpacing.s20,
                  decoration: BoxDecoration(
                    color: placeholderColor,
                    borderRadius: BorderRadius.circular(
                      AppSpacing.radiusControl,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.s8),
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
        ),
        const SizedBox(height: AppSpacing.s16),
        // Summary card skeleton
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.s16),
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
                  height: AppSpacing.s24,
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
        ),
      ],
    );
  }
}
