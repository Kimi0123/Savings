import 'package:flutter/material.dart';

import '../../../../app/theme/app_spacing.dart';

/// A report label/value row with accessible semantics.
class ReportRow extends StatelessWidget {
  final String label;
  final String value;
  final bool emphasize;
  final Widget? note;

  const ReportRow({
    super.key,
    required this.label,
    required this.value,
    this.emphasize = false,
    this.note,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      label: '$label: $value',
      container: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.s8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: emphasize ? FontWeight.bold : null,
                    ),
                  ),
                  ?note,
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.s8),
            Flexible(
              child: Text(
                value,
                textAlign: TextAlign.end,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: emphasize ? FontWeight.bold : null,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
