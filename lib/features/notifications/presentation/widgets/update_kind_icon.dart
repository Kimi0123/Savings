import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../domain/entities/update_item.dart';

/// Returns the [IconData] for the given [UpdateKind].
IconData updateKindIconData(UpdateKind kind) {
  return switch (kind) {
    UpdateKind.announcement => LucideIcons.megaphone,
    UpdateKind.reminder => LucideIcons.calendar,
    UpdateKind.paymentVerification => LucideIcons.circleCheck,
    UpdateKind.approval => Icons.how_to_vote_outlined,
    UpdateKind.reconciliation => Icons.account_balance_outlined,
  };
}

/// Small circle avatar displaying the kind icon for an update row.
class UpdateKindIcon extends StatelessWidget {
  /// The update kind to display.
  final UpdateKind kind;

  /// Creates a const [UpdateKindIcon].
  const UpdateKindIcon({super.key, required this.kind});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return CircleAvatar(
      radius: AppSpacing.updateKindAvatarRadius,
      backgroundColor: theme.colorScheme.surfaceContainer,
      child: Icon(
        updateKindIconData(kind),
        size: AppSpacing.updateKindIconSize,
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}
