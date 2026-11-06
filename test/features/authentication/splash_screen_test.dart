import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:broke_travelers/app/theme/app_theme.dart';
import 'package:broke_travelers/core/constants/app_constants.dart';
import 'package:broke_travelers/features/authentication/presentation/screens/splash_screen.dart';

Widget _buildSplashScreen({ThemeMode themeMode = ThemeMode.light}) {
  return ProviderScope(
    child: MaterialApp(
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      home: const SplashScreen(),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('SplashScreen', () {
    testWidgets(
      'renders app mark, title, tagline, progress indicator, and semantics',
      (WidgetTester tester) async {
        final handle = tester.ensureSemantics();
        await tester.pumpWidget(_buildSplashScreen());
        await tester.pump(); // Frame pump for progress indicator

        expect(find.text(AppConstants.appName), findsOneWidget);
        expect(find.text(AppConstants.appTagline), findsOneWidget);
        expect(find.byType(CircularProgressIndicator), findsOneWidget);

        expect(
          find.bySemanticsLabel('Broke Travelers, loading'),
          findsOneWidget,
        );

        handle.dispose();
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

            await tester.pumpWidget(_buildSplashScreen(themeMode: themeMode));
            await tester.pump();

            expect(tester.takeException(), isNull);
            expect(find.byType(SplashScreen), findsOneWidget);
            expect(find.text(AppConstants.appName), findsOneWidget);
          },
        );
      }
    }
  });
}
