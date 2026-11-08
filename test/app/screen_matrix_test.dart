import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:broke_travelers/app/app.dart';
import 'package:broke_travelers/app/routes/app_router.dart';
import 'package:broke_travelers/app/routes/route_names.dart';
import 'package:broke_travelers/core/providers/clock_provider.dart';
import 'package:broke_travelers/core/providers/theme_mode_provider.dart';
import 'package:broke_travelers/features/contributions/data/repositories/mock_contributions_repository.dart';
import 'package:broke_travelers/features/contributions/presentation/providers/contributions_providers.dart';
import 'package:broke_travelers/features/dashboard/data/repositories/mock_dashboard_repository.dart';
import 'package:broke_travelers/features/dashboard/presentation/providers/dashboard_providers.dart';
import 'package:broke_travelers/features/group/data/repositories/mock_groups_repository.dart';
import 'package:broke_travelers/features/group/presentation/providers/group_providers.dart';
import 'package:broke_travelers/features/members/data/repositories/mock_members_repository.dart';
import 'package:broke_travelers/features/members/presentation/providers/members_providers.dart';
import 'package:broke_travelers/features/notifications/data/repositories/mock_updates_repository.dart';
import 'package:broke_travelers/features/notifications/presentation/providers/updates_providers.dart';
import 'package:broke_travelers/features/profile/data/repositories/mock_profile_repository.dart';
import 'package:broke_travelers/features/profile/presentation/providers/profile_providers.dart';
import 'package:broke_travelers/features/transactions/data/repositories/mock_transactions_repository.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_state.dart';
import 'package:broke_travelers/features/transactions/presentation/providers/transactions_providers.dart';

import '../helpers/test_app.dart';

/// Notifier allowing deterministic theme mode injection in tests.
class _FixedThemeModeNotifier extends ThemeModeNotifier {
  final ThemeMode fixedMode;
  _FixedThemeModeNotifier(this.fixedMode);

  @override
  ThemeMode build() => fixedMode;
}

