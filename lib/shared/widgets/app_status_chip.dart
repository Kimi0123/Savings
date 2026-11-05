import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/theme/app_semantic_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../enums/payment_status.dart';

/// Compact chip presenting payment status with both an illustrative icon
/// and a text label to ensure accessibility across color vision deficiencies.
class AppStatusChip extends StatelessWidget {
  /// The payment status represented by this chip.
  final PaymentStatus status;

  /// Creates a const [AppStatusChip].
  const AppStatusChip({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = AppSemanticColors.of(context);

    final (
      Color foreground,
      Color background,
      IconData icon,
    ) = switch (status) {
      PaymentStatus.verified => (
        semantic.success,
        semantic.successContainer,
        LucideIcons.circleCheck,
      ),
      PaymentStatus.pendingVerification => (
        semantic.warning,
        semantic.warningContainer,
        LucideIcons.clock,
      ),
      PaymentStatus.rejected => (
        semantic.error,
        semantic.errorContainer,
        LucideIcons.circleX,
      ),
      PaymentStatus.overdue => (
        semantic.error,
        semantic.errorContainer,
        LucideIcons.circleAlert,
      ),
      PaymentStatus.notSubmitted => (
        theme.colorScheme.onSurfaceVariant,
        theme.colorScheme.surfaceContainer,
        LucideIcons.circle,
      ),
    };

    return Semantics(
      label: status.label,
      excludeSemantics: true,
      container: true,
      child: Container(
        constraints: const BoxConstraints(minHeight: AppSpacing.chipMinHeight),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s8,
          vertical: AppSpacing.s4,
        ),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(icon, size: AppSpacing.iconSmall, color: foreground),
            const SizedBox(width: AppSpacing.s4),
            Flexible(
              child: Text(
                status.label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: foreground,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
