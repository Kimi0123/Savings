import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/app/theme/app_colors.dart';
import 'package:broke_travelers/app/theme/app_semantic_colors.dart';
import 'package:broke_travelers/features/dashboard/presentation/widgets/savings_growth_chart.dart';

/// Test-only WCAG 2.1 relative luminance calculation.
double _relativeLuminance(Color color) {
  double channel(int component) {
    final v = component / 255.0;
    return v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4).toDouble();
  }

  final argb = color.toARGB32();
  final r = channel((argb >> 16) & 0xFF);
  final g = channel((argb >> 8) & 0xFF);
  final b = channel(argb & 0xFF);

  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

/// Computes the contrast ratio between two colors according to WCAG 2.1.
double _contrastRatio(Color c1, Color c2) {
  final l1 = _relativeLuminance(c1);
  final l2 = _relativeLuminance(c2);
  final lighter = max(l1, l2);
  final darker = min(l1, l2);

  return (lighter + 0.05) / (darker + 0.05);
}

/// Computes the alpha composite of a translucent foreground over an opaque background.
Color _composite(Color foreground, double alpha, Color background) {
  final fgArgb = foreground.toARGB32();
  final bgArgb = background.toARGB32();

  final fgR = (fgArgb >> 16) & 0xFF;
  final fgG = (fgArgb >> 8) & 0xFF;
  final fgB = fgArgb & 0xFF;

  final bgR = (bgArgb >> 16) & 0xFF;
  final bgG = (bgArgb >> 8) & 0xFF;
  final bgB = bgArgb & 0xFF;

  final r = ((1 - alpha) * bgR + alpha * fgR).round();
  final g = ((1 - alpha) * bgG + alpha * fgG).round();
  final b = ((1 - alpha) * bgB + alpha * fgB).round();

  return Color.fromARGB(255, r, g, b);
}

