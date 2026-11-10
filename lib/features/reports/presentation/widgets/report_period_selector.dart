import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../app/theme/app_spacing.dart';

/// Previous/next selector for a supported report period.
class ReportPeriodSelector extends StatelessWidget {
  final DateTime value;
  final List<DateTime> periods;
  final ValueChanged<DateTime> onChanged;
  final bool yearMode;

  const ReportPeriodSelector({
    super.key,
    required this.value,
    required this.periods,
    required this.onChanged,
    this.yearMode = false,
  });

  @override
  Widget build(BuildContext context) {
    final normalized = yearMode
        ? DateTime(value.year)
        : DateTime(value.year, value.month);
    final currentIndex = periods.indexWhere(
      (period) => yearMode
          ? period.year == normalized.year
          : period.year == normalized.year && period.month == normalized.month,
    );
    final index = currentIndex < 0 ? 0 : currentIndex;
    final label = yearMode
        ? '${normalized.year}'
        : DateFormat('MMMM y').format(normalized);
    return Card(
      child: Row(
        children: [
          IconButton(
            tooltip: 'Previous ${yearMode ? 'year' : 'month'}',
            onPressed: index > 0 ? () => onChanged(periods[index - 1]) : null,
            icon: const Icon(Icons.chevron_left),
            constraints: const BoxConstraints(
              minWidth: AppSpacing.minTapTarget,
              minHeight: AppSpacing.minTapTarget,
            ),
          ),
          Expanded(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          IconButton(
            tooltip: 'Next ${yearMode ? 'year' : 'month'}',
            onPressed: index >= 0 && index < periods.length - 1
                ? () => onChanged(periods[index + 1])
                : null,
            icon: const Icon(Icons.chevron_right),
            constraints: const BoxConstraints(
              minWidth: AppSpacing.minTapTarget,
              minHeight: AppSpacing.minTapTarget,
            ),
          ),
        ],
      ),
    );
  }
}
