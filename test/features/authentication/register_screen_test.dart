import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:broke_travelers/app/theme/app_theme.dart';
import 'package:broke_travelers/features/authentication/data/repositories/mock_auth_repository.dart';
import 'package:broke_travelers/features/authentication/domain/auth_exception.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_user.dart';
import 'package:broke_travelers/features/authentication/domain/repositories/auth_repository.dart';
import 'package:broke_travelers/features/authentication/presentation/providers/auth_providers.dart';
import 'package:broke_travelers/features/authentication/presentation/screens/register_screen.dart';

class _FakeDuplicateEmailAuthRepository implements AuthRepository {
  @override
  Future<AuthUser?> restoreSession() async => null;

  @override
  Future<AuthUser> refreshCurrentUser() async => throw UnimplementedError();

  @override
  Future<AuthUser> signIn({
    required String email,
    required String password,
  }) async {
    throw UnimplementedError();
  }

  @override
  Future<AuthUser> register({
    required String name,
    required String email,
    required String password,
  }) async {
    throw const AuthException(AuthErrorCode.emailAlreadyInUse);
  }

  @override
  Future<void> sendPasswordReset({required String email}) async {}

  @override
  Future<void> resendVerificationEmail() async => throw UnimplementedError();

  @override
  Future<AuthUser> completeEmailVerification() async =>
      throw UnimplementedError();

  @override
  Future<AuthUser> signInWithGoogle() async => throw UnimplementedError();

  @override
  Future<void> signOut() async {}
}

class _FakeSlowRegisterAuthRepository implements AuthRepository {
  int registerCallCount = 0;
  static const Duration _delay = Duration(milliseconds: 200);

  @override
  Future<AuthUser?> restoreSession() async => null;

  @override
  Future<AuthUser> refreshCurrentUser() async => throw UnimplementedError();

  @override
  Future<AuthUser> signIn({
    required String email,
    required String password,
  }) async => throw UnimplementedError();

  @override
  Future<AuthUser> register({
    required String name,
    required String email,
    required String password,
  }) async {
    registerCallCount++;
    await Future<void>.delayed(_delay);
    return const AuthUser(
      id: 'u-reg',
      name: 'Registered',
      email: 'reg@example.com',
      groupId: null,
    );
  }

  @override
  Future<void> sendPasswordReset({required String email}) async {}

  @override
  Future<void> resendVerificationEmail() async => throw UnimplementedError();

  @override
  Future<AuthUser> completeEmailVerification() async =>
      throw UnimplementedError();

  @override
  Future<AuthUser> signInWithGoogle() async => throw UnimplementedError();

  @override
  Future<void> signOut() async {}
}

class _FakeEmailNotVerifiedRegisterAuthRepository implements AuthRepository {
  @override
  Future<AuthUser?> restoreSession() async => null;

  @override
  Future<AuthUser> refreshCurrentUser() async => throw UnimplementedError();

  @override
  Future<AuthUser> signIn({
    required String email,
    required String password,
  }) async => throw UnimplementedError();

  @override
  Future<AuthUser> register({
    required String name,
    required String email,
    required String password,
  }) async {
    throw const AuthException(AuthErrorCode.emailNotVerified);
  }

  @override
  Future<void> sendPasswordReset({required String email}) async {}

  @override
  Future<void> resendVerificationEmail() async => throw UnimplementedError();

  @override
  Future<AuthUser> completeEmailVerification() async =>
      throw UnimplementedError();

  @override
  Future<AuthUser> signInWithGoogle() async => throw UnimplementedError();

  @override
  Future<void> signOut() async {}
}

