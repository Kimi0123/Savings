import 'dart:async';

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
import 'package:broke_travelers/core/mock/ledger_math.dart';
import 'package:broke_travelers/core/providers/clock_provider.dart';
import 'package:broke_travelers/core/providers/mock_group_store_provider.dart';
import 'package:broke_travelers/features/approvals/data/repositories/mock_approvals_repository.dart';
import 'package:broke_travelers/features/approvals/domain/approval_exception.dart';
import 'package:broke_travelers/features/approvals/domain/entities/approval_request.dart';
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
import 'package:broke_travelers/features/transactions/data/repositories/mock_transactions_repository.dart';
import 'package:broke_travelers/features/transactions/presentation/providers/transactions_providers.dart';
import 'package:broke_travelers/shared/enums/activity_kind.dart';
import 'package:broke_travelers/shared/enums/group_role.dart';
import 'package:broke_travelers/shared/enums/payment_method.dart';
import 'package:broke_travelers/shared/enums/payment_status.dart';
import 'package:broke_travelers/shared/models/money.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('approval requests, voting, execution, and authorization', (
    tester,
  ) async {
    final store = MockGroupStore();
    var now = DateTime(2026, 11, 9);
    final auth = MockAuthRepository(
      latency: Duration.zero,
      store: store,
      restoredUser: const AuthUser(
        id: MockAuthData.demoUserId,
        name: MockAuthData.demoUserName,
        email: MockAuthData.demoUserEmail,
        groupId: 'g1',
      ),
    );

    final b = await auth.register(
      name: 'Member B',
      email: 'member-b@example.com',
      password: 'ValidPassword1',
    );
    await MockInvitationsRepository(
      latency: Duration.zero,
      store: store,
      currentUser: () => b,
      now: () => now,
    ).acceptInvitation(code: 'HIMA2345');
    await auth.signOut();
    await auth.signIn(
      email: MockAuthData.demoUserEmail,
      password: MockAuthData.demoUserPassword,
    );
    final owner = (await auth.restoreSession())!;
    final invitation = await MockInvitationsRepository(
      latency: Duration.zero,
      store: store,
      currentUser: () => owner,
      now: () => now,
    ).createInvitation(groupId: 'g1');
    await auth.signOut();
    final c = await auth.register(
      name: 'Member C',
      email: 'member-c@example.com',
      password: 'ValidPassword1',
    );
    await MockInvitationsRepository(
      latency: Duration.zero,
      store: store,
      currentUser: () => c,
      now: () => now,
    ).acceptInvitation(code: invitation.code);
    await auth.signOut();

    for (final entry in [('m2', 'u-sita'), ('m3', 'u-ram'), ('m4', 'u-hari')]) {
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

    late ProviderContainer container;
    AuthUser? currentUser() => switch (container.read(authControllerProvider)) {
      Authenticated(:final user) => user,
      _ => null,
    };
    MockApprovalsRepository approvals() => MockApprovalsRepository(
      latency: Duration.zero,
      store: store,
      groups: store.groups,
      currentUser: currentUser,
      now: () => now,
    );

    container = ProviderContainer(
      overrides: [
        mockGroupStoreProvider.overrideWithValue(store),
        authRepositoryProvider.overrideWithValue(auth),
        clockProvider.overrideWithValue(() => now),
        approvalsRepositoryProvider.overrideWith((ref) => approvals()),
        dashboardRepositoryProvider.overrideWithValue(
          MockDashboardRepository(
            latency: Duration.zero,
            groups: store.groups,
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
        updatesRepositoryProvider.overrideWithValue(
          MockUpdatesRepository(latency: Duration.zero, groups: store.groups),
        ),
        paymentsRepositoryProvider.overrideWithValue(
          MockPaymentsRepository(
            latency: Duration.zero,
            store: store,
            currentUser: currentUser,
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

    await auth.signIn(
      email: 'member-b@example.com',
      password: 'ValidPassword1',
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const BrokeTravelersApp(),
      ),
    );
    await tester.pumpAndSettle();
    container.read(routerProvider).go(RouteNames.approvalsPath);
    await tester.pumpAndSettle();
    expect(find.text('No requests yet'), findsOneWidget);

    unawaited(container.read(routerProvider).push(RouteNames.newApprovalPath));
    await tester.pumpAndSettle();
    expect(find.text('New request'), findsOneWidget);
    await tester.tap(find.text('Withdrawal'));
    await tester.enterText(find.byType(TextFormField).at(0), '2000');
    await tester.enterText(find.byType(TextFormField).at(1), 'Trek permits');
    await tester.enterText(find.byType(TextFormField).at(2), 'Everest Trek Co');
    final submitButton = find.byType(FilledButton, skipOffstage: false).last;
    tester.widget<FilledButton>(submitButton).onPressed!.call();
    await tester.pumpAndSettle();
    final firstId = store.approvals.single.id;
    container.read(routerProvider).go(RouteNames.approvalDetailPath(firstId));
    await tester.pumpAndSettle();
    expect(find.text('Trek permits'), findsOneWidget);
    expect(find.textContaining('needed of 5 eligible'), findsOneWidget);
    expect(find.textContaining('3 needed of 5 eligible'), findsOneWidget);
    expect(find.text('Cancel request'), findsOneWidget);
    expect(find.text('Approve'), findsNothing);

    await container.read(authControllerProvider.notifier).signOut();
    await container
        .read(authControllerProvider.notifier)
        .signIn(
          email: MockAuthData.demoUserEmail,
          password: MockAuthData.demoUserPassword,
        );
    container.invalidate(approvalProvider(firstId));
    container.invalidate(profileProvider);
    container.read(routerProvider).go(RouteNames.approvalDetailPath(firstId));
    await tester.pumpAndSettle();
    expect(find.text('Approve'), findsOneWidget);
    await tester.tap(find.text('Approve'));
    await tester.pumpAndSettle();
    expect(find.text("Your vote can't be changed."), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Confirm'));
    await tester.pumpAndSettle();

    await container.read(authControllerProvider.notifier).signOut();
    await container
        .read(authControllerProvider.notifier)
        .signIn(email: 'member-c@example.com', password: 'ValidPassword1');
    container.invalidate(approvalProvider(firstId));
    container.invalidate(profileProvider);
    container.read(routerProvider).go(RouteNames.approvalDetailPath(firstId));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Approve'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Confirm'));
    await tester.pumpAndSettle();

    const sita = AuthUser(
      id: 'u-sita',
      name: 'Sita',
      email: 'sita@example.com',
      groupId: 'g1',
    );
    await MockApprovalsRepository(
      latency: Duration.zero,
      store: store,
      groups: store.groups,
      currentUser: () => sita,
      now: () => now,
    ).vote(
      groupId: 'g1',
      requestId: firstId,
      choice: ApprovalVoteChoice.approve,
    );
    final approved = await MockApprovalsRepository(
      latency: Duration.zero,
      store: store,
      groups: store.groups,
      currentUser: () => sita,
      now: () => now,
    ).getApproval(groupId: 'g1', requestId: firstId);
    expect(approved?.status, ApprovalStatus.approved);
    const ram = AuthUser(
      id: 'u-ram',
      name: 'Ram',
      email: 'ram@example.com',
      groupId: 'g1',
    );
    expect(
      () =>
          MockApprovalsRepository(
            latency: Duration.zero,
            store: store,
            groups: store.groups,
            currentUser: () => ram,
            now: () => now,
          ).vote(
            groupId: 'g1',
            requestId: firstId,
            choice: ApprovalVoteChoice.approve,
          ),
      throwsA(
        isA<ApprovalException>().having(
          (error) => error.code,
          'code',
          ApprovalErrorCode.notOpen,
        ),
      ),
    );

    await container.read(authControllerProvider.notifier).signOut();
    await container
        .read(authControllerProvider.notifier)
        .signIn(
          email: MockAuthData.demoUserEmail,
          password: MockAuthData.demoUserPassword,
        );
    container.invalidate(approvalProvider(firstId));
    container.invalidate(profileProvider);
    container.read(routerProvider).go(RouteNames.approvalDetailPath(firstId));
    await tester.pumpAndSettle();
    await MockApprovalsRepository(
      latency: Duration.zero,
      store: store,
      groups: store.groups,
      currentUser: () => owner,
      now: () => now,
    ).executeApproval(
      groupId: 'g1',
      requestId: firstId,
      method: PaymentMethod.cash,
    );
    container.invalidate(approvalProvider(firstId));
    await tester.pumpAndSettle();
    expect(find.text('Executed'), findsOneWidget);
    expect(
      store.groups['g1']!.entries
          .where((entry) => entry.status == PaymentStatus.verified)
          .fold<int>(0, (sum, entry) => sum + signedPaisa(entry)),
      530000,
    );
    expect(store.auditLog.map((entry) => entry.action).toList(), [
      'approval.created',
      'approval.voted',
      'approval.voted',
      'approval.voted',
      'approval.decided',
      'approval.executed',
    ]);

    final sitaRepo = MockApprovalsRepository(
      latency: Duration.zero,
      store: store,
      groups: store.groups,
      currentUser: () => sita,
      now: () => now,
    );
    final rejection = await sitaRepo.createApproval(
      groupId: 'g1',
      kind: ActivityKind.expense,
      amount: Money.rupees(500),
      title: 'Trail supplies',
      payee: 'Local shop',
    );
    const hari = AuthUser(
      id: 'u-hari',
      name: 'Hari',
      email: 'hari@example.com',
      groupId: 'g1',
    );
    final ramRepo = MockApprovalsRepository(
      latency: Duration.zero,
      store: store,
      groups: store.groups,
      currentUser: () => ram,
      now: () => now,
    );
    final hariRepo = MockApprovalsRepository(
      latency: Duration.zero,
      store: store,
      groups: store.groups,
      currentUser: () => hari,
      now: () => now,
    );
    await ramRepo.vote(
      groupId: 'g1',
      requestId: rejection.id,
      choice: ApprovalVoteChoice.reject,
    );
    await hariRepo.vote(
      groupId: 'g1',
      requestId: rejection.id,
      choice: ApprovalVoteChoice.reject,
    );
    final rejected =
        await MockApprovalsRepository(
          latency: Duration.zero,
          store: store,
          groups: store.groups,
          currentUser: () => owner,
          now: () => now,
        ).vote(
          groupId: 'g1',
          requestId: rejection.id,
          choice: ApprovalVoteChoice.reject,
        );
    expect(rejected.status, ApprovalStatus.rejected);

    final bIndex = store.groups['g1']!.roster.indexWhere(
      (member) => member.userId == b.id,
    );
    final bMember = store.groups['g1']!.roster[bIndex];
    store.groups['g1']!.roster[bIndex] = bMember.copyWith(
      roles: {...bMember.roles, GroupRole.treasurer},
    );
    final bUser = b.copyWith(groupId: 'g1');
    final bRequest =
        await MockApprovalsRepository(
          latency: Duration.zero,
          store: store,
          groups: store.groups,
          currentUser: () => bUser,
          now: () => now,
        ).createApproval(
          groupId: 'g1',
          kind: ActivityKind.expense,
          amount: Money.rupees(100),
          title: 'B expense',
          payee: 'B payee',
        );
    for (final voter in [c, sita, ram]) {
      await MockApprovalsRepository(
        latency: Duration.zero,
        store: store,
        groups: store.groups,
        currentUser: () => voter,
        now: () => now,
      ).vote(
        groupId: 'g1',
        requestId: bRequest.id,
        choice: ApprovalVoteChoice.approve,
      );
    }
    expect(
      () => MockApprovalsRepository(
        latency: Duration.zero,
        store: store,
        groups: store.groups,
        currentUser: () => bUser,
        now: () => now,
      ).executeApproval(groupId: 'g1', requestId: bRequest.id),
      throwsA(
        isA<ApprovalException>().having(
          (error) => error.code,
          'code',
          ApprovalErrorCode.ownRequest,
        ),
      ),
    );
    await MockApprovalsRepository(
      latency: Duration.zero,
      store: store,
      groups: store.groups,
      currentUser: () => owner,
      now: () => now,
    ).executeApproval(groupId: 'g1', requestId: bRequest.id);

    final expired = await sitaRepo.createApproval(
      groupId: 'g1',
      kind: ActivityKind.withdrawal,
      amount: Money.rupees(100),
      title: 'Expired request',
      payee: 'Old payee',
    );
    now = now.add(const Duration(days: 8));
    expect(
      (await sitaRepo.getApproval(
        groupId: 'g1',
        requestId: expired.id,
      ))?.status,
      ApprovalStatus.expired,
    );
    expect(
      () => sitaRepo.vote(
        groupId: 'g1',
        requestId: expired.id,
        choice: ApprovalVoteChoice.approve,
      ),
      throwsA(isA<ApprovalException>()),
    );

    final summary = await container.read(dashboardSummaryProvider.future);
    expect(summary.pendingAmount.formatted, 'NPR 700');
    expect(summary.verifiedBalance.formatted, 'NPR 5,200');
    expect(store.groups['g1']!.activeRoster.length, 6);
    expect(
      store.groups['g1']!.entries
          .where(
            (entry) =>
                entry.kind == ActivityKind.contribution &&
                entry.status == PaymentStatus.verified,
          )
          .fold<int>(0, (sum, entry) => sum + signedPaisa(entry)),
      770000,
    );
  });
}
