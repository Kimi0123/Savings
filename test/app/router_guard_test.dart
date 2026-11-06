import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:broke_travelers/app/app.dart';
import 'package:broke_travelers/app/routes/app_router.dart';
import 'package:broke_travelers/core/mock/mock_auth_data.dart';
import 'package:broke_travelers/features/authentication/data/repositories/mock_auth_repository.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_state.dart';
import 'package:broke_travelers/features/authentication/presentation/providers/auth_providers.dart';
import 'package:broke_travelers/features/authentication/presentation/screens/forgot_password_screen.dart';
import 'package:broke_travelers/features/authentication/presentation/screens/group_setup_screen.dart';
import 'package:broke_travelers/features/authentication/presentation/screens/login_screen.dart';
import 'package:broke_travelers/features/authentication/presentation/screens/register_screen.dart';
import 'package:broke_travelers/features/authentication/presentation/screens/welcome_screen.dart';
import 'package:broke_travelers/features/dashboard/data/repositories/mock_dashboard_repository.dart';
import 'package:broke_travelers/features/dashboard/presentation/providers/dashboard_providers.dart';
import 'package:broke_travelers/features/members/data/repositories/mock_members_repository.dart';
import 'package:broke_travelers/features/members/presentation/providers/members_providers.dart';
import 'package:broke_travelers/features/notifications/data/repositories/mock_updates_repository.dart';
import 'package:broke_travelers/features/notifications/presentation/providers/updates_providers.dart';
import 'package:broke_travelers/features/profile/data/repositories/mock_profile_repository.dart';
import 'package:broke_travelers/features/profile/presentation/providers/profile_providers.dart';
import 'package:broke_travelers/features/transactions/data/repositories/mock_transactions_repository.dart';
import 'package:broke_travelers/features/transactions/presentation/providers/transactions_providers.dart';
import '../helpers/test_app.dart';

