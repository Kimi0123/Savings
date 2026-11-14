import 'package:flutter/material.dart';

import '../../../../app/theme/app_semantic_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../domain/entities/approval_request.dart';

class ApprovalStatusChip extends StatelessWidget {
  final ApprovalStatus status;

  const ApprovalStatusChip({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final semantic = AppSemanticColors.of(context);
    final (color, icon) = switch (status) {
      ApprovalStatus.open => (semantic.info, Icons.how_to_vote_outlined),
      ApprovalStatus.approved => (semantic.success, Icons.check_circle_outline),
      ApprovalStatus.rejected => (semantic.error, Icons.cancel_outlined),
      ApprovalStatus.cancelled => (
        Theme.of(context).colorScheme.onSurfaceVariant,
        Icons.remove_circle_outline,
      ),
      ApprovalStatus.expired => (
        Theme.of(context).colorScheme.onSurfaceVariant,
        Icons.timer_off_outlined,
      ),
      ApprovalStatus.executed => (semantic.success, Icons.task_alt),
    };
    return Chip(
      avatar: Icon(icon, size: AppSpacing.iconSmall, color: color),
      label: Text(status.label),
      visualDensity: VisualDensity.compact,
    );
  }
}
