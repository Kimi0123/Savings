import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../shared/enums/group_role.dart';

/// Compact chip displaying a member''s group role with an icon and label.
class RoleChip extends StatelessWidget {
  /// The role represented by this chip.
  final GroupRole role;

  /// Creates a const [RoleChip].
  const RoleChip({super.key, required this.role});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final foreground = theme.colorScheme.onSurfaceVariant;
    final background = theme.colorScheme.surfaceContainer;

    final icon = switch (role) {
      GroupRole.owner => LucideIcons.crown,
      GroupRole.treasurer => LucideIcons.landmark,
      GroupRole.member => LucideIcons.user,
    };

    return Semantics(
      label: role.label,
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
                role.label,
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
