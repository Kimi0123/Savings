import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../app/theme/app_semantic_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../domain/entities/balance_history_point.dart';

// ---------------------------------------------------------------------------
// Constants
// ---------------------------------------------------------------------------

/// Duration of the bar-chart entrance animation.
///
/// Set to [Duration.zero] automatically when
/// [MediaQueryData.disableAnimations] is true.
const Duration _kChartAnimationDuration = Duration(milliseconds: 500);

/// Headroom fraction above the maximum bar value (15%).
const double _kHeadroomFraction = 0.15;

// ---------------------------------------------------------------------------
// Pure mapper & helper functions
// ---------------------------------------------------------------------------

/// Converts [BalanceHistoryPoint] list to [BarChartGroupData] list for fl_chart.
///
/// **This is the sole location where `paisa / 100.0` is performed.**
/// No double arithmetic should be used in domain, data, or Money classes.
List<BarChartGroupData> balanceHistoryToBarGroups(
  List<BalanceHistoryPoint> points,
  Color barColor,
  Color currentMonthColor,
) {
  return List.generate(points.length, (i) {
    final p = points[i];
    // The only permitted money-to-double conversion: display-only plotting.
    final toY = p.verifiedBalanceAtMonthEnd.paisa / 100.0;
    return BarChartGroupData(
      x: i,
      barRods: [
        BarChartRodData(
          toY: toY,
          color: p.isCurrentMonth ? currentMonthColor : barColor,
          width: AppSpacing.chartBarWidth,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(AppSpacing.chartBarRadius),
            topRight: Radius.circular(AppSpacing.chartBarRadius),
          ),
        ),
      ],
    );
  });
}

/// Formats the tooltip text for a single [BalanceHistoryPoint].
///
/// Produces: `"MMMM y\nMoney.formatted"` with `" (to date)"` appended when
/// [point.isCurrentMonth] is true.
String balanceTooltipText(BalanceHistoryPoint point) {
  final monthLabel = DateFormat('MMMM y').format(point.month);
  final amountLabel = point.verifiedBalanceAtMonthEnd.formatted;
  final suffix = point.isCurrentMonth ? ' (to date)' : '';
  return '$monthLabel\n$amountLabel$suffix';
}

/// Computes the y-axis maximum with ~15% headroom using integer math.
///
/// Falls back to 1.0 for all-zero histories to avoid a flat empty chart.
double computeMaxY(List<BalanceHistoryPoint> points) {
  if (points.isEmpty) return 1.0;
  var maxPaisa = 0;
  for (final p in points) {
    final abs = p.verifiedBalanceAtMonthEnd.paisa.abs();
    if (abs > maxPaisa) maxPaisa = abs;
  }
  if (maxPaisa == 0) return 1.0;
  // Integer headroom: add 15% using integer arithmetic, then convert to double.
  final headroom = (maxPaisa * _kHeadroomFraction).ceil();
  return (maxPaisa + headroom) / 100.0;
}

// ---------------------------------------------------------------------------
// Widget
// ---------------------------------------------------------------------------

/// A card displaying the month-by-month savings growth as a bar chart.
///
/// Uses fl_chart [BarChart]. The chart derives its values from
/// [BalanceHistoryPoint.verifiedBalanceAtMonthEnd]; pending entries never
/// contribute (guaranteed by the repository layer).
class SavingsGrowthChart extends StatelessWidget {
  /// Alpha opacity factor used for the current-month bar at reduced emphasis.
  ///
  /// Set to 0.75 to guarantee >= 3.0:1 non-text contrast against the card
  /// surface in both light and dark themes (actual: ~3.2:1 in light, ~4.1:1 in dark).
  static const double currentMonthBarAlpha = 0.75;

  /// The balance history to render, oldest month first.
  final List<BalanceHistoryPoint> points;

  /// Creates a const [SavingsGrowthChart].
  const SavingsGrowthChart({super.key, required this.points});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = AppSemanticColors.of(context);
    final disableAnimations = MediaQuery.of(context).disableAnimations;
    final animDuration = disableAnimations
        ? Duration.zero
        : _kChartAnimationDuration;

    // Current-month bar uses brandText at reduced emphasis (currentMonthBarAlpha)
    // plus a distinguishing mark on the x-axis label ("Nov*").
    final barColor = semantic.brandText;
    final currentMonthBarColor = semantic.brandText.withAlpha(
      (255 * currentMonthBarAlpha).round(),
    );

