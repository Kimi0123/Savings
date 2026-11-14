import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:broke_travelers/app/app.dart';
import 'package:broke_travelers/app/routes/app_router.dart';
import 'package:broke_travelers/app/routes/route_names.dart';
import 'package:broke_travelers/core/mock/mock_auth_data.dart';
import 'package:broke_travelers/core/mock/mock_group_store.dart';
import 'package:broke_travelers/core/mock/ledger_math.dart';
import 'package:broke_travelers/core/providers/clock_provider.dart';
import 'package:broke_travelers/core/providers/mock_group_store_provider.dart';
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
import 'package:broke_travelers/shared/enums/payment_method.dart';
import 'package:broke_travelers/shared/enums/payment_status.dart';
import 'package:broke_travelers/shared/enums/group_role.dart';

AuthUser? _currentUser(ProviderContainer container) =>
    switch (container.read(authControllerProvider)) {
      Authenticated(:final user) => user,
      _ => null,
    };

Future<void> _selectTab(WidgetTester tester, String label) async {
  final tab = find.descendant(
    of: find.byType(NavigationBar),
    matching: find.text(label),
  );
  await tester.tap(tab);
  await tester.pumpAndSettle();
}

Future<void> _expectHome(
  WidgetTester tester,
  ProviderContainer container,
  String balance,
) async {
  await _selectTab(tester, 'Home');
  await _selectTab(tester, 'Home');
  await tester.scrollUntilVisible(
    find.text('November 2026 contributions'),
    250,
  );
  await tester.drag(
    find.text('November 2026 contributions'),
    const Offset(0, 600),
  );
  await tester.pumpAndSettle();
  expect(find.text(balance), findsOneWidget);
  expect(find.text('Pending verification: NPR 700'), findsOneWidget);
  final summary = await container.read(dashboardSummaryProvider.future);
  expect(
    summary.balanceHistory.last.verifiedBalanceAtMonthEnd.formatted,
    balance,
  );
}

Future<void> _openActivity(WidgetTester tester, int count) async {
  await _selectTab(tester, 'Activity');
  expect(find.text('$count transactions'), findsOneWidget);
}

