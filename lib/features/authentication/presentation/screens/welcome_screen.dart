/// Welcome screen introducing Broke Travelers with account actions.
library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_semantic_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/constants/app_constants.dart';

/// Screen welcoming unauthenticated users with value propositions and auth actions.
class WelcomeScreen extends StatelessWidget {
  /// Creates a const [WelcomeScreen].
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semanticColors =
        theme.extension<AppSemanticColors>() ?? AppSemanticColors.light;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: AppSpacing.screenPadding,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppSpacing.authContentMaxWidth,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: CircleAvatar(
                      radius: AppSpacing.s32,
                      backgroundColor: AppColors.primary.withValues(
                        alpha: AppColors.avatarTintAlpha,
                      ),
                      child: Icon(
                        LucideIcons.compass,
                        size: AppSpacing.s32,
                        color: semanticColors.brandText,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s16),
                  Text(
                    AppConstants.appName,
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.s4),
                  Text(
                    AppConstants.appTagline,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.s32),

                  // Three value propositions
                  const _ValueLine(
                    icon: LucideIcons.users,
                    title: 'Save together',
                    description:
                        'Set goals and contribute on a clear, shared schedule.',
                  ),
                  const SizedBox(height: AppSpacing.s16),
                  const _ValueLine(
                    icon: LucideIcons.receipt,
                    title: 'Track everything',
                    description:
                        'See every contribution, expense, and balance in real time.',
                  ),
                  const SizedBox(height: AppSpacing.s16),
                  const _ValueLine(
                    icon: LucideIcons.compass,
                    title: 'Travel further',
                    description:
                        'Turn shared savings into unforgettable adventures together.',
                  ),
                  const SizedBox(height: AppSpacing.s24),

                  // Honest disclaimer note
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.s12),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainer,
                      borderRadius: BorderRadius.circular(
                        AppSpacing.radiusControl,
                      ),
                    ),
                    child: Text(
                      "Broke Travelers records your group's savings. It does not hold or move money.",
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s32),

                  // Actions
                  FilledButton(
                    onPressed: () => context.push(RouteNames.registerPath),
                    child: const Text('Create account'),
                  ),
                  const SizedBox(height: AppSpacing.s12),
                  OutlinedButton(
                    onPressed: () => context.push(RouteNames.loginPath),
                    child: const Text('Sign in'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ValueLine extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;

  const _ValueLine({
    required this.icon,
    required this.title,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semanticColors =
        theme.extension<AppSemanticColors>() ?? AppSemanticColors.light;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(
          radius: AppSpacing.iconAvatarRadius,
          backgroundColor: AppColors.primary.withValues(
            alpha: AppColors.avatarTintAlpha,
          ),
          child: Icon(
            icon,
            size: AppSpacing.iconSmall + 2,
            color: semanticColors.brandText,
          ),
        ),
        const SizedBox(width: AppSpacing.s12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: AppSpacing.s4),
              Text(
                description,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
