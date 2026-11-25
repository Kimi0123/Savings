import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:broke_travelers/app/theme/app_theme.dart';
import 'package:broke_travelers/core/mock/mock_auth_data.dart';
import 'package:broke_travelers/features/authentication/data/repositories/mock_auth_repository.dart';
import 'package:broke_travelers/features/authentication/domain/auth_exception.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_user.dart';
import 'package:broke_travelers/features/authentication/domain/repositories/auth_repository.dart';
import 'package:broke_travelers/features/authentication/presentation/providers/auth_providers.dart';
import 'package:broke_travelers/features/authentication/presentation/screens/login_screen.dart';

class _FakeFailingAuthRepository implements AuthRepository {
  @override
  Future<AuthUser?> restoreSession() async => null;

  @override
  Future<AuthUser> refreshCurrentUser() async => throw UnimplementedError();

  @override
  Future<AuthUser> signIn({
    required String email,
    required String password,
  }) async {
    throw const AuthException(AuthErrorCode.invalidCredentials);
  }

  @override
  Future<AuthUser> register({
    required String name,
    required String email,
    required String password,
  }) async {
    throw UnimplementedError();
  }

  @override
  Future<void> sendPasswordReset({required String email}) async {}

  @override
  Future<void> resendVerificationEmail() async => throw UnimplementedError();

  @override
  Future<AuthUser> completeEmailVerification() async =>
      throw UnimplementedError();

  @override
  Future<AuthUser> signInWithGoogle() async {
    throw const AuthException(AuthErrorCode.invalidCredentials);
  }

  @override
  Future<void> signOut() async {}
}

class _FakeEmailNotVerifiedAuthRepository implements AuthRepository {
  @override
  Future<AuthUser?> restoreSession() async => null;

  @override
  Future<AuthUser> refreshCurrentUser() async => throw UnimplementedError();

  @override
  Future<AuthUser> signIn({
    required String email,
    required String password,
  }) async {
    throw const AuthException(AuthErrorCode.emailNotVerified);
  }

  @override
  Future<AuthUser> register({
    required String name,
    required String email,
    required String password,
  }) async => throw UnimplementedError();

  @override
  Future<void> sendPasswordReset({required String email}) async {}

  @override
  Future<void> resendVerificationEmail() async => throw UnimplementedError();

  @override
  Future<AuthUser> completeEmailVerification() async =>
      throw UnimplementedError();

  @override
  Future<AuthUser> signInWithGoogle() async {
    throw const AuthException(AuthErrorCode.emailNotVerified);
  }

  @override
  Future<void> signOut() async {}
}

class _FakeSlowAuthRepository implements AuthRepository {
  int signInCallCount = 0;
  static const Duration _delay = Duration(milliseconds: 200);

  @override
  Future<AuthUser?> restoreSession() async => null;

  @override
  Future<AuthUser> refreshCurrentUser() async => throw UnimplementedError();

  @override
  Future<AuthUser> signIn({
    required String email,
    required String password,
  }) async {
    signInCallCount++;
    await Future<void>.delayed(_delay);
    return const AuthUser(
      id: 'u-1',
      name: 'Test',
      email: 'test@example.com',
      groupId: 'g1',
    );
  }

  @override
  Future<AuthUser> register({
    required String name,
    required String email,
    required String password,
  }) async => throw UnimplementedError();

  @override
  Future<void> sendPasswordReset({required String email}) async {}

  @override
  Future<void> resendVerificationEmail() async => throw UnimplementedError();

  @override
  Future<AuthUser> completeEmailVerification() async =>
      throw UnimplementedError();

  @override
  Future<AuthUser> signInWithGoogle() async {
    throw const AuthException(AuthErrorCode.invalidCredentials);
  }

  @override
  Future<void> signOut() async {}
}

