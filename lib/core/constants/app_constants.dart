/// Core application constants for Broke Travelers.
///
/// Centralizes all domain rules, branding, and monetary standards
/// so they are never hardcoded across UI or business logic.
abstract class AppConstants {
  // App Branding
  static const String appName = 'Broke Travelers';
  static const String appTagline =
      'Save together. Track everything. Travel further.';

  // Currency & Locale
  static const String currencyCode = 'NPR';
  static const String currencySymbol = 'Rs.';
  static const String defaultLocale = 'en_US';

  // Group Financial Rules (Four friends savings target)
  static const int totalMembers = 4;
  static const int monthlyContributionPerMemberNpr = 700;
  static const int monthlyGroupTargetNpr = 2800; // 4 * 700
  static const int contributionDeadlineDayOfMonth = 5;

  // Decimal-safe monetary conversions (1 NPR = 100 Paisa)
  // Financial Rule: Never use floating-point double for financial calculations.
  static const int paisaPerNpr = 100;
  static const int monthlyContributionPerMemberPaisa =
      monthlyContributionPerMemberNpr * paisaPerNpr; // 70,000 paisa
  static const int monthlyGroupTargetPaisa =
      monthlyGroupTargetNpr * paisaPerNpr; // 280,000 paisa

  // Spacing & Grid System (4px baseline increments)
  static const double space4 = 4.0;
  static const double space8 = 8.0;
  static const double space12 = 12.0;
  static const double space16 = 16.0;
  static const double space20 = 20.0;
  static const double space24 = 24.0;
  static const double space32 = 32.0;
  static const double space40 = 40.0;

  // UI Dimensions & Radii
  static const double radiusSmall = 8.0;
  static const double radiusMedium = 12.0;
  static const double radiusLarge = 16.0;
  static const double radiusXLarge = 24.0;
}
