import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_semantic_colors.dart';
import '../../app/theme/app_spacing.dart';

/// Reusable empty-state display showing a themed icon, title, and message.
class AppEmptyState extends StatelessWidget {
  /// The icon displayed inside the circular badge.
  final IconData icon;

  /// Primary headline for the empty state.
  final String title;

  /// Descriptive subtitle explaining what will appear when data is available.
  final String message;

  /// Optional action button or widget rendered below the message.
  final Widget? action;

  /// Creates a const [AppEmptyState].
  const AppEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = AppSemanticColors.of(context);

    return Center(
      child: Padding(
        padding: AppSpacing.screenPadding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: AppSpacing.s64,
              height: AppSpacing.s64,
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withValues(
                  alpha: AppColors.avatarTintAlpha,
                ),
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                size: AppSpacing.s32,
                color: semantic.brandText,
              ),
            ),
            const SizedBox(height: AppSpacing.s16),
            Text(
              title,
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.s8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: Text(
                message,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
            ),
            if (action != null) ...[
              const SizedBox(height: AppSpacing.s16),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}