/// Builds the application with all mock repositories at zero latency,
/// a pinned clock (2026-11-06), fixed theme mode, and real router initialized
/// at [initialRoute].
Widget _buildTestApp({
  required String initialRoute,
  required ThemeMode themeMode,
  required AuthState authState,
}) {
  return ProviderScope(
    overrides: [
      ...testAuthOverrides(fixedState: authState),
      themeModeProvider.overrideWith(() => _FixedThemeModeNotifier(themeMode)),
      routerProvider.overrideWithValue(
        createRouter(initialLocation: initialRoute),
      ),
      clockProvider.overrideWithValue(() => DateTime(2026, 11, 6)),
      dashboardRepositoryProvider.overrideWithValue(
        MockDashboardRepository(latency: Duration.zero),
      ),
      contributionsRepositoryProvider.overrideWithValue(
        MockContributionsRepository(latency: Duration.zero),
      ),
      membersRepositoryProvider.overrideWithValue(
        MockMembersRepository(latency: Duration.zero),
      ),
      transactionsRepositoryProvider.overrideWithValue(
        MockTransactionsRepository(latency: Duration.zero),
      ),
      updatesRepositoryProvider.overrideWithValue(
        MockUpdatesRepository(latency: Duration.zero),
      ),
      profileRepositoryProvider.overrideWithValue(
        MockProfileRepository(latency: Duration.zero),
      ),
      groupsRepositoryProvider.overrideWithValue(
        MockGroupsRepository(latency: Duration.zero),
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

  // Table of 19 canonical screens to verify.
  final screens = [
    (
      name: 'Splash',
      route: RouteNames.splashPath,
      title: 'Broke Travelers',
      auth: const AuthState.initializing(),
    ),
    (
      name: 'Welcome',
      route: RouteNames.welcomePath,
      title: 'Broke Travelers',
      auth: const AuthState.unauthenticated(),
    ),
    (
      name: 'Login',
      route: RouteNames.loginPath,
      title: 'Welcome back',
      auth: const AuthState.unauthenticated(),
    ),
    (
      name: 'Register',
      route: RouteNames.registerPath,
      title: 'Create your account',
      auth: const AuthState.unauthenticated(),
    ),
    (
      name: 'Forgot password',
      route: RouteNames.forgotPasswordPath,
      title: 'Reset password',
      auth: const AuthState.unauthenticated(),
    ),
    (
      name: 'Group setup',
      route: RouteNames.groupSetupPath,
      title: 'Set up your group',
      auth: const AuthState.authenticated(kTestUserNoGroup),
    ),
    (
      name: 'Create group',
      route: RouteNames.createGroupPath,
      title: 'Create a group',
      auth: const AuthState.authenticated(kTestUserNoGroup),
    ),
    (
      name: 'Home',
      route: RouteNames.homePath,
      title: 'Himalayan Crew',
      auth: const AuthState.authenticated(kDefaultTestAuthUser),
    ),
    (
      name: 'Contributions',
      route: RouteNames.contributionsPath,
      title: 'Contributions',
      auth: const AuthState.authenticated(kDefaultTestAuthUser),
    ),
    (
      name: 'Contribution period (November)',
      route: RouteNames.contributionPeriodPath('2026-11'),
      title: 'November 2026',
      auth: const AuthState.authenticated(kDefaultTestAuthUser),
    ),
    (
      name: 'Members list',
      route: RouteNames.membersPath,
      title: 'Members',
      auth: const AuthState.authenticated(kDefaultTestAuthUser),
    ),
    (
      name: 'Member detail (Hari)',
      route: RouteNames.memberDetailPath('m4'),
      title: 'Hari',
      auth: const AuthState.authenticated(kDefaultTestAuthUser),
    ),
    (
      name: 'Member detail (owner viewing Sita)',
      route: RouteNames.memberDetailPath('m2'),
      title: 'Sita',
      auth: const AuthState.authenticated(kDefaultTestAuthUser),
    ),
    (
      name: 'Activity list',
      route: RouteNames.activityPath,
      title: 'Activity',
      auth: const AuthState.authenticated(kDefaultTestAuthUser),
    ),
    (
      name: 'Transaction detail (Hari pending)',
      route: RouteNames.activityDetailPath('e14'),
      title: 'Transaction',
      auth: const AuthState.authenticated(kDefaultTestAuthUser),
    ),
    (
      name: 'Updates',
      route: RouteNames.updatesPath,
      title: 'Updates',
      auth: const AuthState.authenticated(kDefaultTestAuthUser),
    ),
    (
      name: 'Profile',
      route: RouteNames.profilePath,
      title: 'Profile',
      auth: const AuthState.authenticated(kDefaultTestAuthUser),
    ),
    (
      name: 'Group details',
      route: RouteNames.groupDetailsPath,
      title: 'Group details',
      auth: const AuthState.authenticated(kDefaultTestAuthUser),
    ),
    (
      name: 'Group settings',
      route: RouteNames.groupSettingsPath,
      title: 'Group settings',
      auth: const AuthState.authenticated(kDefaultTestAuthUser),
    ),
  ];

  final themes = [
    (name: 'Light', mode: ThemeMode.light),
    (name: 'Dark', mode: ThemeMode.dark),
  ];

  final surfaces = [
    (name: '360x640', size: const Size(360, 640)),
    (name: '320x568', size: const Size(320, 568)),
  ];

  final textScales = [1.0, 2.0];

  // =========================================================================
  // C1: Screen Matrix Test
  // 19 screens x 2 themes x 2 surfaces x 2 text scales = 152 matrix cases
  // =========================================================================
  group('C1: Screen Matrix Layout & Overflow Safety', () {
    for (final screen in screens) {
      group(screen.name, () {
        for (final theme in themes) {
          for (final surface in surfaces) {
            for (final scale in textScales) {
              testWidgets('${theme.name} | ${surface.name} | scale $scale', (
                WidgetTester tester,
              ) async {
                tester.view.physicalSize =
                    surface.size * tester.view.devicePixelRatio;
                addTearDown(tester.view.resetPhysicalSize);

                tester.platformDispatcher.textScaleFactorTestValue = scale;
                addTearDown(
                  tester.platformDispatcher.clearTextScaleFactorTestValue,
                );

                await tester.pumpWidget(
                  _buildTestApp(
                    initialRoute: screen.route,
                    themeMode: theme.mode,
                    authState: screen.auth,
                  ),
                );
                if (screen.route == RouteNames.splashPath) {
                  await tester.pump();
                } else {
                  await tester.pumpAndSettle();
                }

                // 1. Assert no layout or rendering exceptions
                expect(tester.takeException(), isNull);

                // 2. Assert screen main title / AppBar text is present
                expect(
                  find.text(screen.title),
                  findsWidgets,
                  reason:
                      '${screen.name} title "${screen.title}" should be present',
                );
              });
            }
          }
        }
      });
    }
  });

  // =========================================================================
  // C2: Accessibility Guidelines Matrix
  // 19 screens x 2 themes at 360x640, text scale 1.0 = 38 guideline evaluations
  // =========================================================================
  group('C2: Accessibility Guidelines', () {
    for (final screen in screens) {
      for (final theme in themes) {
        testWidgets(
          '${screen.name} - ${theme.name} passes Flutter accessibility guidelines',
          (WidgetTester tester) async {
            tester.view.physicalSize = const Size(360, 640);
            tester.view.devicePixelRatio = 1.0;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);

            final handle = tester.ensureSemantics();

            await tester.pumpWidget(
              _buildTestApp(
                initialRoute: screen.route,
                themeMode: theme.mode,
                authState: screen.auth,
              ),
            );
            if (screen.route == RouteNames.splashPath) {
              await tester.pump();
            } else {
              await tester.pumpAndSettle();
            }

            // Run Flutter built-in accessibility guidelines
            await expectLater(
              tester,
              meetsGuideline(androidTapTargetGuideline),
            );
            await expectLater(
              tester,
              meetsGuideline(labeledTapTargetGuideline),
            );
            await expectLater(tester, meetsGuideline(textContrastGuideline));

            handle.dispose();
          },
        );
      }
    }
  });
}
