import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:broke_travelers/app/app.dart';
import 'package:broke_travelers/app/routes/app_router.dart';
import 'package:broke_travelers/app/routes/route_names.dart';
import 'package:broke_travelers/core/mock/mock_auth_data.dart';
import 'package:broke_travelers/core/mock/mock_group_store.dart';
import 'package:broke_travelers/core/mock/mock_ledger_data.dart';
import 'package:broke_travelers/core/providers/clock_provider.dart';
import 'package:broke_travelers/core/providers/mock_group_store_provider.dart';
import 'package:broke_travelers/features/approvals/data/repositories/mock_approvals_repository.dart';
import 'package:broke_travelers/features/approvals/presentation/providers/approvals_providers.dart';
import 'package:broke_travelers/features/authentication/data/repositories/mock_auth_repository.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_state.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_user.dart';
import 'package:broke_travelers/features/authentication/presentation/providers/auth_providers.dart';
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
import 'package:broke_travelers/features/payments/data/repositories/mock_payments_repository.dart';
import 'package:broke_travelers/features/payments/presentation/providers/payments_providers.dart';
import 'package:broke_travelers/features/profile/data/repositories/mock_profile_repository.dart';
import 'package:broke_travelers/features/profile/presentation/providers/profile_providers.dart';
import 'package:broke_travelers/features/reports/data/repositories/mock_reconciliation_repository.dart';
import 'package:broke_travelers/features/reports/presentation/providers/reports_providers.dart';
import 'package:broke_travelers/features/transactions/data/repositories/mock_transactions_repository.dart';
import 'package:broke_travelers/features/transactions/presentation/providers/transactions_providers.dart';
import 'package:broke_travelers/shared/enums/activity_kind.dart';
import 'package:broke_travelers/shared/enums/payment_status.dart';

class _TestAuthController extends AuthController {
  AuthState _current;
  _TestAuthController(this._current);

  @override
  AuthState build() => _current;

