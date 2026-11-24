import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:broke_travelers/app/app.dart';
import 'package:broke_travelers/app/routes/app_router.dart';
import 'package:broke_travelers/app/routes/route_names.dart';
import 'package:broke_travelers/core/mock/mock_group_store.dart';
import 'package:broke_travelers/core/mock/mock_ledger_data.dart';
import 'package:broke_travelers/core/providers/mock_group_store_provider.dart';
import 'package:broke_travelers/core/providers/clock_provider.dart';
import 'package:broke_travelers/core/providers/theme_mode_provider.dart';
import 'package:broke_travelers/features/authentication/data/auth_gateway.dart';
import 'package:broke_travelers/features/authentication/data/repositories/mock_auth_repository.dart';
import 'package:broke_travelers/features/authentication/presentation/providers/auth_providers.dart';
import 'package:broke_travelers/features/contributions/data/repositories/mock_contributions_repository.dart';
import 'package:broke_travelers/features/contributions/presentation/providers/contributions_providers.dart';
import 'package:broke_travelers/features/dashboard/data/repositories/mock_dashboard_repository.dart';
import 'package:broke_travelers/features/dashboard/presentation/providers/dashboard_providers.dart';
import 'package:broke_travelers/features/group/data/repositories/mock_groups_repository.dart';
import 'package:broke_travelers/features/group/data/repositories/mock_invitations_repository.dart';
import 'package:broke_travelers/features/group/presentation/providers/group_providers.dart';
import 'package:broke_travelers/features/members/data/repositories/mock_members_repository.dart';
import 'package:broke_travelers/features/members/presentation/providers/members_providers.dart';
import 'package:broke_travelers/features/notifications/data/repositories/mock_updates_repository.dart';
import 'package:broke_travelers/features/notifications/presentation/providers/updates_providers.dart';
import 'package:broke_travelers/features/payments/data/repositories/mock_payments_repository.dart';
import 'package:broke_travelers/features/payments/presentation/providers/payments_providers.dart';
import 'package:broke_travelers/features/profile/data/repositories/mock_profile_repository.dart';
import 'package:broke_travelers/features/profile/presentation/providers/profile_providers.dart';
import 'package:broke_travelers/features/reports/data/repositories/mock_reconciliation_repository.dart';
import 'package:broke_travelers/features/reports/data/repositories/mock_reports_repository.dart';
import 'package:broke_travelers/features/reports/presentation/providers/reports_providers.dart';
import 'package:broke_travelers/features/transactions/data/repositories/mock_transactions_repository.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_state.dart';
import 'package:broke_travelers/features/approvals/data/repositories/mock_approvals_repository.dart';
import 'package:broke_travelers/features/approvals/domain/entities/approval_request.dart';
import 'package:broke_travelers/features/approvals/presentation/providers/approvals_providers.dart';
import 'package:broke_travelers/features/transactions/presentation/providers/transactions_providers.dart';
import 'package:broke_travelers/shared/enums/activity_kind.dart';
import 'package:broke_travelers/shared/enums/payment_method.dart';
import 'package:broke_travelers/shared/enums/payment_status.dart';
import 'package:broke_travelers/shared/models/money.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_user.dart';

import '../helpers/test_app.dart';

class _MatrixAuthGateway implements AuthGateway {
  const _MatrixAuthGateway();