Widget _buildGuardApp({
  MockAuthRepository? authRepo,
  AuthState? fixedState,
  String? initialLocation,
}) {
  return ProviderScope(
    overrides: [
      if (fixedState != null)
        ...testAuthOverrides(fixedState: fixedState)
      else
        authRepositoryProvider.overrideWithValue(
          authRepo ?? MockAuthRepository(latency: Duration.zero),
        ),
      if (initialLocation != null)
        routerProvider.overrideWith((ref) {
          return createRouter(initialLocation: initialLocation, ref: ref);
        }),
      dashboardRepositoryProvider.overrideWithValue(
        const MockDashboardRepository(latency: Duration.zero),
      ),
      membersRepositoryProvider.overrideWithValue(
        const MockMembersRepository(latency: Duration.zero),
      ),
      transactionsRepositoryProvider.overrideWithValue(
        const MockTransactionsRepository(latency: Duration.zero),
      ),
      updatesRepositoryProvider.overrideWithValue(
        const MockUpdatesRepository(latency: Duration.zero),
      ),
      profileRepositoryProvider.overrideWithValue(
        const MockProfileRepository(latency: Duration.zero),
      ),
    ],
    child: const BrokeTravelersApp(),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('RouterGuard', () {
    testWidgets('unauthenticated start shows Welcome screen', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_buildGuardApp());
      await tester.pumpAndSettle();

      expect(find.byType(WelcomeScreen), findsOneWidget);
      expect(find.text('Create account'), findsOneWidget);
      expect(find.text('Sign in'), findsOneWidget);
    });

    testWidgets(
      'Welcome "Sign in" opens Login and system back returns to Welcome',
      (WidgetTester tester) async {
        await tester.pumpWidget(_buildGuardApp());
        await tester.pumpAndSettle();

        expect(find.byType(WelcomeScreen), findsOneWidget);

        // Tap Sign in
        final signInBtn = find.widgetWithText(OutlinedButton, 'Sign in');
        await tester.ensureVisible(signInBtn);
        await tester.tap(signInBtn);
        await tester.pumpAndSettle();

        // On Login screen
        expect(find.text('Sign in'), findsWidgets);
        expect(find.byType(WelcomeScreen), findsNothing);

        // Trigger system back pop
        final handled = await tester.binding.handlePopRoute();
        expect(handled, isTrue);
        await tester.pumpAndSettle();

        // Returned to Welcome screen
        expect(find.byType(WelcomeScreen), findsOneWidget);
      },
    );

    testWidgets('authenticated demo user shows Home and the five tabs', (
      WidgetTester tester,
    ) async {
      final repo = MockAuthRepository(
        latency: Duration.zero,
        restoredUser: kDefaultTestAuthUser,
      );

      await tester.pumpWidget(_buildGuardApp(authRepo: repo));
      await tester.pumpAndSettle();

      expect(find.text('Himalayan Crew'), findsOneWidget);
      expect(find.text('Home'), findsWidgets);
      expect(find.text('Members'), findsOneWidget);
      expect(find.text('Activity'), findsOneWidget);
      expect(find.text('Updates'), findsOneWidget);
      expect(find.text('Profile'), findsOneWidget);
    });

    testWidgets(
      'deep link to "/members/m1" while unauthenticated lands on Welcome',
      (WidgetTester tester) async {
        await tester.pumpWidget(_buildGuardApp(initialLocation: '/members/m1'));
        await tester.pumpAndSettle();

        expect(find.byType(WelcomeScreen), findsOneWidget);
        expect(find.text('Himalayan Crew'), findsNothing);
      },
    );

    testWidgets(
      'authenticated new user without group lands on group setup screen',
      (WidgetTester tester) async {
        final repo = MockAuthRepository(
          latency: Duration.zero,
          restoredUser: kTestUserNoGroup,
        );

        await tester.pumpWidget(_buildGuardApp(authRepo: repo));
        await tester.pumpAndSettle();

        expect(find.byType(GroupSetupScreen), findsOneWidget);
        expect(find.text('You are not in a group yet'), findsOneWidget);
      },
    );

    testWidgets(
      'sign-out from Profile returns to Welcome and signing in again shows Home on Home tab',
      (WidgetTester tester) async {
        final repo = MockAuthRepository(
          latency: Duration.zero,
          restoredUser: kDefaultTestAuthUser,
        );

        await tester.pumpWidget(_buildGuardApp(authRepo: repo));
        await tester.pumpAndSettle();

        // 1. Switch to Profile tab
        Finder navDestination(String label) => find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(label),
        );
        await tester.tap(navDestination('Profile'));
        await tester.pumpAndSettle();
        final navBar = tester.widget<NavigationBar>(find.byType(NavigationBar));
        expect(navBar.selectedIndex, 4);

        // 2. Tap Sign out button in Profile
        final signOutBtn = find.widgetWithText(FilledButton, 'Sign out');
        await tester.scrollUntilVisible(
          signOutBtn,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(signOutBtn);
        await tester.pumpAndSettle();

        // 3. Confirm in AlertDialog
        expect(find.text('Sign out of Broke Travelers?'), findsOneWidget);
        await tester.tap(find.widgetWithText(FilledButton, 'Sign out').last);
        await tester.pumpAndSettle();

        // 4. Verify redirected to Welcome
        expect(find.byType(WelcomeScreen), findsOneWidget);

        // 5. Sign in again programmatically via container
        final BuildContext context = tester.element(find.byType(WelcomeScreen));
        final container = ProviderScope.containerOf(context);
        await container
            .read(authControllerProvider.notifier)
            .signIn(
              email: MockAuthData.demoUserEmail,
              password: MockAuthData.demoUserPassword,
            );
        await tester.pumpAndSettle();

        // 6. Lands on Home on the Home tab
        expect(find.text('Himalayan Crew'), findsOneWidget);
        final homeNavBar = tester.widget<NavigationBar>(
          find.byType(NavigationBar),
        );
        expect(homeNavBar.selectedIndex, 0);
      },
    );

    testWidgets('unauthenticated deep link to /login resolves directly', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _buildGuardApp(
          fixedState: const AuthState.unauthenticated(),
          initialLocation: '/login',
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(LoginScreen), findsOneWidget);
    });

    testWidgets('unauthenticated deep link to /register resolves directly', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _buildGuardApp(
          fixedState: const AuthState.unauthenticated(),
          initialLocation: '/register',
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(RegisterScreen), findsOneWidget);
    });

    testWidgets(
      'unauthenticated deep link to /forgot-password resolves directly',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          _buildGuardApp(
            fixedState: const AuthState.unauthenticated(),
            initialLocation: '/forgot-password',
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(ForgotPasswordScreen), findsOneWidget);
      },
    );

    for (final route in ['/login', '/register', '/forgot-password']) {
      testWidgets('authenticated deep link to $route redirects to /home', (
        WidgetTester tester,
      ) async {
        final repo = MockAuthRepository(
          latency: Duration.zero,
          restoredUser: kDefaultTestAuthUser,
        );
        await tester.pumpWidget(
          _buildGuardApp(authRepo: repo, initialLocation: route),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('Himalayan Crew'),
          findsOneWidget,
          reason: 'Authenticated user at $route should be redirected to /home',
        );
      });
    }
  });
}
