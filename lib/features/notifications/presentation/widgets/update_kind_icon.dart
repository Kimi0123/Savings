import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../domain/entities/update_item.dart';

/// Returns the [IconData] for the given [UpdateKind].
IconData updateKindIconData(UpdateKind kind) {
  return switch (kind) {
    UpdateKind.announcement => LucideIcons.megaphone,
    UpdateKind.reminder => LucideIcons.calendar,
    UpdateKind.paymentVerification => LucideIcons.circleCheck,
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
      radius: _kAvatarRadius,
      backgroundColor: theme.colorScheme.surfaceContainer,
      child: Icon(
        updateKindIconData(kind),
        size: _kIconSize,
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}

const double _kAvatarRadius = 20.0;
const double _kIconSize = 18.0;
