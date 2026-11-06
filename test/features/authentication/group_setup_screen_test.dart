import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:broke_travelers/app/theme/app_theme.dart';
import 'package:broke_travelers/features/group/presentation/screens/group_setup_screen.dart';

Widget _buildGroupSetupScreen({ThemeMode themeMode = ThemeMode.light}) {
  return ProviderScope(
    child: MaterialApp(
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      home: const GroupSetupScreen(),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('GroupSetupScreen', () {
    testWidgets('renders create-group content and sign out button', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_buildGroupSetupScreen());
      await tester.pumpAndSettle();

      expect(find.text('Create a group'), findsOneWidget);
      expect(
        find.text('Have an invitation? Joining with a code is coming soon.'),
        findsOneWidget,
      );
      expect(find.widgetWithText(OutlinedButton, 'Sign out'), findsOneWidget);
    });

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

            await tester.pumpWidget(
              _buildGroupSetupScreen(themeMode: themeMode),
            );
            await tester.pumpAndSettle();

            expect(tester.takeException(), isNull);
            expect(find.byType(GroupSetupScreen), findsOneWidget);
            expect(find.text('Create a group'), findsOneWidget);
          },
        );
      }
    }
  });
}