void main() {
  group('WCAG 2.1 Contrast Ratio Verification (>= 4.5:1 threshold)', () {
    test('Light theme primary & secondary text contrast', () {
      // Primary text on light surfaces
      expect(
        _contrastRatio(AppColors.lightTextPrimary, AppColors.lightBackground),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(AppColors.lightTextPrimary, AppColors.lightSurface),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(
          AppColors.lightTextPrimary,
          AppColors.lightSurfaceContainer,
        ),
        greaterThanOrEqualTo(4.5),
      );

      // Secondary text on light surfaces
      expect(
        _contrastRatio(AppColors.lightTextSecondary, AppColors.lightBackground),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(AppColors.lightTextSecondary, AppColors.lightSurface),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(
          AppColors.lightTextSecondary,
          AppColors.lightSurfaceContainer,
        ),
        greaterThanOrEqualTo(4.5),
      );
    });

    test('Dark theme primary & secondary text contrast', () {
      // Primary text on dark surfaces
      expect(
        _contrastRatio(AppColors.darkTextPrimary, AppColors.darkBackground),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(AppColors.darkTextPrimary, AppColors.darkSurface),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(
          AppColors.darkTextPrimary,
          AppColors.darkSurfaceContainer,
        ),
        greaterThanOrEqualTo(4.5),
      );

      // Secondary text on dark surfaces
      expect(
        _contrastRatio(AppColors.darkTextSecondary, AppColors.darkBackground),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(AppColors.darkTextSecondary, AppColors.darkSurface),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(
          AppColors.darkTextSecondary,
          AppColors.darkSurfaceContainer,
        ),
        greaterThanOrEqualTo(4.5),
      );
    });

    test('Primary onPrimary and TextButton text contrast', () {
      // Filled button onPrimary on primary
      expect(
        _contrastRatio(AppColors.onPrimary, AppColors.primary),
        greaterThanOrEqualTo(4.5),
      );

      // Light TextButton foreground on light surfaces
      expect(
        _contrastRatio(AppColors.lightPrimaryText, AppColors.lightBackground),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(AppColors.lightPrimaryText, AppColors.lightSurface),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(
          AppColors.lightPrimaryText,
          AppColors.lightSurfaceContainer,
        ),
        greaterThanOrEqualTo(4.5),
      );
    });

    test('Light semantic on-color / base and text / container contrast', () {
      // On-color on base
      expect(
        _contrastRatio(AppColors.lightOnSuccess, AppColors.lightSuccess),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(AppColors.lightOnWarning, AppColors.lightWarning),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(AppColors.lightOnError, AppColors.lightError),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(AppColors.lightOnInfo, AppColors.lightInfo),
        greaterThanOrEqualTo(4.5),
      );

      // Semantic text on semantic container
      expect(
        _contrastRatio(AppColors.lightSuccess, AppColors.lightSuccessContainer),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(AppColors.lightWarning, AppColors.lightWarningContainer),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(AppColors.lightError, AppColors.lightErrorContainer),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(AppColors.lightInfo, AppColors.lightInfoContainer),
        greaterThanOrEqualTo(4.5),
      );
    });

    test('Dark semantic on-color / base and text / container contrast', () {
      // On-color on base
      expect(
        _contrastRatio(AppColors.darkOnSuccess, AppColors.darkSuccess),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(AppColors.darkOnWarning, AppColors.darkWarning),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(AppColors.darkOnError, AppColors.darkError),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(AppColors.darkOnInfo, AppColors.darkInfo),
        greaterThanOrEqualTo(4.5),
      );

      // Semantic text on semantic container
      expect(
        _contrastRatio(AppColors.darkSuccess, AppColors.darkSuccessContainer),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(AppColors.darkWarning, AppColors.darkWarningContainer),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(AppColors.darkError, AppColors.darkErrorContainer),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(AppColors.darkInfo, AppColors.darkInfoContainer),
        greaterThanOrEqualTo(4.5),
      );
    });

    test(
      'brandText contrast on surfaces and avatar tint composite in both themes (>= 4.5:1)',
      () {
        final lightBrandText = AppSemanticColors.light.brandText;
        final darkBrandText = AppSemanticColors.dark.brandText;

        // 1. Light theme brandText on background, surface, surfaceContainer
        expect(
          _contrastRatio(lightBrandText, AppColors.lightBackground),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrastRatio(lightBrandText, AppColors.lightSurface),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrastRatio(lightBrandText, AppColors.lightSurfaceContainer),
          greaterThanOrEqualTo(4.5),
        );

        // 2. Dark theme brandText on background, surface, surfaceContainer
        expect(
          _contrastRatio(darkBrandText, AppColors.darkBackground),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrastRatio(darkBrandText, AppColors.darkSurface),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrastRatio(darkBrandText, AppColors.darkSurfaceContainer),
          greaterThanOrEqualTo(4.5),
        );

        // 3. Avatar tint composite in Light theme
        final lightAvatarComposite = _composite(
          AppColors.primary,
          AppColors.avatarTintAlpha,
          AppColors.lightSurface,
        );
        expect(
          _contrastRatio(lightBrandText, lightAvatarComposite),
          greaterThanOrEqualTo(4.5),
        );

        // 4. Avatar tint composite in Dark theme
        final darkAvatarComposite = _composite(
          AppColors.primary,
          AppColors.avatarTintAlpha,
          AppColors.darkSurface,
        );
        expect(
          _contrastRatio(darkBrandText, darkAvatarComposite),
          greaterThanOrEqualTo(4.5),
        );
      },
    );

    test(
      'Savings growth chart bar colors contrast against card surface (>= 3.0:1)',
      () {
        final lightBrandText = AppSemanticColors.light.brandText;
        final darkBrandText = AppSemanticColors.dark.brandText;

        // 1. Full-emphasis bar color vs surface in both themes (>= 3.0:1)
        final lightFullRatio = _contrastRatio(
          lightBrandText,
          AppColors.lightSurface,
        );
        final darkFullRatio = _contrastRatio(
          darkBrandText,
          AppColors.darkSurface,
        );

        expect(lightFullRatio, greaterThanOrEqualTo(3.0));
        expect(darkFullRatio, greaterThanOrEqualTo(3.0));

        // 2. Reduced-emphasis bar color composite vs surface in both themes (>= 3.0:1)
        final lightComposite = _composite(
          lightBrandText,
          SavingsGrowthChart.currentMonthBarAlpha,
          AppColors.lightSurface,
        );
        final darkComposite = _composite(
          darkBrandText,
          SavingsGrowthChart.currentMonthBarAlpha,
          AppColors.darkSurface,
        );

        final lightReducedRatio = _contrastRatio(
          lightComposite,
          AppColors.lightSurface,
        );
        final darkReducedRatio = _contrastRatio(
          darkComposite,
          AppColors.darkSurface,
        );

        expect(lightReducedRatio, greaterThanOrEqualTo(3.0));
        expect(darkReducedRatio, greaterThanOrEqualTo(3.0));
      },
    );

    test('Input decoration border and text contrast in Light theme', () {
      // 1. Enabled border >= 3.0:1 vs field fill (lightSurfaceContainer) and page background (lightBackground)
      expect(
        _contrastRatio(
          AppColors.lightInputBorder,
          AppColors.lightSurfaceContainer,
        ),
        greaterThanOrEqualTo(3.0),
      );
      expect(
        _contrastRatio(AppColors.lightInputBorder, AppColors.lightBackground),
        greaterThanOrEqualTo(3.0),
      );

      // 2. Focused border >= 3.0:1 vs field fill and page background
      expect(
        _contrastRatio(
          AppColors.lightPrimaryText,
          AppColors.lightSurfaceContainer,
        ),
        greaterThanOrEqualTo(3.0),
      );
      expect(
        _contrastRatio(AppColors.lightPrimaryText, AppColors.lightBackground),
        greaterThanOrEqualTo(3.0),
      );

      // 3. Error border >= 3.0:1 vs field fill and page background
      expect(
        _contrastRatio(AppColors.lightError, AppColors.lightSurfaceContainer),
        greaterThanOrEqualTo(3.0),
      );
      expect(
        _contrastRatio(AppColors.lightError, AppColors.lightBackground),
        greaterThanOrEqualTo(3.0),
      );

      // 4. Error text >= 4.5:1 vs field fill and page background
      expect(
        _contrastRatio(AppColors.lightError, AppColors.lightSurfaceContainer),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(AppColors.lightError, AppColors.lightBackground),
        greaterThanOrEqualTo(4.5),
      );

      // 5. Hint text and label text >= 4.5:1 vs field fill
      expect(
        _contrastRatio(
          AppColors.lightTextSecondary,
          AppColors.lightSurfaceContainer,
        ),
        greaterThanOrEqualTo(4.5),
      );
    });

    test('Input decoration border and text contrast in Dark theme', () {
      // 1. Enabled border >= 3.0:1 vs field fill (darkSurfaceContainer) and page background (darkBackground)
      expect(
        _contrastRatio(
          AppColors.darkInputBorder,
          AppColors.darkSurfaceContainer,
        ),
        greaterThanOrEqualTo(3.0),
      );
      expect(
        _contrastRatio(AppColors.darkInputBorder, AppColors.darkBackground),
        greaterThanOrEqualTo(3.0),
      );

      // 2. Focused border >= 3.0:1 vs field fill and page background
      expect(
        _contrastRatio(AppColors.primary, AppColors.darkSurfaceContainer),
        greaterThanOrEqualTo(3.0),
      );
      expect(
        _contrastRatio(AppColors.primary, AppColors.darkBackground),
        greaterThanOrEqualTo(3.0),
      );

      // 3. Error border >= 3.0:1 vs field fill and page background
      expect(
        _contrastRatio(AppColors.darkError, AppColors.darkSurfaceContainer),
        greaterThanOrEqualTo(3.0),
      );
      expect(
        _contrastRatio(AppColors.darkError, AppColors.darkBackground),
        greaterThanOrEqualTo(3.0),
      );

      // 4. Error text >= 4.5:1 vs field fill and page background
      expect(
        _contrastRatio(AppColors.darkErrorText, AppColors.darkSurfaceContainer),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(AppColors.darkErrorText, AppColors.darkBackground),
        greaterThanOrEqualTo(4.5),
      );

      // 5. Hint text and label text >= 4.5:1 vs field fill
      expect(
        _contrastRatio(
          AppColors.darkTextSecondary,
          AppColors.darkSurfaceContainer,
        ),
        greaterThanOrEqualTo(4.5),
      );
    });
  });
}
