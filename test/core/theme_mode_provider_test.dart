import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/core/providers/theme_mode_provider.dart';

void main() {
  test(
    'themeModeProvider defaults to ThemeMode.system and updates state correctly',
    () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      // Initial default state must be system
      expect(container.read(themeModeProvider), equals(ThemeMode.system));

      // Update to dark
      container.read(themeModeProvider.notifier).setThemeMode(ThemeMode.dark);
      expect(container.read(themeModeProvider), equals(ThemeMode.dark));

      // Update to light
      container.read(themeModeProvider.notifier).setThemeMode(ThemeMode.light);
      expect(container.read(themeModeProvider), equals(ThemeMode.light));

      // Update back to system
      container.read(themeModeProvider.notifier).setThemeMode(ThemeMode.system);
      expect(container.read(themeModeProvider), equals(ThemeMode.system));
    },
  );
}
