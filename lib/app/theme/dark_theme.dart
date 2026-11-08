import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'theme_builder.dart';

/// Dark theme palette configuration.
const AppThemePalette darkPalette = AppThemePalette(
  brightness: Brightness.dark,
  primary: AppColors.primary,
  onPrimary: AppColors.onPrimary,
  primaryText: AppColors.primary,
  background: AppColors.darkBackground,
  surface: AppColors.darkSurface,
  surfaceContainer: AppColors.darkSurfaceContainer,
  outline: AppColors.darkOutline,
  outlineVariant: Color(0xFF223229),
  textPrimary: AppColors.darkTextPrimary,
  textSecondary: AppColors.darkTextSecondary,
  error: AppColors.darkError,
  onError: AppColors.darkOnError,
  inputBorder: AppColors.darkInputBorder,
  inputFocusedBorder: AppColors.primary,
  inputErrorText: AppColors.darkErrorText,
);

/// Builds the dark [ThemeData] for Broke Travelers.
ThemeData buildDarkTheme() => buildThemeFromPalette(darkPalette);