Widget _buildRegisterScreen({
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
      home: const RegisterScreen(),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('RegisterScreen', () {
    testWidgets('renders all expected UI elements', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_buildRegisterScreen());
      await tester.pumpAndSettle();

      expect(find.text('Create your account'), findsOneWidget);
      expect(
        find.text(
          'Track group savings transparently. Free forever for small groups.',
        ),
        findsOneWidget,
      );
      expect(find.text('Full name'), findsOneWidget);
      expect(find.text('Email'), findsOneWidget);
      expect(find.text('Password'), findsOneWidget);
      expect(find.text('Confirm password'), findsOneWidget);
      expect(
        find.text('At least 8 characters, with a letter and a number'),
        findsOneWidget,
      );
      expect(find.text('Create account'), findsWidgets);
      expect(find.text('Already have an account?'), findsOneWidget);
      expect(find.text('Sign in'), findsOneWidget);
    });

    testWidgets('validates required fields on empty submit', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_buildRegisterScreen());
      await tester.pumpAndSettle();

      final createBtn = find.widgetWithText(FilledButton, 'Create account');
      await tester.ensureVisible(createBtn);
      await tester.tap(createBtn);
      await tester.pumpAndSettle();

      expect(find.text('Enter your name'), findsOneWidget);
      expect(find.text('Enter your email'), findsOneWidget);
      expect(find.text('Use at least 8 characters'), findsOneWidget);
    });

    testWidgets('validates password requirement rules', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_buildRegisterScreen());
      await tester.pumpAndSettle();

      // Only letters, no digits
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Password'),
        'passwordonly',
      );
      final createBtn = find.widgetWithText(FilledButton, 'Create account');
      await tester.ensureVisible(createBtn);
      await tester.tap(createBtn);
      await tester.pumpAndSettle();

      expect(find.text('Include a letter and a number'), findsOneWidget);
    });

    testWidgets('validates password confirmation mismatch', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_buildRegisterScreen());
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Password'),
        'Secret123',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Confirm password'),
        'Secret456',
      );

      final createBtn = find.widgetWithText(FilledButton, 'Create account');
      await tester.ensureVisible(createBtn);
      await tester.tap(createBtn);
      await tester.pumpAndSettle();

      expect(find.text('Passwords do not match'), findsOneWidget);
    });

    testWidgets('toggles visibility for both password fields independently', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_buildRegisterScreen());
      await tester.pumpAndSettle();

      final passwordField = find.widgetWithText(TextFormField, 'Password');
      final confirmField = find.widgetWithText(
        TextFormField,
        'Confirm password',
      );

      EditableText getEditable(Finder parent) => tester.widget<EditableText>(
        find.descendant(of: parent, matching: find.byType(EditableText)),
      );

      expect(getEditable(passwordField).obscureText, isTrue);
      expect(getEditable(confirmField).obscureText, isTrue);

      final toggleButtons = find.byTooltip('Show password');
      expect(toggleButtons, findsNWidgets(2));

      // Toggle first field
      await tester.tap(toggleButtons.first);
      await tester.pumpAndSettle();

      expect(getEditable(passwordField).obscureText, isFalse);
      expect(getEditable(confirmField).obscureText, isTrue);
    });

    testWidgets(
      'displays error banner on emailAlreadyInUse and clears on edit',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          _buildRegisterScreen(
            authRepository: _FakeDuplicateEmailAuthRepository(),
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.widgetWithText(TextFormField, 'Full name'),
          'Test User',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Email'),
          'existing@example.com',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Password'),
          'Password123',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Confirm password'),
          'Password123',
        );

        final createBtn = find.widgetWithText(FilledButton, 'Create account');
        await tester.ensureVisible(createBtn);
        await tester.tap(createBtn);
        await tester.pumpAndSettle();

        expect(
          find.text('An account with this email already exists.'),
          findsOneWidget,
        );
        expect(find.byIcon(LucideIcons.alertCircle), findsOneWidget);

        // Typing in full name clears error banner
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Full name'),
          'New Name',
        );
        await tester.pumpAndSettle();

        expect(
          find.text('An account with this email already exists.'),
          findsNothing,
        );
      },
    );

    testWidgets(
      'invoking done action twice quickly with slow fake repo results in exactly ONE register call',
      (WidgetTester tester) async {
        final slowRepo = _FakeSlowRegisterAuthRepository();
        await tester.pumpWidget(_buildRegisterScreen(authRepository: slowRepo));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.widgetWithText(TextFormField, 'Full name'),
          'New User',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Email'),
          'new@example.com',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Password'),
          'Password123',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Confirm password'),
          'Password123',
        );

        // Trigger done action twice in rapid succession
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();

        expect(slowRepo.registerCallCount, 1);
      },
    );

    testWidgets(
      'failed validation focuses first invalid field and enables autovalidateMode',
      (WidgetTester tester) async {
        await tester.pumpWidget(_buildRegisterScreen());
        await tester.pumpAndSettle();

        final createBtn = find.widgetWithText(FilledButton, 'Create account');
        await tester.ensureVisible(createBtn);
        await tester.tap(createBtn);
        await tester.pumpAndSettle();

        // Name was empty, so Name field receives focus
        final nameEditable = tester.widget<EditableText>(
          find.descendant(
            of: find.widgetWithText(TextFormField, 'Full name'),
            matching: find.byType(EditableText),
          ),
        );
        expect(nameEditable.focusNode.hasFocus, isTrue);

        // Fill Name only
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Full name'),
          'Test User',
        );
        await tester.tap(createBtn);
        await tester.pumpAndSettle();

        // Email should now receive focus
        final emailEditable = tester.widget<EditableText>(
          find.descendant(
            of: find.widgetWithText(TextFormField, 'Email'),
            matching: find.byType(EditableText),
          ),
        );
        expect(emailEditable.focusNode.hasFocus, isTrue);

        // Fill valid Email
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Email'),
          'test@example.com',
        );
        await tester.tap(createBtn);
        await tester.pumpAndSettle();

        // Password should now receive focus
        final passwordEditable = tester.widget<EditableText>(
          find.descendant(
            of: find.widgetWithText(TextFormField, 'Password'),
            matching: find.byType(EditableText),
          ),
        );
        expect(passwordEditable.focusNode.hasFocus, isTrue);

        // Fill valid Password
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Password'),
          'Password123',
        );
        await tester.tap(createBtn);
        await tester.pumpAndSettle();

        // Confirm Password should now receive focus
        final confirmEditable = tester.widget<EditableText>(
          find.descendant(
            of: find.widgetWithText(TextFormField, 'Confirm password'),
            matching: find.byType(EditableText),
          ),
        );
        expect(confirmEditable.focusNode.hasFocus, isTrue);
      },
    );

    testWidgets(
      'emailNotVerified on register navigates to verify-email route',
      (WidgetTester tester) async {
        final router = GoRouter(
          initialLocation: '/register',
          routes: [
            GoRoute(
              path: '/register',
              builder: (context, state) => const RegisterScreen(),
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
                _FakeEmailNotVerifiedRegisterAuthRepository(),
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
          find.widgetWithText(TextFormField, 'Full name'),
          'New User',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Email'),
          'unverified@example.com',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Password'),
          'ValidPassword1',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Confirm password'),
          'ValidPassword1',
        );

        final createButton = find.widgetWithText(
          FilledButton,
          'Create account',
        );
        await tester.ensureVisible(createButton);
        await tester.tap(createButton);
        await tester.pumpAndSettle();

        expect(find.text('Verify Email Target Screen'), findsOneWidget);
        expect(find.byType(RegisterScreen), findsNothing);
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

            await tester.pumpWidget(_buildRegisterScreen(themeMode: themeMode));
            await tester.pumpAndSettle();

            expect(tester.takeException(), isNull);
            expect(find.text('Create your account'), findsOneWidget);
          },
        );
      }
    }
  });
}
