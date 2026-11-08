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

  // Dividers & Indicators
  /// Standard height of a horizontal dividing line separating list items.
  static const double dividerHeight = 1.0;

  /// Diameter of the unread status indicator dot.
  static const double unreadDotSize = 8.0;

  /// Standard radius for update kind circle avatars.
  static const double updateKindAvatarRadius = 20.0;

  /// Standard icon size inside update kind badges.
  static const double updateKindIconSize = 18.0;

  // Skeleton placeholders
  /// Standard row count displayed in list skeleton loading states.
  static const int skeletonRowCount = 4;

  /// Standard chip count displayed in filter skeleton loading states.
  static const int skeletonChipCount = 4;

  // Activity / deadline row icon avatars
  /// Radius of the [CircleAvatar] used as an icon badge in list rows.
  static const double iconAvatarRadius = 16.0;

  /// Diameter of the [CircleAvatar] icon badge (= [iconAvatarRadius] × 2).
  static const double iconAvatarDiameter = 32.0;

  /// Maximum width of the trailing amount column in the recent-activity list.
  static const double activityAmountMaxWidth = 160.0;

  // Member avatars
  /// Radius for regular member avatars (e.g. in member list items).
  static const double memberAvatarRadiusRegular = 20.0;

  /// Radius for large member avatars (e.g. in member detail profile card).
  static const double memberAvatarRadiusLarge = 36.0;

  // Placeholder and skeleton widths
  /// Width for short text placeholder bars in skeleton views.
  static const double skeletonTextWidthShort = 64.0;

  /// Width for medium text placeholder bars in skeleton views.
  static const double skeletonTextWidthMedium = 120.0;

  /// Width for chip placeholder bars in skeleton views.
  static const double skeletonChipWidth = 72.0;

  // Savings Growth Chart
  /// Fixed height of the bar-chart drawing area inside [SavingsGrowthChart].
  static const double chartHeight = 180.0;

  /// Width of a single bar in [SavingsGrowthChart].
  static const double chartBarWidth = 24.0;

  /// Top-corner radius of chart bars in [SavingsGrowthChart].
  static const double chartBarRadius = 6.0;

  /// Reserved height for the x-axis month labels in [SavingsGrowthChart].
  static const double chartBottomReservedSize = 28.0;

  /// Stroke width for chart grid lines in [SavingsGrowthChart].
  static const double chartGridLineWidth = 1.0;

  /// Text scale factor threshold at which row trailing elements wrap vertically.
  static const double textScaleAdaptiveThreshold = 1.3;

  /// Width below which a row's trailing status chip stacks below the main
  /// content instead of sitting inline on the trailing edge. Both
  /// [MembersScreen] and [MemberDetailScreen] use this single constant so the
  /// two screens behave consistently. At 360 px viewport width the padded
  /// content area is 328 px (above threshold, chip stays inline); at 320 px it
  /// is 288 px (below threshold, chip stacks). The former `< 300` literal in
  /// MembersScreen was raised to 320 so both screens share the same breakpoint.
  static const double compactWidthBreakpoint = 320.0;

  /// Focused border stroke width for text fields.
  static const double borderWidthFocused = 2.0;

  /// Maximum content width for authentication screens and forms.
  static const double authContentMaxWidth = 480.0;

  /// Diameter of the [AppMark] brand icon widget.
  static const double appMarkSize = 48.0;
}
