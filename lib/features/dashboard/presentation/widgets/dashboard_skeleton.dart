import 'package:flutter/material.dart';

import '../../../../app/theme/app_spacing.dart';

/// Loading skeleton placeholder displaying static shapes representing the dashboard cards.
class DashboardSkeleton extends StatelessWidget {
  /// Creates a const [DashboardSkeleton].
  const DashboardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final placeholderColor = theme.colorScheme.surfaceContainer;

    Widget bar({required double width, required double height}) {
      return Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: placeholderColor,
          borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Balance card skeleton
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.s16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                bar(width: 120, height: 16),
                const SizedBox(height: AppSpacing.s12),
                bar(width: 200, height: 32),
                const SizedBox(height: AppSpacing.s8),
                bar(width: 240, height: 12),
                const SizedBox(height: AppSpacing.s16),
                const Divider(),
                const SizedBox(height: AppSpacing.s12),
                bar(width: 180, height: 16),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.s16),
        // Savings growth chart skeleton
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.s16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                bar(width: 140, height: 16),
                const SizedBox(height: AppSpacing.s16),
                SizedBox(
                  height: AppSpacing.chartHeight,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      for (int i = 0; i < 3; i++)
                        Container(
                          width: AppSpacing.chartBarWidth,
                          height:
                              AppSpacing.chartHeight *
                              (i == 0
                                  ? 0.55
                                  : i == 1
                                  ? 0.75
                                  : 0.95),
                          decoration: BoxDecoration(
                            color: placeholderColor,
                            borderRadius: const BorderRadius.only(
                              topLeft: Radius.circular(
                                AppSpacing.chartBarRadius,
                              ),
                              topRight: Radius.circular(
                                AppSpacing.chartBarRadius,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.s8),
                bar(width: 220, height: 12),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.s16),
        // Contribution progress card skeleton
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.s16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    bar(width: 160, height: 16),
                    bar(width: 80, height: 16),
                  ],
                ),
                const SizedBox(height: AppSpacing.s16),
                bar(
                  width: double.infinity,
                  height: AppSpacing.progressBarHeight,
                ),
                const SizedBox(height: AppSpacing.s12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    bar(width: 120, height: 12),
                    bar(width: 100, height: 12),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.s16),
        // Member payment status skeleton
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.s16),
            child: Column(
              children: [
                for (int i = 0; i < 4; i++) ...[
                  if (i > 0) const Divider(height: 16),
                  Row(
                    children: [
                      Container(
                        width: AppSpacing.iconAvatarDiameter,
                        height: AppSpacing.iconAvatarDiameter,
                        decoration: BoxDecoration(
                          color: placeholderColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.s12),
                      Expanded(child: bar(width: 100, height: 16)),
                      bar(width: 80, height: 24),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.s16),
        // Upcoming deadlines skeleton
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.s16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                bar(width: 140, height: 16),
                const SizedBox(height: AppSpacing.s16),
                for (int i = 0; i < 2; i++) ...[
                  if (i > 0) const Divider(height: 16),
                  Row(
                    children: [
                      Container(
                        width: AppSpacing.iconAvatarDiameter,
                        height: AppSpacing.iconAvatarDiameter,
                        decoration: BoxDecoration(
                          color: placeholderColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.s12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            bar(width: 120, height: 14),
                            const SizedBox(height: AppSpacing.s4),
                            bar(width: 80, height: 12),
                          ],
                        ),
                      ),
                      bar(width: 60, height: 14),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.s16),
        // Recent activity skeleton
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.s16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    bar(width: 120, height: 16),
                    bar(width: 50, height: 16),
                  ],
                ),
                const SizedBox(height: AppSpacing.s16),
                for (int i = 0; i < 3; i++) ...[
                  if (i > 0) const Divider(height: 16),
                  Row(
                    children: [
                      Container(
                        width: AppSpacing.iconAvatarDiameter,
                        height: AppSpacing.iconAvatarDiameter,
                        decoration: BoxDecoration(
                          color: placeholderColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.s12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            bar(width: 130, height: 14),
                            const SizedBox(height: AppSpacing.s4),
                            bar(width: 60, height: 12),
                          ],
                        ),
                      ),
                      bar(width: 70, height: 16),
                    ],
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
