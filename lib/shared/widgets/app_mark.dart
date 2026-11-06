/// Broke Travelers brand icon mark in a circular tinted container.
library;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_semantic_colors.dart';
import '../../app/theme/app_spacing.dart';

/// Reusable brand mark rendering the compass logo in a tinted circular container.
class AppMark extends StatelessWidget {
  /// Diameter of the container. Defaults to [AppSpacing.appMarkSize].
  final double size;

  /// Creates a const [AppMark].
  const AppMark({super.key, this.size = AppSpacing.appMarkSize});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semanticColors =
        theme.extension<AppSemanticColors>() ?? AppSemanticColors.light;

    return CircleAvatar(
      radius: size / 2,
      backgroundColor: AppColors.primary.withValues(
        alpha: AppColors.avatarTintAlpha,
      ),
      child: Icon(
        LucideIcons.compass,
        size: size / 2,
        color: semanticColors.brandText,
      ),
    );
  }
}