  @override
  Future<GatewayIdentity?> currentIdentity() async => const GatewayIdentity(
    uid: 'matrix-user',
    email: 'matrix@example.com',
    displayName: 'Matrix User',
    emailVerified: false,
  );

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
  MockGroupStore? store,
}) {
  final resolvedStore = store ?? MockGroupStore();
  final user = switch (authState) {
    Authenticated(:final user) => user,
    _ => null,
  };
  return ProviderScope(
    overrides: [
      ...testAuthOverrides(fixedState: authState),
      authGatewayProvider.overrideWithValue(const _MatrixAuthGateway()),
      mockGroupStoreProvider.overrideWithValue(resolvedStore),
      themeModeProvider.overrideWith(() => _FixedThemeModeNotifier(themeMode)),
      routerProvider.overrideWithValue(
        createRouter(initialLocation: initialRoute),
      ),
      clockProvider.overrideWithValue(() => DateTime(2026, 11, 6)),
      approvalsRepositoryProvider.overrideWithValue(
        MockApprovalsRepository(
          latency: Duration.zero,
          store: resolvedStore,
          groups: resolvedStore.groups,
          currentUser: () => user,
          now: () => DateTime(2026, 11, 6),
        ),
      ),
      dashboardRepositoryProvider.overrideWithValue(
        MockDashboardRepository(
          latency: Duration.zero,
          groups: resolvedStore.groups,
          currentUserId: () => user?.id,
        ),
      ),
      contributionsRepositoryProvider.overrideWithValue(
        MockContributionsRepository(
          latency: Duration.zero,
          groups: resolvedStore.groups,
          currentUserId: () => user?.id,
        ),
      ),
      membersRepositoryProvider.overrideWithValue(
        MockMembersRepository(latency: Duration.zero),
      ),
      transactionsRepositoryProvider.overrideWithValue(
        MockTransactionsRepository(
          latency: Duration.zero,
          store: resolvedStore,
          groups: resolvedStore.groups,
          currentUser: () => user,
          now: () => DateTime(2026, 11, 6),
        ),
      ),
      updatesRepositoryProvider.overrideWithValue(
        MockUpdatesRepository(
          latency: Duration.zero,
          store: resolvedStore,
          currentUser: () => user,
          now: () => DateTime(2026, 11, 6),
        ),
      ),
      profileRepositoryProvider.overrideWithValue(
        MockProfileRepository(
          latency: Duration.zero,
          groups: resolvedStore.groups,
          currentUserId: () => user?.id,
        ),
      ),
      groupsRepositoryProvider.overrideWithValue(
        MockGroupsRepository(
          latency: Duration.zero,
          store: resolvedStore,
          groups: resolvedStore.groups,
          currentUser: () => user,
        ),
      ),
      paymentsRepositoryProvider.overrideWithValue(
        MockPaymentsRepository(
          latency: Duration.zero,
          store: resolvedStore,
          currentUser: () => user,
        ),
      ),
      reportsRepositoryProvider.overrideWithValue(
        MockReportsRepository(
          latency: Duration.zero,
          store: resolvedStore,
          groups: resolvedStore.groups,
          currentUser: () => user,
          now: () => DateTime(2026, 11, 6),
        ),
      ),
      reconciliationRepositoryProvider.overrideWithValue(
        MockReconciliationRepository(
          latency: Duration.zero,
          store: resolvedStore,
          currentUser: () => user,
          now: () => DateTime(2026, 11, 6),
        ),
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

  Future<({MockGroupStore store, AuthState authState})>
  joinedMemberFixture() async {
    final store = MockGroupStore();
    final authRepository = MockAuthRepository(
      latency: Duration.zero,
      store: store,
    );
    final user = await authRepository.register(
      name: 'Member B',
      email: 'member-b@example.com',
      password: 'ValidPassword1',
    );
    await MockInvitationsRepository(
      store: store,
      currentUser: () => user,
      now: () => DateTime(2026, 11, 6),
      latency: Duration.zero,
    ).acceptInvitation(code: 'HIMA2345');
    final joinedUser = user.copyWith(groupId: 'g1');
    await authRepository.signOut();
    return (store: store, authState: AuthState.authenticated(joinedUser));
  }

  ({MockGroupStore store, AuthState authState}) verifyPaymentsFixture() {
    final store = MockGroupStore();
    store.groups['g1']!.entries.addAll([
      MockLedgerEntry(
        id: 'matrix-pending-sita',
        kind: ActivityKind.contribution,
        title: "Sita's contribution",
        occurredAt: DateTime(2026, 11, 7),
        magnitudePaisa: 70000,
        status: PaymentStatus.pendingVerification,
        memberId: 'm2',
        paymentMethod: PaymentMethod.khalti,
        periodMonth: DateTime(2026, 11, 1),
      ),
      MockLedgerEntry(
        id: 'matrix-pending-ram',
        kind: ActivityKind.contribution,
        title: "Ram's contribution",
        occurredAt: DateTime(2026, 11, 8),
        magnitudePaisa: 70000,
        status: PaymentStatus.pendingVerification,
        memberId: 'm3',
        paymentMethod: PaymentMethod.esewa,
        periodMonth: DateTime(2026, 11, 1),
      ),
    ]);
    return (
      store: store,
      authState: const AuthState.authenticated(kDefaultTestAuthUser),
    );
  }

  ({MockGroupStore store, AuthState authState}) transactionDetailFixture() {
    final store = MockGroupStore();
    store.groups['g1']!.entries.add(
      MockLedgerEntry(
        id: 'matrix-recorded-expense',
        kind: ActivityKind.expense,
        title: 'Recorded expense',
        occurredAt: DateTime(2026, 11, 5),
        magnitudePaisa: 120000,
        status: PaymentStatus.verified,
        paymentMethod: PaymentMethod.cash,
      ),
    );
    return (
      store: store,
      authState: const AuthState.authenticated(kDefaultTestAuthUser),
    );
  }

  Future<({MockGroupStore store, AuthState authState})>
  approvalDetailFixture() async {
    final store = MockGroupStore();
    const requester = AuthUser(
      id: 'matrix-requester',
      name: 'Sita',
      email: 'sita@example.com',
      groupId: 'g1',
    );
    final roster = store.groups['g1']!.roster;
    final requesterIndex = roster.indexWhere((member) => member.id == 'm2');
    final requesterMember = roster[requesterIndex];
    roster[requesterIndex] = MockRosterMember(
      id: requesterMember.id,
      name: requesterMember.name,
      roles: requesterMember.roles,
      joinedAt: requesterMember.joinedAt,
      expectedPaisa: requesterMember.expectedPaisa,
      userId: requester.id,
    );
    const owner = kDefaultTestAuthUser;
    final request =
        await MockApprovalsRepository(
          latency: Duration.zero,
          store: store,
          groups: store.groups,
          currentUser: () => requester,
          now: () => DateTime(2026, 11, 6),
        ).createApproval(
          groupId: 'g1',
          kind: ActivityKind.withdrawal,
          amount: Money.rupees(2000),
          title: 'Trek permits',
          payee: 'Everest Trek Co',
        );
    const ram = AuthUser(
      id: 'matrix-voter',
      name: 'Ram',
      email: 'ram@example.com',
      groupId: 'g1',
    );
    final ramIndex = roster.indexWhere((member) => member.id == 'm3');
    final ramMember = roster[ramIndex];
    roster[ramIndex] = MockRosterMember(
      id: ramMember.id,
      name: ramMember.name,
      roles: ramMember.roles,
      joinedAt: ramMember.joinedAt,
      expectedPaisa: ramMember.expectedPaisa,
      userId: ram.id,
    );
    for (final voter in [owner, ram]) {
      await MockApprovalsRepository(
        latency: Duration.zero,
        store: store,
        groups: store.groups,
        currentUser: () => voter,
        now: () => DateTime(2026, 11, 6),
      ).vote(
        groupId: 'g1',
        requestId: request.id,
        choice: ApprovalVoteChoice.approve,
      );
    }
    return (
      store: store,
      authState: const AuthState.authenticated(kDefaultTestAuthUser),
    );
  }

  // Table of 22 canonical screens to verify.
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
      name: 'Submit payment (user B, November)',
      route: RouteNames.submitPaymentPath('2026-11'),
      title: 'Submit payment',
      auth: const AuthState.authenticated(kTestUserNoGroup),
    ),
    (
      name: 'My payments',
      route: RouteNames.myPaymentsPath,
      title: 'My payments',
      auth: const AuthState.authenticated(kDefaultTestAuthUser),
    ),
    (
      name: 'Verify payments (treasurer)',
      route: RouteNames.verifyPaymentsPath,
      title: 'Verify payments',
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
      name: 'Record transaction (treasurer)',
      route: RouteNames.recordTransactionPath,
      title: 'Record transaction',
      auth: const AuthState.authenticated(kDefaultTestAuthUser),
    ),
    (
      name: 'Transaction detail with reversal (treasurer)',
      route: RouteNames.activityDetailPath('matrix-recorded-expense'),
      title: 'Transaction',
      auth: const AuthState.authenticated(kDefaultTestAuthUser),
    ),
    (
      name: 'Transaction detail (Hari pending)',
      route: RouteNames.activityDetailPath('e14'),
      title: 'Transaction',
      auth: const AuthState.authenticated(kDefaultTestAuthUser),
    ),
    (
      name: 'Approvals list',
      route: RouteNames.approvalsPath,
      title: 'Approvals',
      auth: const AuthState.authenticated(kDefaultTestAuthUser),
    ),
    (
      name: 'New request',
      route: RouteNames.newApprovalPath,
      title: 'New request',
      auth: const AuthState.authenticated(kDefaultTestAuthUser),
    ),
    (
      name: 'Request detail (treasurer, approved)',
      route: RouteNames.approvalDetailPath('matrix-approved-request'),
      title: 'Request',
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
    (
      name: 'Reports hub',
      route: RouteNames.reportsPath,
      title: 'Reports',
      auth: const AuthState.authenticated(kDefaultTestAuthUser),
    ),
    (
      name: 'Monthly report',
      route: RouteNames.reportMonthlyPath,
      title: 'Monthly report',
      auth: const AuthState.authenticated(kDefaultTestAuthUser),
    ),
    (
      name: 'Member-wise report',
      route: RouteNames.reportMembersPath,
      title: 'Member-wise report',
      auth: const AuthState.authenticated(kDefaultTestAuthUser),
    ),
    (
      name: 'Annual savings report',
      route: RouteNames.reportAnnualPath,
      title: 'Annual savings',
      auth: const AuthState.authenticated(kDefaultTestAuthUser),
    ),
    (
      name: 'Expense report',
      route: RouteNames.reportExpensesPath,
      title: 'Expense report',
      auth: const AuthState.authenticated(kDefaultTestAuthUser),
    ),
    (
      name: 'Withdrawal report',
      route: RouteNames.reportWithdrawalsPath,
      title: 'Withdrawal report',
      auth: const AuthState.authenticated(kDefaultTestAuthUser),
    ),
    (
      name: 'Bank reconciliation',
      route: RouteNames.reconciliationPath,
      title: 'Bank reconciliation',
      auth: const AuthState.authenticated(kDefaultTestAuthUser),
    ),
    (
      name: 'Verify email',
      route: RouteNames.verifyEmailPath,
      title: 'Verify email',
      auth: const AuthState.unauthenticated(),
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
  // 22 screens x 2 themes x 2 surfaces x 2 text scales = 176 matrix cases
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
                final memberFixture =
                    screen.name == 'Submit payment (user B, November)'
                    ? await joinedMemberFixture()
                    : null;
                final verifyFixture =
                    screen.name == 'Verify payments (treasurer)'
                    ? verifyPaymentsFixture()
                    : null;
                final transactionFixture =
                    screen.name ==
                        'Transaction detail with reversal (treasurer)'
                    ? transactionDetailFixture()
                    : null;
                final approvalFixture =
                    screen.name == 'Request detail (treasurer, approved)'
                    ? await approvalDetailFixture()
                    : null;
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
                    authState:
                        memberFixture?.authState ??
                        verifyFixture?.authState ??
                        transactionFixture?.authState ??
                        approvalFixture?.authState ??
                        screen.auth,
                    store:
                        memberFixture?.store ??
                        verifyFixture?.store ??
                        transactionFixture?.store ??
                        approvalFixture?.store,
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
                if (screen.name == 'Verify payments (treasurer)') {
                  expect(find.text('Hari'), findsOneWidget);
                  expect(find.text('Sita'), findsOneWidget);
                  expect(find.text('Ram'), findsOneWidget);
                }
              });
            }
          }
        }
      });
    }
  });

  // =========================================================================
  // C2: Accessibility Guidelines Matrix
  // 22 screens x 2 themes at 360x640, text scale 1.0 = 44 guideline evaluations
  // =========================================================================
  group('C2: Accessibility Guidelines', () {
    for (final screen in screens) {
      for (final theme in themes) {
        testWidgets(
          '${screen.name} - ${theme.name} passes Flutter accessibility guidelines',
          (WidgetTester tester) async {
            final memberFixture =
                screen.name == 'Submit payment (user B, November)'
                ? await joinedMemberFixture()
                : null;
            final verifyFixture = screen.name == 'Verify payments (treasurer)'
                ? verifyPaymentsFixture()
                : null;
            final transactionFixture =
                screen.name == 'Transaction detail with reversal (treasurer)'
                ? transactionDetailFixture()
                : null;
            final approvalFixture =
                screen.name == 'Request detail (treasurer, approved)'
                ? await approvalDetailFixture()
                : null;
            tester.view.physicalSize = const Size(360, 640);
            tester.view.devicePixelRatio = 1.0;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);

            final handle = tester.ensureSemantics();

            await tester.pumpWidget(
              _buildTestApp(
                initialRoute: screen.route,
                themeMode: theme.mode,
                authState:
                    memberFixture?.authState ??
                    verifyFixture?.authState ??
                    transactionFixture?.authState ??
                    approvalFixture?.authState ??
                    screen.auth,
                store:
                    memberFixture?.store ??
                    verifyFixture?.store ??
                    transactionFixture?.store ??
                    approvalFixture?.store,
              ),
            );
            if (screen.route == RouteNames.splashPath) {
              await tester.pump();
            } else {
              await tester.pumpAndSettle();
            }

            if (screen.name == 'Verify payments (treasurer)') {
              expect(find.text('Hari'), findsOneWidget);
              expect(find.text('Sita'), findsOneWidget);
              expect(find.text('Ram'), findsOneWidget);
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
