import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:broke_travelers/app/theme/app_theme.dart';
import 'package:broke_travelers/features/authentication/data/repositories/mock_auth_repository.dart';
import 'package:broke_travelers/features/authentication/presentation/providers/auth_providers.dart';
import 'package:broke_travelers/features/authentication/presentation/screens/forgot_password_screen.dart';

Widget _buildForgotPasswordScreen({ThemeMode themeMode = ThemeMode.light}) {
  return ProviderScope(
    overrides: [
      authRepositoryProvider.overrideWithValue(
        MockAuthRepository(latency: Duration.zero),
      ),
    ],
    child: MaterialApp(
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      home: const ForgotPasswordScreen(),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('ForgotPasswordScreen', () {
    testWidgets('renders all initial request form UI elements', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_buildForgotPasswordScreen());
      await tester.pumpAndSettle();

      expect(find.text('Reset password'), findsOneWidget);
      expect(
        find.text(
          "Enter the email associated with your account and we'll send you instructions to reset your password.",
        ),
        findsOneWidget,
      );
      expect(find.text('Email'), findsOneWidget);
      expect(find.text('Send reset link'), findsOneWidget);
      expect(find.text('Remembered your password? Sign in'), findsOneWidget);
    });

    testWidgets('validates empty email on submit', (WidgetTester tester) async {
      await tester.pumpWidget(_buildForgotPasswordScreen());
      await tester.pumpAndSettle();

      final submitBtn = find.widgetWithText(FilledButton, 'Send reset link');
      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(find.text('Enter your email'), findsOneWidget);
    });

    testWidgets('validates invalid email format on submit', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_buildForgotPasswordScreen());
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Email'),
        'invalidemail',
      );
      final submitBtn = find.widgetWithText(FilledButton, 'Send reset link');
      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(find.text('Enter a valid email address'), findsOneWidget);
    });

    testWidgets('submitting valid email switches to confirmation view', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_buildForgotPasswordScreen());
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Email'),
        'test@example.com',
      );
      final submitBtn = find.widgetWithText(FilledButton, 'Send reset link');
      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      // Form is replaced with confirmation
      expect(find.byIcon(LucideIcons.mailCheck), findsOneWidget);
      expect(find.text('Check your email'), findsOneWidget);
      expect(
        find.text(
          "If an account exists for that email, we've sent reset instructions.",
        ),
        findsOneWidget,
      );
      expect(find.text('Back to sign in'), findsOneWidget);
      expect(find.byType(TextFormField), findsNothing);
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
              _buildForgotPasswordScreen(themeMode: themeMode),
            );
            await tester.pumpAndSettle();

            expect(tester.takeException(), isNull);
            expect(find.text('Reset password'), findsOneWidget);
          },
        );
      }
    }
  });
}
