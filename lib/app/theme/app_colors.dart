import 'package:flutter/material.dart';

/// Design tokens and color constants for Broke Travelers.
abstract final class AppColors {
  // Brand Primary
  static const Color primary = Color(0xFF22B879);
  static const Color onPrimary = Color(
    0xFF06130D,
  ); // Near-black green (7.41:1 contrast on #22B879)

  /// Background tint opacity for avatars and circular icon badges.
  static const double avatarTintAlpha = 0.12;

  // Dark Theme Palette
  static const Color darkBackground = Color(0xFF101713);
  static const Color darkSurface = Color(0xFF19241E);
  static const Color darkSurfaceContainer = Color(0xFF1F2D26);
  static const Color darkOutline = Color(0xFF2C3E34);
  static const Color darkInputBorder = Color(0xFF5C7A68);
  static const Color darkTextPrimary = Color(0xFFFFFFFF);
  static const Color darkTextSecondary = Color(0xFF8FA397);

  // Light Theme Palette
  static const Color lightBackground = Color(0xFFF6F8F6);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceContainer = Color(0xFFEEF3F0);
  static const Color lightOutline = Color(0xFFDCE5E0);
  static const Color lightInputBorder = Color(0xFF868D89);
  static const Color lightTextPrimary = Color(0xFF1B2420);
  static const Color lightTextSecondary = Color(0xFF5F6B64);

  // Light Theme Text Green (Darker shade of #22B879 hue achieving >= 4.5:1 on light surfaces)
  static const Color lightPrimaryText = Color(0xFF177D52);

  // Semantic Colors - Light Variants (All on-colors and container-text pairs >= 4.5:1)
  static const Color lightSuccess = Color(0xFF15803D);
  static const Color lightOnSuccess = Color(0xFFFFFFFF);
  static const Color lightSuccessContainer = Color(0xFFDCFCE7);

  static const Color lightWarning = Color(0xFFB45309);
  static const Color lightOnWarning = Color(0xFFFFFFFF);
  static const Color lightWarningContainer = Color(0xFFFEF3C7);

  static const Color lightError = Color(0xFFB91C1C);
  static const Color lightOnError = Color(0xFFFFFFFF);
  static const Color lightErrorContainer = Color(0xFFFEE2E2);

  static const Color lightInfo = Color(0xFF1D4ED8);
  static const Color lightOnInfo = Color(0xFFFFFFFF);
  static const Color lightInfoContainer = Color(0xFFDBEAFE);

  // Semantic Colors - Dark Variants (All on-colors and container-text pairs >= 4.5:1)
  static const Color darkSuccess = Color(0xFF22B879);
  static const Color darkOnSuccess = Color(0xFF06130D);
  static const Color darkSuccessContainer = Color(0xFF133827);

  static const Color darkWarning = Color(0xFFF59E0B);
  static const Color darkOnWarning = Color(0xFF211400);
  static const Color darkWarningContainer = Color(0xFF3D2702);

  static const Color darkError = Color(0xFFEF4444);
  static const Color darkOnError = Color(0xFF330505);
  static const Color darkErrorContainer = Color(0xFF370B0B);
  static const Color darkErrorText = Color(0xFFF87171);

  static const Color darkInfo = Color(0xFF3B82F6);
  static const Color darkOnInfo = Color(0xFF031433);
  static const Color darkInfoContainer = Color(0xFF081B3A);
}