Future<void> _record(
  WidgetTester tester, {
  required GoRouter router,
  required String title,
  required String amount,
  required bool expense,
}) async {
  unawaited(router.push(RouteNames.recordTransactionPath));
  await tester.pumpAndSettle();
  if (expense) {
    await tester.tap(find.text('Expense'));
    await tester.pump();
  }
  final fields = find.byType(TextFormField);
  await tester.enterText(fields.at(0), amount);
  await tester.enterText(fields.at(2), title);
  if (expense) {
    final paymentMethod = find.byType(DropdownButtonFormField<PaymentMethod?>);
    await tester.ensureVisible(paymentMethod);
    await tester.tap(paymentMethod);
    await tester.pumpAndSettle();
    await tester.tap(find.text(PaymentMethod.cash.label));
  }
  await tester.ensureVisible(
    find.widgetWithText(FilledButton, 'Record transaction'),
  );
  tester
      .widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Record transaction'),
      )
      .onPressed!
      .call();
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('records, reverses, and authorizes transaction history', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final store = MockGroupStore();
    const owner = AuthUser(
      id: MockAuthData.demoUserId,
      name: MockAuthData.demoUserName,
      email: MockAuthData.demoUserEmail,
      groupId: 'g1',
    );
    final auth = MockAuthRepository(
      latency: Duration.zero,
      store: store,
      restoredUser: owner,
    );
    final member = await auth.register(
      name: 'Member B',
      email: 'member-b@example.com',
      password: 'ValidPassword1',
    );
    await MockInvitationsRepository(
      latency: Duration.zero,
      store: store,
      currentUser: () => member,
      now: () => DateTime(2026, 11, 9),
    ).acceptInvitation(code: 'HIMA2345');
    await auth.signIn(
      email: MockAuthData.demoUserEmail,
      password: MockAuthData.demoUserPassword,
    );
    late ProviderContainer container;
    AuthUser? user() => _currentUser(container);
    container = ProviderContainer(
      overrides: [
        mockGroupStoreProvider.overrideWithValue(store),
        authRepositoryProvider.overrideWithValue(auth),
        clockProvider.overrideWithValue(() => DateTime(2026, 11, 9)),
        dashboardRepositoryProvider.overrideWithValue(
          MockDashboardRepository(
            latency: Duration.zero,
            groups: store.groups,
            currentUserId: () => user()?.id,
          ),
        ),
        contributionsRepositoryProvider.overrideWithValue(
          MockContributionsRepository(
            latency: Duration.zero,
            groups: store.groups,
            currentUserId: () => user()?.id,
          ),
        ),
        membersRepositoryProvider.overrideWithValue(
          MockMembersRepository(
            latency: Duration.zero,
            groups: store.groups,
            store: store,
            currentUser: user,
            currentUserId: () => user()?.id,
            now: () => DateTime(2026, 11, 9),
          ),
        ),
        groupsRepositoryProvider.overrideWithValue(
          MockGroupsRepository(
            latency: Duration.zero,
            groups: store.groups,
            store: store,
            currentUser: user,
            now: () => DateTime(2026, 11, 9),
          ),
        ),
        updatesRepositoryProvider.overrideWithValue(
          MockUpdatesRepository(latency: Duration.zero, groups: store.groups),
        ),
        profileRepositoryProvider.overrideWithValue(
          MockProfileRepository(
            latency: Duration.zero,
            groups: store.groups,
            currentUserId: () => user()?.id,
          ),
        ),
        paymentsRepositoryProvider.overrideWithValue(
          MockPaymentsRepository(
            latency: Duration.zero,
            store: store,
            currentUser: user,
          ),
        ),
        transactionsRepositoryProvider.overrideWithValue(
          MockTransactionsRepository(
            latency: Duration.zero,
            store: store,
            groups: store.groups,
            currentUser: user,
            now: () => DateTime(2026, 11, 9),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const BrokeTravelersApp(),
      ),
    );
    await tester.pumpAndSettle();

    await _expectHome(tester, container, 'NPR 7,300');
    await _openActivity(tester, 14);

    await _record(
      tester,
      router: container.read(routerProvider),
      title: 'Savings interest',
      amount: '100.50',
      expense: false,
    );
    final interestId = store.groups['g1']!.entries.last.id;
    await _expectHome(tester, container, 'NPR 7,400.50');
    await _openActivity(tester, 15);
    expect(find.text('+NPR 100.50'), findsOneWidget);

    await _record(
      tester,
      router: container.read(routerProvider),
      title: 'Group dinner 2',
      amount: '1200',
      expense: true,
    );
    final expenseId = store.groups['g1']!.entries.last.id;
    await _expectHome(tester, container, 'NPR 6,200.50');
    await _openActivity(tester, 16);
    expect(
      (await container.read(profileProvider.future)).roles,
      contains(GroupRole.treasurer),
    );
    final expense = store.groups['g1']!.entries.singleWhere(
      (entry) => entry.id == expenseId,
    );
    expect(expense.kind, ActivityKind.expense);
    expect(expense.status.name, 'verified');
    expect(expense.reversesEntryId, isNull);

    unawaited(
      container.read(routerProvider).push(RouteNames.recordTransactionPath),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Expense'));
    await tester.enterText(find.byType(TextFormField).at(0), '10000');
    await tester.enterText(find.byType(TextFormField).at(2), 'Too expensive');
    await tester.ensureVisible(
      find.widgetWithText(FilledButton, 'Record transaction'),
    );
    tester
        .widget<FilledButton>(
          find.widgetWithText(FilledButton, 'Record transaction'),
        )
        .onPressed!
        .call();
    await tester.pumpAndSettle();
    expect(
      find.text("The group's verified balance is too low for this expense."),
      findsOneWidget,
    );
    await _openActivity(tester, 16);

    await container
        .read(reverseTransactionControllerProvider.notifier)
        .reverse(transactionId: expenseId, reason: 'Entered twice');
    await tester.pumpAndSettle();
    container.read(routerProvider).go(RouteNames.activityDetailPath(expenseId));
    await tester.pumpAndSettle();
    expect(
      store.groups['g1']!.entries.any(
        (entry) => entry.reversesEntryId == expenseId,
      ),
      isTrue,
    );
    await _expectHome(tester, container, 'NPR 7,400.50');
    container.read(routerProvider).go(RouteNames.activityPath);
    await tester.pumpAndSettle();
    expect(find.text('17 transactions'), findsOneWidget);
    container.read(routerProvider).go(RouteNames.activityDetailPath(expenseId));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();

    await container
        .read(reverseTransactionControllerProvider.notifier)
        .reverse(transactionId: interestId, reason: 'Wrong account');
    await tester.pumpAndSettle();
    await _expectHome(tester, container, 'NPR 7,300');
    container.read(routerProvider).go(RouteNames.activityPath);
    await tester.pumpAndSettle();
    expect(find.text('18 transactions'), findsOneWidget);

    final entries = store.groups['g1']!.entries;
    expect(
      entries
          .where(
            (entry) =>
                entry.kind == ActivityKind.contribution &&
                entry.status == PaymentStatus.verified,
          )
          .fold<int>(0, (sum, entry) => sum + signedPaisa(entry)),
      770000,
    );
    expect(
      entries
          .where((entry) => entry.kind != ActivityKind.contribution)
          .fold<int>(0, (sum, entry) => sum + signedPaisa(entry)),
      -40000,
    );
    expect(store.auditLog.map((entry) => entry.action).toList(), [
      'transaction.recorded',
      'transaction.recorded',
      'transaction.reversed',
      'transaction.reversed',
    ]);
    expect(
      store.auditLog.every((entry) => entry.actorUserId == owner.id),
      isTrue,
    );

    await container.read(authControllerProvider.notifier).signOut();
    await container
        .read(authControllerProvider.notifier)
        .signIn(email: 'member-b@example.com', password: 'ValidPassword1');
    container.invalidate(profileProvider);
    container.invalidate(transactionsProvider);
    await tester.pumpAndSettle();
    await _openActivity(tester, 18);
    expect(find.byType(FloatingActionButton), findsNothing);
    container.read(routerProvider).go(RouteNames.recordTransactionPath);
    await tester.pumpAndSettle();
    expect(
      find.text("You can't record transactions for this group."),
      findsOneWidget,
    );
    expect(find.text('Reverse this transaction'), findsNothing);
    container.read(routerProvider).go(RouteNames.activityDetailPath(expenseId));
    await tester.pumpAndSettle();
    expect(find.text('Reverse this transaction'), findsNothing);
  });
}
