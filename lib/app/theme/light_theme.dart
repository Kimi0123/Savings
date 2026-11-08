import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'theme_builder.dart';

/// Light theme palette configuration.
const AppThemePalette lightPalette = AppThemePalette(
  brightness: Brightness.light,
  primary: AppColors.primary,
  onPrimary: AppColors.onPrimary,
  primaryText: AppColors.lightPrimaryText,
  background: AppColors.lightBackground,
  surface: AppColors.lightSurface,
  surfaceContainer: AppColors.lightSurfaceContainer,
  outline: AppColors.lightOutline,
  outlineVariant: Color(0xFFE8EFEA),
  textPrimary: AppColors.lightTextPrimary,
  textSecondary: AppColors.lightTextSecondary,
  error: AppColors.lightError,
  onError: AppColors.lightOnError,
  inputBorder: AppColors.lightInputBorder,
  inputFocusedBorder: AppColors.lightPrimaryText,
  inputErrorText: AppColors.lightError,
);

/// Builds the light [ThemeData] for Broke Travelers.
ThemeData buildLightTheme() => buildThemeFromPalette(lightPalette);
