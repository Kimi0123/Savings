import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/providers/theme_mode_provider.dart';
import '../../../../shared/widgets/app_error_state.dart';
import '../../../members/presentation/widgets/member_avatar.dart';
import '../../../members/presentation/widgets/role_chip.dart';
import '../../domain/entities/user_profile.dart';
import '../providers/profile_providers.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../../shared/utils/day_ordinal.dart';

/// Screen representing the user Profile and application settings.
class ProfileScreen extends ConsumerWidget {
  /// Creates a const [ProfileScreen].
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentThemeMode = ref.watch(themeModeProvider);
    final profileAsync = ref.watch(profileProvider);
    final preferences = ref.watch(notificationPreferencesProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        padding: AppSpacing.screenPadding,
        children: [
          // ── 1. Header Card ──────────────────────────────────────────
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.s16),
              child: profileAsync.when(
                loading: () => const _ProfileHeaderSkeleton(),
                error: (err, stack) => AppErrorState(
                  message:
                      "We couldn't load your profile. Check your connection and try again.",
                  onRetry: () => ref.invalidate(profileProvider),
                ),
                data: (profile) => _ProfileHeader(profile: profile),
              ),
            ),
          ),

          // ── 2. Group Card ───────────────────────────────────────────
          const SizedBox(height: AppSpacing.s16),
          profileAsync.maybeWhen(
            data: (profile) => _GroupCard(profile: profile),
            orElse: () => const SizedBox.shrink(),
          ),

          // ── 3. Notifications Card ───────────────────────────────────
          const SizedBox(height: AppSpacing.s16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.s16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Notifications', style: theme.textTheme.titleMedium),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Announcements'),
                    value: preferences.announcements,
                    onChanged: (v) => ref
                        .read(notificationPreferencesProvider.notifier)
                        .setAnnouncements(v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Payment reminders'),
                    value: preferences.paymentReminders,
                    onChanged: (v) => ref
                        .read(notificationPreferencesProvider.notifier)
                        .setPaymentReminders(v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Payment verification'),
                    value: preferences.paymentVerification,
                    onChanged: (v) => ref
                        .read(notificationPreferencesProvider.notifier)
                        .setPaymentVerification(v),
                  ),
                  const SizedBox(height: AppSpacing.s4),
                  Text(
                    "Notification preferences aren't saved yet. Changes apply to this session only.",
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ── 4. Appearance Card (unchanged) ──────────────────────────
          const SizedBox(height: AppSpacing.s16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.s16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Appearance', style: theme.textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.s16),
                  SegmentedButton<ThemeMode>(
                    segments: const [
                      ButtonSegment<ThemeMode>(
                        value: ThemeMode.system,
                        label: Text('System'),
                        icon: Icon(LucideIcons.monitor, size: 16),
                      ),
                      ButtonSegment<ThemeMode>(
                        value: ThemeMode.light,
                        label: Text('Light'),
                        icon: Icon(LucideIcons.sun, size: 16),
                      ),
                      ButtonSegment<ThemeMode>(
                        value: ThemeMode.dark,
                        label: Text('Dark'),
                        icon: Icon(LucideIcons.moon, size: 16),
                      ),
                    ],
                    selected: {currentThemeMode},
                    onSelectionChanged: (newSelection) {
                      ref
                          .read(themeModeProvider.notifier)
                          .setThemeMode(newSelection.first);
                    },
                  ),
                ],
              ),
            ),
          ),

          // ── 5. Sign Out Section ─────────────────────────────────────
          const SizedBox(height: AppSpacing.s24),
          FilledButton.tonal(
            onPressed: () => _confirmSignOut(context, ref),
            child: const Text('Sign out'),
          ),

          // ── 6. Footer ───────────────────────────────────────────────
          const SizedBox(height: AppSpacing.s32),
          Text(
            AppConstants.appName,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.s4),
          Text(
            AppConstants.appTagline,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Future<void> _confirmSignOut(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sign out of Broke Travelers?'),
        content: const Text('You can sign back in at any time.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Sign out'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(authControllerProvider.notifier).signOut();
    }
  }
}

// ── Profile Header ────────────────────────────────────────────────────────────

class _ProfileHeader extends StatelessWidget {
  final UserProfile profile;

  const _ProfileHeader({required this.profile});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            MemberAvatar(name: profile.name, size: MemberAvatarSize.large),
            const SizedBox(width: AppSpacing.s16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(profile.name, style: theme.textTheme.titleLarge),
                  const SizedBox(height: AppSpacing.s4),
                  Wrap(
                    spacing: AppSpacing.s4,
                    runSpacing: AppSpacing.s4,
                    children: [
                      for (final role in profile.roles) RoleChip(role: role),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.s8),
        Text(
          profile.groupName,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _ProfileHeaderSkeleton extends StatelessWidget {
  const _ProfileHeaderSkeleton();

  @override
  Widget build(BuildContext context) {
    final baseColor = Theme.of(context).colorScheme.surfaceContainer;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        CircleAvatar(
          radius: AppSpacing.memberAvatarRadiusLarge,
          backgroundColor: baseColor,
        ),
        const SizedBox(width: AppSpacing.s16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: AppSpacing.s16,
                width: AppSpacing.skeletonTextWidthMedium,
                decoration: BoxDecoration(
                  color: baseColor,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
                ),
              ),
              const SizedBox(height: AppSpacing.s8),
              Container(
                height: AppSpacing.s12,
                width: AppSpacing.skeletonChipWidth,
                decoration: BoxDecoration(
                  color: baseColor,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ── Group Card ────────────────────────────────────────────────────────────────

class _GroupCard extends StatelessWidget {
  final UserProfile profile;

  const _GroupCard({required this.profile});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final memberSinceLabel = DateFormat('MMMM y').format(profile.memberSince);
    final dueDateLabel = '${formatDayOrdinal(profile.dueDay)} of each month';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Group', style: theme.textTheme.titleMedium),
            const SizedBox(height: AppSpacing.s12),
            _GroupRow(
              label: 'Monthly contribution',
              value: profile.monthlyContribution.formatted,
            ),
            const Divider(height: AppSpacing.dividerHeight),
            _GroupRow(label: 'Due date', value: dueDateLabel),
            const Divider(height: AppSpacing.dividerHeight),
            _GroupRow(label: 'Members', value: '${profile.memberCount}'),
            const Divider(height: AppSpacing.dividerHeight),
            _GroupRow(label: 'Member since', value: memberSinceLabel),
            const Divider(height: AppSpacing.dividerHeight),
            Semantics(
              label: 'Group details',
              button: true,
              child: InkWell(
                onTap: () => context.push(RouteNames.groupDetailsPath),
                borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: AppSpacing.minTapTarget,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Group details',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Icon(
                        LucideIcons.chevronRight,
                        size: AppSpacing.s20,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GroupRow extends StatelessWidget {
  final String label;
  final String value;

  const _GroupRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSpacing.minTapTarget),
      child: Row(
        children: [
          Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
          const SizedBox(width: AppSpacing.s8),
          Flexible(
            child: Text(
              value,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.end,
            ),
          ),
        ],
      ),
    );
  }
}
