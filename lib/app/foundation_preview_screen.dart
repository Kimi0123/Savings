// TEMPORARY — replaced by the real Home screen in Phase 2.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/constants/app_constants.dart';
import '../core/providers/theme_mode_provider.dart';
import 'theme/app_colors.dart';
import 'theme/app_spacing.dart';

/// Temporary foundation preview screen used to verify design tokens,
/// theme mode switching, component styling, and routing.
class FoundationPreviewScreen extends ConsumerWidget {
  const FoundationPreviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentThemeMode = ref.watch(themeModeProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppConstants.appName),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: AppSpacing.s16),
            child: Icon(LucideIcons.shieldCheck),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: AppSpacing.screenPadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Branding Section
              Text(AppConstants.appName, style: theme.textTheme.headlineLarge),
              const SizedBox(height: AppSpacing.s4),
              Text(
                AppConstants.appTagline,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : AppColors.lightTextSecondary,
                ),
              ),

              const SizedBox(height: AppSpacing.s24),

              // Theme Mode Selector Control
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

              const SizedBox(height: AppSpacing.s24),

              // Card with Components
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.s16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Foundation Design Tokens',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.s8),
                      Text(
                        'Material Design 3 tokens, Inter typography, and 4px spacing scale verified.',
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: AppSpacing.s16),
                      const TextField(
                        decoration: InputDecoration(
                          hintText: 'Enter test input',
                          labelText: 'Input Field',
                          prefixIcon: Icon(LucideIcons.pencil, size: 18),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.s16),
                      FilledButton.icon(
                        onPressed: () {},
                        icon: const Icon(LucideIcons.check, size: 18),
                        label: const Text('Primary Filled Button'),
                      ),
                      const SizedBox(height: AppSpacing.s8),
                      OutlinedButton.icon(
                        onPressed: () {},
                        icon: const Icon(LucideIcons.sparkles, size: 18),
                        label: const Text('Secondary Outlined Button'),
                      ),
                      const SizedBox(height: AppSpacing.s8),
                      TextButton.icon(
                        onPressed: () {},
                        icon: const Icon(LucideIcons.arrowRight, size: 18),
                        label: const Text('Text Button (Link Style)'),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: AppSpacing.s24),

              // Semantic Status Chips
              Text('Semantic Status Tokens', style: theme.textTheme.titleSmall),
              const SizedBox(height: AppSpacing.s12),
              Wrap(
                spacing: AppSpacing.s8,
                runSpacing: AppSpacing.s8,
                children: [
                  _StatusChip(
                    label: 'Success',
                    color: isDark
                        ? AppColors.darkSuccess
                        : AppColors.lightSuccess,
                    containerColor: isDark
                        ? AppColors.darkSuccessContainer
                        : AppColors.lightSuccessContainer,
                  ),
                  _StatusChip(
                    label: 'Warning',
                    color: isDark
                        ? AppColors.darkWarning
                        : AppColors.lightWarning,
                    containerColor: isDark
                        ? AppColors.darkWarningContainer
                        : AppColors.lightWarningContainer,
                  ),
                  _StatusChip(
                    label: 'Error',
                    color: isDark ? AppColors.darkError : AppColors.lightError,
                    containerColor: isDark
                        ? AppColors.darkErrorContainer
                        : AppColors.lightErrorContainer,
                  ),
                  _StatusChip(
                    label: 'Info',
                    color: isDark ? AppColors.darkInfo : AppColors.lightInfo,
                    containerColor: isDark
                        ? AppColors.darkInfoContainer
                        : AppColors.lightInfoContainer,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final String label;
  final Color color;
  final Color containerColor;

  const _StatusChip({
    required this.label,
    required this.color,
    required this.containerColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s12,
        vertical: AppSpacing.s8,
      ),
      decoration: BoxDecoration(
        color: containerColor,
        borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: AppSpacing.s8),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