  void switchUser(AuthUser user) {
    _current = AuthState.authenticated(user);
    state = _current;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('updates e2e: payment verification, approval vote, reconciliation', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final store = MockGroupStore();
    final now = DateTime(2026, 11, 6);

    const hariUser = AuthUser(
      id: 'u-hari',
      name: 'Hari',
      email: 'hari@example.com',
      groupId: 'g1',
    );

    const sitaUser = AuthUser(
      id: 'u-sita',
      name: 'Sita',
      email: 'sita@example.com',
      groupId: 'g1',
    );

    const treasurerUser = AuthUser(
      id: MockAuthData.demoUserId,
      name: MockAuthData.demoUserName,
      email: MockAuthData.demoUserEmail,
      groupId: 'g1',
    );

    // Map roster members m2 and m4 to userIds
    for (final entry in [('m2', 'u-sita'), ('m4', 'u-hari')]) {
      final index = store.groups['g1']!.roster.indexWhere(
        (member) => member.id == entry.$1,
      );
      final member = store.groups['g1']!.roster[index];
      store.groups['g1']!.roster[index] = MockRosterMember(
        id: member.id,
        name: member.name,
        roles: member.roles,
        joinedAt: member.joinedAt,
        expectedPaisa: member.expectedPaisa,
        userId: entry.$2,
        leftAt: member.leftAt,
      );
    }

    final authRepo = MockAuthRepository(
      latency: Duration.zero,
      store: store,
      restoredUser: hariUser,
    );

    final testAuthController = _TestAuthController(
      const AuthState.authenticated(hariUser),
    );

    late ProviderContainer container;
    AuthUser? currentUser() => switch (container.read(authControllerProvider)) {
      Authenticated(:final user) => user,
      _ => null,
    };

    container = ProviderContainer(
      overrides: [
        mockGroupStoreProvider.overrideWithValue(store),
        authRepositoryProvider.overrideWithValue(authRepo),
        authControllerProvider.overrideWith(() => testAuthController),
        clockProvider.overrideWithValue(() => now),
        updatesRepositoryProvider.overrideWith(
          (ref) => MockUpdatesRepository(
            latency: Duration.zero,
            store: store,
            currentUser: currentUser,
            now: () => now,
          ),
        ),
        paymentsRepositoryProvider.overrideWith(
          (ref) => MockPaymentsRepository(
            latency: Duration.zero,
            store: store,
            currentUser: currentUser,
            now: () => now,
          ),
        ),
        approvalsRepositoryProvider.overrideWith(
          (ref) => MockApprovalsRepository(
            latency: Duration.zero,
            store: store,
            groups: store.groups,
            currentUser: currentUser,
            now: () => now,
          ),
        ),
        reconciliationRepositoryProvider.overrideWith(
          (ref) => MockReconciliationRepository(
            latency: Duration.zero,
            store: store,
            currentUser: currentUser,
            now: () => now,
          ),
        ),
        dashboardRepositoryProvider.overrideWithValue(
          MockDashboardRepository(
            latency: Duration.zero,
            store: store,
            currentUserId: () => currentUser()?.id,
          ),
        ),
        contributionsRepositoryProvider.overrideWithValue(
          MockContributionsRepository(
            latency: Duration.zero,
            groups: store.groups,
            currentUserId: () => currentUser()?.id,
          ),
        ),
        membersRepositoryProvider.overrideWithValue(
          MockMembersRepository(
            latency: Duration.zero,
            store: store,
            groups: store.groups,
            currentUser: currentUser,
            currentUserId: () => currentUser()?.id,
            now: () => now,
          ),
        ),
        groupsRepositoryProvider.overrideWithValue(
          MockGroupsRepository(
            latency: Duration.zero,
            store: store,
            groups: store.groups,
            currentUser: currentUser,
          ),
        ),
        profileRepositoryProvider.overrideWithValue(
          MockProfileRepository(
            latency: Duration.zero,
            groups: store.groups,
            currentUserId: () => currentUser()?.id,
          ),
        ),
        transactionsRepositoryProvider.overrideWithValue(
          MockTransactionsRepository(
            latency: Duration.zero,
            store: store,
            groups: store.groups,
            currentUser: currentUser,
            now: () => now,
          ),
        ),
      ],
    );
    addTearDown(container.dispose);

    // -------------------------------------------------------------------------
    // Scenario 1: Hari sees pending payment; Treasurer verifies -> Hari sees verified
    // -------------------------------------------------------------------------
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const BrokeTravelersApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Navigate to Updates screen
    container.read(routerProvider).go(RouteNames.updatesPath);
    await tester.pumpAndSettle();

    // Hari sees pending payment update
    expect(find.text('Payment awaiting verification'), findsOneWidget);
    expect(find.textContaining('pending verification'), findsOneWidget);

    // Switch to Treasurer (u-demo) and verify Hari's payment
    testAuthController.switchUser(treasurerUser);

    // Find Hari's entry e14 and mark verified
    final e14Index = store.groups['g1']!.entries.indexWhere(
      (e) => e.id == 'e14',
    );
    store.groups['g1']!.entries[e14Index] = store
        .groups['g1']!
        .entries[e14Index]
        .copyWith(status: PaymentStatus.verified);

    // Switch back to Hari
    testAuthController.switchUser(hariUser);
    container.invalidate(updatesProvider);
    await tester.pumpAndSettle();

    // Hari now sees "Payment verified" for November and pending is gone!
    expect(find.text('Payment awaiting verification'), findsNothing);
    expect(
      find.textContaining(
        'Your NPR 700 contribution for November 2026 was verified.',
      ),
      findsOneWidget,
    );

    // -------------------------------------------------------------------------
    // Scenario 2: Approval created -> Sita sees "Vote needed"; Sita votes -> disappears
    // -------------------------------------------------------------------------
    final approvalReq = MockApprovalRequest(
      id: 'apr-e2e-1',
      groupId: 'g1',
      kind: ActivityKind.expense,
      requesterMemberId: 'm1',
      title: 'Trek Maps',
      payee: 'Map Store',
      description: 'Maps for hike',
      amountPaisa: 50000,
      createdAt: now,
      eligibleMemberIds: {'m2', 'm4'},
      status: MockApprovalStatus.open,
      closedAt: null,
      executedEntryId: null,
    );
    store.approvals.add(approvalReq);

    // Switch to Sita
    testAuthController.switchUser(sitaUser);
    container.invalidate(updatesProvider);
    await tester.pumpAndSettle();

    // Sita sees "Vote needed: Trek Maps"
    expect(find.text('Vote needed: Trek Maps'), findsOneWidget);

    // Sita votes
    store.votes.add(
      MockApprovalVote(
        requestId: 'apr-e2e-1',
        memberId: 'm2',
        approve: true,
        at: now,
      ),
    );
    container.invalidate(updatesProvider);
    await tester.pumpAndSettle();

    // "Vote needed: Trek Maps" disappears for Sita!
    expect(find.text('Vote needed: Trek Maps'), findsNothing);

    // -------------------------------------------------------------------------
    // Scenario 3: Reconciliation recorded -> All active members see reconciliation item
    // -------------------------------------------------------------------------
    final rec = MockReconciliation(
      id: 'rec-e2e-1',
      groupId: 'g1',
      statementDate: DateTime(2026, 11, 5),
      bankBalancePaisa: 530000,
      recordedBalancePaisa: 530000,
      differencePaisa: 0,
      note: 'All reconciled',
      recordedByUserId: MockAuthData.demoUserId,
      recordedAt: now,
    );
    store.reconciliations.add(rec);

    // Sita is still the current user; refresh updates
    container.invalidate(updatesProvider);
    await tester.pumpAndSettle();

    // Sita sees Bank reconciliation matched!
    expect(find.text('Bank reconciliation matched'), findsOneWidget);
    expect(
      find.textContaining('Reconciliation for 5 Nov 2026 matched'),
      findsOneWidget,
    );
  });
}
