import 'package:flutter/material.dart';

/// Design tokens and color palette for Broke Travelers.
///
/// Implements a modern, minimal, polished fintech aesthetic
/// adhering to the Emerald Green (#22B879) brand direction.
abstract class AppColors {
  // Brand Colors
  static const Color primary = Color(0xFF22B879);
  static const Color primaryLight = Color(0xFF45CE92);
  static const Color primaryDark = Color(0xFF178D5B);
  static const Color primaryContainer = Color(0xFF183D2D);

  // Dark Theme Palette
  static const Color darkBackground = Color(0xFF101713);
  static const Color darkSurface = Color(0xFF19241E);
  static const Color darkSurfaceVariant = Color(0xFF202E27);
  static const Color darkCard = Color(0xFF1C2822);
  static const Color darkBorder = Color(0xFF283B32);
  static const Color darkTextPrimary = Color(0xFFFFFFFF);
  static const Color darkTextSecondary = Color(0xFF8E9F96);
  static const Color darkTextMuted = Color(0xFF5B6E64);

  // Light Theme Palette
  static const Color lightBackground = Color(0xFFF6F8F6);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceVariant = Color(0xFFEDF2EE);
  static const Color lightCard = Color(0xFFFFFFFF);
  static const Color lightBorder = Color(0xFFE2EBE5);
  static const Color lightTextPrimary = Color(0xFF111814);
  static const Color lightTextSecondary = Color(0xFF5E7167);
  static const Color lightTextMuted = Color(0xFF8C9E95);

  // Functional & Financial Status Colors
  static const Color success = Color(0xFF22B879);
  static const Color warning = Color(0xFFF59E0B);
  static const Color danger = Color(0xFFEF4444);
  static const Color info = Color(0xFF3B82F6);

  // Payment Method Brand Colors
  static const Color esewa = Color(0xFF60BB46);
  static const Color khalti = Color(0xFF5C2D91);
  static const Color bankTransfer = Color(0xFF1E3A8A);
  static const Color cash = Color(0xFF0D9488);
}
