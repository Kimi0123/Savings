import 'package:flutter/material.dart';

import '../../../../app/theme/app_spacing.dart';

/// Standard titled card used to group report figures.
class ReportSectionCard extends StatelessWidget {
  final String title;
  final List<Widget> children;

  const ReportSectionCard({
    super.key,
    required this.title,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: AppSpacing.s8),
            ...children,
          ],
        ),
      ),
    );
  }
}
