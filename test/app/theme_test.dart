import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:broke_travelers/app/theme/app_colors.dart';
import 'package:broke_travelers/app/theme/app_semantic_colors.dart';
import 'package:broke_travelers/app/theme/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('AppTheme Specifications', () {
    test('Light theme adheres to design requirements', () {
      final theme = AppTheme.light;

      expect(theme.useMaterial3, isTrue);
      expect(theme.colorScheme.primary, equals(AppColors.primary));
      expect(theme.colorScheme.primary, equals(const Color(0xFF22B879)));
      expect(theme.scaffoldBackgroundColor, equals(AppColors.lightBackground));
      expect(theme.scaffoldBackgroundColor, equals(const Color(0xFFF6F8F6)));
      expect(theme.colorScheme.surface, equals(AppColors.lightSurface));
      expect(theme.colorScheme.surface, equals(const Color(0xFFFFFFFF)));
      expect(theme.colorScheme.onPrimary, equals(AppColors.onPrimary));
      expect(theme.colorScheme.onPrimary, equals(const Color(0xFF06130D)));
      final semantic = theme.extension<AppSemanticColors>();
      expect(semantic, isNotNull);
      expect(semantic?.brandText, equals(AppColors.lightPrimaryText));
    });

    test('Dark theme adheres to design requirements', () {
      final theme = AppTheme.dark;

      expect(theme.useMaterial3, isTrue);
      expect(theme.colorScheme.primary, equals(AppColors.primary));
      expect(theme.colorScheme.primary, equals(const Color(0xFF22B879)));
      expect(theme.scaffoldBackgroundColor, equals(AppColors.darkBackground));
      expect(theme.scaffoldBackgroundColor, equals(const Color(0xFF101713)));
      expect(theme.colorScheme.surface, equals(AppColors.darkSurface));
      expect(theme.colorScheme.surface, equals(const Color(0xFF19241E)));
      expect(theme.colorScheme.onPrimary, equals(AppColors.onPrimary));
      expect(theme.colorScheme.onPrimary, equals(const Color(0xFF06130D)));
      final semantic = theme.extension<AppSemanticColors>();
      expect(semantic, isNotNull);
      expect(semantic?.brandText, equals(AppColors.primary));
    });
  });
}
