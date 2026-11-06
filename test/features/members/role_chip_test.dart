import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:broke_travelers/app/theme/app_theme.dart';
import 'package:broke_travelers/features/members/presentation/widgets/role_chip.dart';
import 'package:broke_travelers/shared/enums/group_role.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('RoleChip', () {
    for (final themeMode in [ThemeMode.light, ThemeMode.dark]) {
      final themeData = themeMode == ThemeMode.light
          ? AppTheme.light
          : AppTheme.dark;
      final themeName = themeMode == ThemeMode.light ? 'Light' : 'Dark';

      group('in $themeName theme', () {
        for (final role in GroupRole.values) {
          testWidgets('renders icon and label for ${role.name}', (
            WidgetTester tester,
          ) async {
            await tester.pumpWidget(
              MaterialApp(
                theme: themeData,
                home: Scaffold(
                  body: Center(child: RoleChip(role: role)),
                ),
              ),
            );
            await tester.pumpAndSettle();

            // Label text is visible
            expect(find.text(role.label), findsOneWidget);

            // Icon is visible and matches role
            final expectedIcon = switch (role) {
              GroupRole.owner => LucideIcons.crown,
              GroupRole.treasurer => LucideIcons.landmark,
              GroupRole.member => LucideIcons.user,
            };
            expect(find.byIcon(expectedIcon), findsOneWidget);

            // Semantics has role label
            expect(
              tester.getSemantics(find.byType(RoleChip)),
              matchesSemantics(label: role.label),
            );
          });
        }
      });
    }
  });
}
