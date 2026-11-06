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

    for (final themeMode in [ThemeMode.light, ThemeMode.dark]) {
      final themeData = themeMode == ThemeMode.light
          ? AppTheme.light
          : AppTheme.dark;
      final themeName = themeMode == ThemeMode.light ? 'Light' : 'Dark';

      testWidgets(
        'renders all PaymentStatus chips at textScaler 2.0 in 360-wide surface ($themeName) with no overflow',
        (WidgetTester tester) async {
          tester.view.physicalSize = const Size(360, 800);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(
            MaterialApp(
              theme: themeData,
              home: MediaQuery(
                data: const MediaQueryData(
                  size: Size(360, 800),
                  textScaler: TextScaler.linear(2.0),
                ),
                child: Scaffold(
                  body: ListView(
                    children: [
                      for (final status in PaymentStatus.values)
                        Padding(
                          padding: const EdgeInsets.all(8.0),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: AppStatusChip(status: status),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
        },
      );
    }
  });
}
