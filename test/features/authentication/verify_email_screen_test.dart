// ignore_for_file: avoid_implementing_value_types
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:broke_travelers/app/theme/app_theme.dart';
import 'package:broke_travelers/features/authentication/data/auth_gateway.dart';
import 'package:broke_travelers/features/authentication/domain/auth_exception.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_user.dart';
import 'package:broke_travelers/features/authentication/domain/repositories/auth_repository.dart';
import 'package:broke_travelers/features/authentication/presentation/providers/auth_providers.dart';
import 'package:broke_travelers/features/authentication/presentation/screens/verify_email_screen.dart';

class _StubGateway implements AuthGateway {
  final GatewayIdentity? identity;
  _StubGateway({this.identity});

  @override
  Future<GatewayIdentity?> currentIdentity() async => identity;

  @override
  Future<String?> currentIdToken({bool forceRefresh = false}) async => null;

  @override
  Future<void> sendEmailVerification() async {}

  @override
  Future<bool> reloadAndRefreshVerification() async => false;

  @override
  Future<void> signInWithEmail({
    required String email,
    required String password,
  }) async {}

  @override
  Future<void> registerWithEmail({
    required String name,
    required String email,
    required String password,
  }) async {}

  @override
  Future<void> sendPasswordReset({required String email}) async {}

  @override
  Future<void> signInWithGoogle() async {}

  @override
  Future<void> signOut() async {}
}

class _StubAuthRepository implements AuthRepository {
  final Future<AuthUser> Function()? onCompleteEmailVerification;
  final Future<void> Function()? onResendVerificationEmail;
  final Future<void> Function()? onSignOut;

  _StubAuthRepository({
    this.onCompleteEmailVerification,
    this.onResendVerificationEmail,
    this.onSignOut,
  });

  @override
  Future<AuthUser?> restoreSession() async => null;

  @override
  Future<AuthUser> refreshCurrentUser() => throw UnimplementedError();

  @override
  Future<AuthUser> signIn({required String email, required String password}) =>
      throw UnimplementedError();

  @override
  Future<AuthUser> register({
    required String name,
    required String email,
    required String password,
  }) async => throw UnimplementedError();

  @override
  Future<void> sendPasswordReset({required String email}) async {}

  @override
  Future<void> resendVerificationEmail() async {
    if (onResendVerificationEmail != null) {
      await onResendVerificationEmail!();
    }
  }

  @override
  Future<AuthUser> completeEmailVerification() async {
    if (onCompleteEmailVerification != null) {
      return onCompleteEmailVerification!();
    }
    return const AuthUser(
      id: 'u-1',
      name: 'Test User',
      email: 'test@example.com',
      groupId: null,
    );
  }

  @override
  Future<AuthUser> signInWithGoogle() => throw UnimplementedError();

  @override
  Future<void> signOut() async {
    if (onSignOut != null) await onSignOut!();
  }
}

const _testGatewayIdentity = GatewayIdentity(
  uid: 'uid-test',
  email: 'user@example.com',
  displayName: 'Test User',
  emailVerified: false,
);

Widget _buildVerifyEmailScreen({
  _StubGateway? gateway,
  _StubAuthRepository? authRepository,
  ThemeMode themeMode = ThemeMode.light,
}) {
  final router = GoRouter(
    initialLocation: '/verify-email',
    routes: [
      GoRoute(
        path: '/verify-email',
        builder: (context, state) => const VerifyEmailScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => const Scaffold(body: Text('Login Screen')),
      ),
    ],
  );
  return ProviderScope(
    overrides: [
      authGatewayProvider.overrideWithValue(
        gateway ?? _StubGateway(identity: _testGatewayIdentity),
      ),
      authRepositoryProvider.overrideWithValue(
        authRepository ?? _StubAuthRepository(),
      ),
    ],
    child: MaterialApp.router(
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      routerConfig: router,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('VerifyEmailScreen', () {
    testWidgets('renders all expected UI elements', (tester) async {
      await tester.pumpWidget(_buildVerifyEmailScreen());
      await tester.pumpAndSettle();

      expect(find.text('Verify email'), findsOneWidget);
      expect(find.text('Verify your email'), findsOneWidget);
      expect(find.text("I've verified my email"), findsOneWidget);
      expect(find.text('Resend email'), findsOneWidget);
      expect(find.text('Use a different account'), findsOneWidget);
    });

    testWidgets('shows user email in body text after identity check', (
      tester,
    ) async {
      await tester.pumpWidget(_buildVerifyEmailScreen());
      await tester.pumpAndSettle();

      expect(find.textContaining('user@example.com'), findsOneWidget);
    });

    testWidgets('still-unverified shows error message', (tester) async {
      final repo = _StubAuthRepository(
        onCompleteEmailVerification: () async =>
            throw const AuthException(AuthErrorCode.emailNotVerified),
      );
      await tester.pumpWidget(_buildVerifyEmailScreen(authRepository: repo));
      await tester.pumpAndSettle();

      await tester.tap(find.text("I've verified my email"));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Please verify your email address before joining or creating a group.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('resend error shows tooManyRequests message', (tester) async {
      final repo = _StubAuthRepository(
        onResendVerificationEmail: () async =>
            throw const AuthException(AuthErrorCode.tooManyRequests),
      );
      await tester.pumpWidget(_buildVerifyEmailScreen(authRepository: repo));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Resend email'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Too many attempts. Please wait a few minutes and try again.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('resend starts cooldown and disables button', (tester) async {
      await tester.pumpWidget(_buildVerifyEmailScreen());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Resend email'));
      await tester.pump(); // start the async op
      await tester.pumpAndSettle();

      // After successful resend, cooldown starts
      expect(find.textContaining('Resend email in'), findsOneWidget);
      // Button should be disabled (null onPressed)
      final button = tester.widget<OutlinedButton>(
        find.ancestor(
          of: find.textContaining('Resend email in'),
          matching: find.byType(OutlinedButton),
        ),
      );
      expect(button.onPressed, isNull);
    });

    testWidgets('renders without overflow at 320x568 text scale 2.0 light', (
      tester,
    ) async {
      tester.view.physicalSize =
          const Size(320, 568) * tester.view.devicePixelRatio;
      addTearDown(tester.view.resetPhysicalSize);
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await tester.pumpWidget(_buildVerifyEmailScreen());
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Verify email'), findsOneWidget);
    });

    testWidgets('renders without overflow at 320x568 text scale 2.0 dark', (
      tester,
    ) async {
      tester.view.physicalSize =
          const Size(320, 568) * tester.view.devicePixelRatio;
      addTearDown(tester.view.resetPhysicalSize);
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await tester.pumpWidget(
        _buildVerifyEmailScreen(themeMode: ThemeMode.dark),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Verify email'), findsOneWidget);
    });

    testWidgets('sign out calls auth repo signOut and navigates to login', (
      tester,
    ) async {
      var signOutCalled = false;
      final repo = _StubAuthRepository(
        onSignOut: () async {
          signOutCalled = true;
        },
      );
      await tester.pumpWidget(_buildVerifyEmailScreen(authRepository: repo));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Use a different account'));
      await tester.pumpAndSettle();

      expect(signOutCalled, isTrue);
      expect(find.text('Login Screen'), findsOneWidget);
    });

    testWidgets('redirects to login if currentIdentity is null', (
      tester,
    ) async {
      await tester.pumpWidget(
        _buildVerifyEmailScreen(gateway: _StubGateway(identity: null)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Login Screen'), findsOneWidget);
    });
  });
}