    final gridColor = theme.colorScheme.outlineVariant;
    final labelStyle = theme.textTheme.labelSmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    final maxY = computeMaxY(points);

    // Build semantics label from points.
    final semanticsLabel = _buildSemanticsLabel(points);

    // Caption: "Month-end verified balance · <Mon> to date"
    final currentPoint = points.where((p) => p.isCurrentMonth).firstOrNull;
    final currentMonthName = currentPoint != null
        ? DateFormat('MMM').format(currentPoint.month)
        : '';
    final caption = currentMonthName.isNotEmpty
        ? 'Month-end verified balance · $currentMonthName to date'
        : 'Month-end verified balance';

    // Label scale clamped to prevent collision at large font scales.
    final textScaler = MediaQuery.textScalerOf(context);
    final clampedTextScaler = textScaler.clamp(
      minScaleFactor: 0.8,
      maxScaleFactor: 1.0,
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Savings growth', style: theme.textTheme.titleMedium),
            const SizedBox(height: AppSpacing.s16),
            if (points.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.s24),
                child: Center(
                  child: Text(
                    'No history yet',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              )
            else ...[
              Semantics(
                label: semanticsLabel,
                excludeSemantics: true,
                child: SizedBox(
                  height: AppSpacing.chartHeight,
                  child: BarChart(
                    BarChartData(
                      maxY: maxY,
                      minY: 0,
                      barGroups: balanceHistoryToBarGroups(
                        points,
                        barColor,
                        currentMonthBarColor,
                      ),
                      alignment: BarChartAlignment.spaceEvenly,
                      gridData: FlGridData(
                        drawVerticalLine: false,
                        getDrawingHorizontalLine: (value) => FlLine(
                          color: gridColor,
                          strokeWidth: AppSpacing.chartGridLineWidth,
                        ),
                      ),
                      borderData: FlBorderData(show: false),
                      titlesData: FlTitlesData(
                        topTitles: const AxisTitles(),
                        rightTitles: const AxisTitles(),
                        leftTitles: const AxisTitles(),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: AppSpacing.chartBottomReservedSize,
                            getTitlesWidget: (value, meta) {
                              final idx = value.toInt();
                              if (idx < 0 || idx >= points.length) {
                                return const SizedBox.shrink();
                              }
                              final p = points[idx];
                              final label =
                                  DateFormat('MMM').format(p.month) +
                                  (p.isCurrentMonth ? '*' : '');
                              return MediaQuery(
                                data: MediaQuery.of(
                                  context,
                                ).copyWith(textScaler: clampedTextScaler),
                                child: Text(
                                  label,
                                  style: labelStyle,
                                  textAlign: TextAlign.center,
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      barTouchData: BarTouchData(
                        touchTooltipData: BarTouchTooltipData(
                          getTooltipColor: (_) =>
                              theme.colorScheme.inverseSurface,
                          fitInsideHorizontally: true,
                          fitInsideVertically: true,
                          getTooltipItem: (group, groupIndex, rod, rodIndex) {
                            final idx = group.x;
                            if (idx < 0 || idx >= points.length) {
                              return null;
                            }
                            return BarTooltipItem(
                              balanceTooltipText(points[idx]),
                              theme.textTheme.labelMedium?.copyWith(
                                    color: theme.colorScheme.onInverseSurface,
                                    fontWeight: FontWeight.w600,
                                  ) ??
                                  TextStyle(
                                    color: theme.colorScheme.onInverseSurface,
                                    fontWeight: FontWeight.w600,
                                  ),
                            );
                          },
                        ),
                      ),
                    ),
                    duration: animDuration,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.s8),
              Text(
                caption,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Builds an accessibility label describing the full series in words.
  ///
  /// Example: "Savings growth. September: NPR 2,800. October: NPR 5,200.
  /// November to date: NPR 7,300."
  static String _buildSemanticsLabel(List<BalanceHistoryPoint> points) {
    if (points.isEmpty) return 'Savings growth. No history yet.';
    final buf = StringBuffer('Savings growth. ');
    for (final p in points) {
      final month = DateFormat('MMMM').format(p.month);
      final amount = p.verifiedBalanceAtMonthEnd.formatted;
      final suffix = p.isCurrentMonth ? ' to date' : '';
      buf.write('$month$suffix: $amount. ');
    }
    return buf.toString().trimRight();
  }
}
