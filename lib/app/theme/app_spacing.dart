import 'package:flutter/widgets.dart';

/// Spacing scale and radius constants on a 4px baseline.
abstract final class AppSpacing {
  // 4px Base Spacing Scale
  static const double s4 = 4.0;
  static const double s8 = 8.0;
  static const double s12 = 12.0;
  static const double s16 = 16.0;
  static const double s20 = 20.0;
  static const double s24 = 24.0;
  static const double s32 = 32.0;
  static const double s40 = 40.0;
  static const double s48 = 48.0;
  static const double s64 = 64.0;

  // Corner Radii
  static const double radiusControl = 12.0; // Inputs, buttons, chips
  static const double radiusCard = 16.0; // Standard cards, dialogs, sheets
  static const double radiusFull = 999.0; // Pills, circular badges

  // Screen Padding
  static const EdgeInsets screenPadding = EdgeInsets.symmetric(
    horizontal: s16,
    vertical: s16,
  );

  // Control Dimensions & Tap Targets
  static const double minTapTarget = 48.0;
  static const double chipMinHeight = 28.0;
  static const double iconSmall = 14.0;
  static const double progressBarHeight = 8.0;
}
