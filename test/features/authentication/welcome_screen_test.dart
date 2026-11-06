import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:broke_travelers/app/theme/app_theme.dart';
import 'package:broke_travelers/core/constants/app_constants.dart';
import 'package:broke_travelers/features/authentication/presentation/screens/welcome_screen.dart';

Widget _buildWelcomeScreen({ThemeMode themeMode = ThemeMode.light}) {
  return ProviderScope(
    child: MaterialApp(
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      home: const WelcomeScreen(),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('WelcomeScreen', () {
    testWidgets(
      'renders all content, value lines, disclaimer note, and buttons',
      (WidgetTester tester) async {
        await tester.pumpWidget(_buildWelcomeScreen());
        await tester.pumpAndSettle();

        expect(find.text(AppConstants.appName), findsOneWidget);
        expect(find.text(AppConstants.appTagline), findsOneWidget);

        expect(find.text('Save together'), findsOneWidget);
        expect(find.text('Track everything'), findsOneWidget);
        expect(find.text('Travel further'), findsOneWidget);

        expect(
          find.text(
            "Broke Travelers records your group's savings. It does not hold or move money.",
          ),
          findsOneWidget,
        );

        expect(
          find.widgetWithText(FilledButton, 'Create account'),
          findsOneWidget,
        );
        expect(find.widgetWithText(OutlinedButton, 'Sign in'), findsOneWidget);
      },
    );

    for (final themeMode in [ThemeMode.light, ThemeMode.dark]) {
      final themeName = themeMode == ThemeMode.light ? 'Light' : 'Dark';
      for (final surface in [
        (name: '360x640', size: const Size(360, 640)),
        (name: '320x568', size: const Size(320, 568)),
      ]) {
        testWidgets(
          'renders without overflow on ${surface.name} at text scale 2.0 in $themeName theme',
          (WidgetTester tester) async {
            tester.view.physicalSize =
                surface.size * tester.view.devicePixelRatio;
            addTearDown(tester.view.resetPhysicalSize);

            tester.platformDispatcher.textScaleFactorTestValue = 2.0;
            addTearDown(
              tester.platformDispatcher.clearTextScaleFactorTestValue,
            );

            await tester.pumpWidget(_buildWelcomeScreen(themeMode: themeMode));
            await tester.pumpAndSettle();

            expect(tester.takeException(), isNull);
            expect(find.byType(WelcomeScreen), findsOneWidget);
            expect(find.text(AppConstants.appName), findsOneWidget);
          },
        );
      }
    }
  });
}