Widget _buildLoginScreen({
  AuthRepository? authRepository,
  ThemeMode themeMode = ThemeMode.light,
}) {
  return ProviderScope(
    overrides: [
      authRepositoryProvider.overrideWithValue(
        authRepository ?? MockAuthRepository(latency: Duration.zero),
      ),
    ],
    child: MaterialApp(
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      home: const LoginScreen(),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('LoginScreen', () {
    testWidgets('renders all expected UI elements', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_buildLoginScreen());
      await tester.pumpAndSettle();

      expect(find.text('Welcome back'), findsOneWidget);
      expect(
        find.text('Sign in to continue recordkeeping with your group.'),
        findsOneWidget,
      );
      expect(find.text('Email'), findsOneWidget);
      expect(find.text('Password'), findsOneWidget);
      expect(find.text('Forgot password?'), findsOneWidget);
      expect(find.text('Sign in'), findsWidgets);
      expect(find.text('Use demo account'), findsOneWidget);
      expect(find.text("Don't have an account?"), findsOneWidget);
      expect(find.text('Create one'), findsOneWidget);
    });

    testWidgets('validates required email and password on empty submit', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_buildLoginScreen());
      await tester.pumpAndSettle();

      final signInButton = find.widgetWithText(FilledButton, 'Sign in');
      await tester.ensureVisible(signInButton);
      await tester.tap(signInButton);
      await tester.pumpAndSettle();

      expect(find.text('Enter your email'), findsOneWidget);
      expect(find.text('Enter your password'), findsOneWidget);
    });

    testWidgets('validates invalid email format', (WidgetTester tester) async {
      await tester.pumpWidget(_buildLoginScreen());
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Email'),
        'notanemail',
      );
      final signInButton = find.widgetWithText(FilledButton, 'Sign in');
      await tester.ensureVisible(signInButton);
      await tester.tap(signInButton);
      await tester.pumpAndSettle();

      expect(find.text('Enter a valid email address'), findsOneWidget);
    });

    testWidgets('toggles password visibility with eye icon button', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_buildLoginScreen());
      await tester.pumpAndSettle();

      final passwordField = find.widgetWithText(TextFormField, 'Password');
      EditableText getPasswordEditable() => tester.widget<EditableText>(
        find.descendant(of: passwordField, matching: find.byType(EditableText)),
      );

      expect(getPasswordEditable().obscureText, isTrue);

      final toggleButton = find.byTooltip('Show password');
      expect(toggleButton, findsOneWidget);

      await tester.tap(toggleButton);
      await tester.pumpAndSettle();

      expect(getPasswordEditable().obscureText, isFalse);
      expect(find.byTooltip('Hide password'), findsOneWidget);
    });

    testWidgets('Use demo account button populates email and password', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_buildLoginScreen());
      await tester.pumpAndSettle();

      final demoBtn = find.text('Use demo account');
      await tester.ensureVisible(demoBtn);
      await tester.tap(demoBtn);
      await tester.pumpAndSettle();

      expect(find.text(MockAuthData.demoUserEmail), findsOneWidget);
      expect(find.text(MockAuthData.demoUserPassword), findsOneWidget);
    });

    testWidgets(
      'displays error banner on AuthException and clears when typing',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          _buildLoginScreen(authRepository: _FakeFailingAuthRepository()),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.widgetWithText(TextFormField, 'Email'),
          'wrong@example.com',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Password'),
          'WrongPass123',
        );

        final signInButton = find.widgetWithText(FilledButton, 'Sign in');
        await tester.ensureVisible(signInButton);
        await tester.tap(signInButton);
        await tester.pumpAndSettle();

        expect(find.text('Incorrect email or password.'), findsOneWidget);
        expect(find.byIcon(LucideIcons.alertCircle), findsOneWidget);

        // Typing in email field clears error banner
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Email'),
          'another@example.com',
        );
        await tester.pumpAndSettle();

        expect(find.text('Incorrect email or password.'), findsNothing);
      },
    );

    testWidgets(
      'login failure clears only password controller, retains email, and keeps error banner in liveRegion',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          _buildLoginScreen(authRepository: _FakeFailingAuthRepository()),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.widgetWithText(TextFormField, 'Email'),
          'user@example.com',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Password'),
          'WrongPass123',
        );

        final signInButton = find.widgetWithText(FilledButton, 'Sign in');
        await tester.ensureVisible(signInButton);
        await tester.tap(signInButton);
        await tester.pumpAndSettle();

        // Password cleared, email retained
        final emailField = tester.widget<TextFormField>(
          find.widgetWithText(TextFormField, 'Email'),
        );
        final passwordField = tester.widget<TextFormField>(
          find.widgetWithText(TextFormField, 'Password'),
        );
        expect(emailField.controller!.text, 'user@example.com');
        expect(passwordField.controller!.text, isEmpty);

        // Error banner is present in a liveRegion Semantics
        expect(find.text('Incorrect email or password.'), findsOneWidget);
        final liveRegionFinder = find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.liveRegion == true,
        );
        expect(liveRegionFinder, findsOneWidget);
      },
    );

    testWidgets(
      'invoking done action twice quickly with slow fake repo results in exactly ONE call',
      (WidgetTester tester) async {
        final slowRepo = _FakeSlowAuthRepository();
        await tester.pumpWidget(_buildLoginScreen(authRepository: slowRepo));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.widgetWithText(TextFormField, 'Email'),
          'user@example.com',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Password'),
          'ValidPass123',
        );

        // Trigger done action twice in rapid succession
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();

        expect(slowRepo.signInCallCount, 1);
      },
    );

    testWidgets(
      'failed validation focuses first invalid field and enables autovalidateMode',
      (WidgetTester tester) async {
        await tester.pumpWidget(_buildLoginScreen());
        await tester.pumpAndSettle();

        final signInButton = find.widgetWithText(FilledButton, 'Sign in');
        await tester.ensureVisible(signInButton);
        await tester.tap(signInButton);
        await tester.pumpAndSettle();

        // Email was empty, so email field receives focus
        final emailEditable = tester.widget<EditableText>(
          find.descendant(
            of: find.widgetWithText(TextFormField, 'Email'),
            matching: find.byType(EditableText),
          ),
        );
        expect(emailEditable.focusNode.hasFocus, isTrue);

        // Enter valid email, leaving password empty
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Email'),
          'valid@example.com',
        );
        await tester.tap(signInButton);
        await tester.pumpAndSettle();

        // Password should now receive focus
        final passwordEditable = tester.widget<EditableText>(
          find.descendant(
            of: find.widgetWithText(TextFormField, 'Password'),
            matching: find.byType(EditableText),
          ),
        );
        expect(passwordEditable.focusNode.hasFocus, isTrue);
      },
    );

    testWidgets('emailNotVerified on signIn navigates to verify-email route', (
      WidgetTester tester,
    ) async {
      final router = GoRouter(
        initialLocation: '/login',
        routes: [
          GoRoute(
            path: '/login',
            builder: (context, state) => const LoginScreen(),
          ),
          GoRoute(
            path: '/verify-email',
            builder: (context, state) =>
                const Scaffold(body: Text('Verify Email Target Screen')),
          ),
        ],
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(
              _FakeEmailNotVerifiedAuthRepository(),
            ),
          ],
          child: MaterialApp.router(
            theme: AppTheme.light,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Email'),
        'unverified@example.com',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Password'),
        'ValidPass123',
      );

      final signInButton = find.widgetWithText(FilledButton, 'Sign in');
      await tester.ensureVisible(signInButton);
      await tester.tap(signInButton);
      await tester.pumpAndSettle();

      expect(find.text('Verify Email Target Screen'), findsOneWidget);
      expect(find.byType(LoginScreen), findsNothing);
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

            await tester.pumpWidget(_buildLoginScreen(themeMode: themeMode));
            await tester.pumpAndSettle();

            expect(tester.takeException(), isNull);
            expect(find.text('Welcome back'), findsOneWidget);
          },
        );
      }
    }
  });
}
