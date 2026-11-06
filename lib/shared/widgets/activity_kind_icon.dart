import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../enums/activity_kind.dart';

/// Returns the iconic representation corresponding to a financial [ActivityKind].
IconData activityKindIcon(ActivityKind kind) {
  switch (kind) {
    case ActivityKind.contribution:
      return LucideIcons.arrowDownLeft;
    case ActivityKind.interest:
      return LucideIcons.landmark;
    case ActivityKind.expense:
      return LucideIcons.receipt;
    case ActivityKind.withdrawal:
      return LucideIcons.arrowUpRight;
  }
}
