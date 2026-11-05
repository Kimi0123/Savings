import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:broke_travelers/app/theme/app_theme.dart';
import 'package:broke_travelers/shared/enums/payment_status.dart';
import 'package:broke_travelers/shared/widgets/app_status_chip.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('AppStatusChip', () {
    for (final themeMode in [ThemeMode.light, ThemeMode.dark]) {
      final themeData = themeMode == ThemeMode.light
          ? AppTheme.light
          : AppTheme.dark;
      final themeName = themeMode == ThemeMode.light ? 'Light' : 'Dark';

      group('in $themeName theme', () {
        for (final status in PaymentStatus.values) {
          testWidgets('renders icon and label for ${status.name}', (
            WidgetTester tester,
          ) async {
            await tester.pumpWidget(
              MaterialApp(
                theme: themeData,
                home: Scaffold(
                  body: Center(child: AppStatusChip(status: status)),
                ),
              ),
            );
            await tester.pumpAndSettle();

            // Label text is visible
            expect(find.text(status.label), findsOneWidget);

            // Icon is visible
            expect(find.byType(Icon), findsOneWidget);

            // Semantics has status label
            expect(
              tester.getSemantics(find.byType(AppStatusChip)),
              matchesSemantics(label: status.label),
            );
          });
        }
      });
    }
  });
}
