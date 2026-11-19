// ignore_for_file: prefer_const_constructors

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:broke_travelers/app/app.dart';
import 'package:broke_travelers/core/mock/mock_group_store.dart';
import 'package:broke_travelers/core/providers/clock_provider.dart';
import 'package:broke_travelers/core/providers/mock_group_store_provider.dart';
import 'package:broke_travelers/features/approvals/data/repositories/mock_approvals_repository.dart';
import 'package:broke_travelers/features/approvals/domain/entities/approval_request.dart';
import 'package:broke_travelers/features/approvals/presentation/providers/approvals_providers.dart';
import 'package:broke_travelers/features/authentication/data/repositories/mock_auth_repository.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_user.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_state.dart';
import 'package:broke_travelers/core/mock/mock_ledger_data.dart';
import 'package:broke_travelers/shared/enums/group_role.dart';
import 'package:broke_travelers/shared/models/money.dart';
import '../../helpers/test_app.dart';
import 'package:broke_travelers/core/error/permission_denied_exception.dart';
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
import 'package:broke_travelers/features/transactions/data/repositories/mock_transactions_repository.dart';
import 'package:broke_travelers/features/transactions/presentation/providers/transactions_providers.dart';
import 'package:broke_travelers/features/reports/data/repositories/mock_reconciliation_repository.dart';
import 'package:broke_travelers/features/reports/data/repositories/mock_reports_repository.dart';
import 'package:broke_travelers/features/reports/domain/reconciliation.dart';
import 'package:broke_travelers/features/reports/domain/repositories/reconciliation_repository.dart';
import 'package:broke_travelers/features/reports/domain/repositories/reports_repository.dart';
import 'package:broke_travelers/features/reports/domain/report_entities.dart';
import 'package:broke_travelers/features/reports/presentation/providers/reports_providers.dart';
import 'package:broke_travelers/shared/enums/activity_kind.dart';

AuthUser? _currentUser(ProviderContainer container) =>
    switch (container.read(authControllerProvider)) {
      Authenticated(:final user) => user,
      _ => null,
    };

Widget _app(ProviderContainer container) => UncontrolledProviderScope(
  container: container,
  child: const BrokeTravelersApp(),
);

Finder _tab(WidgetTester tester, String label) =>
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label));

Future<void> _selectTab(WidgetTester tester, String label) async {
  await tester.tap(_tab(tester, label));
  await tester.pumpAndSettle();
}

/// Builds a container with all repositories sharing one fresh [MockGroupStore].
ProviderContainer _container(
  MockGroupStore store, {
  ReportsRepository? reportsRepository,
  ReconciliationRepository? reconciliationRepository,
}) {
  late ProviderContainer container;
  AuthUser? user() => _currentUser(container);
  container = ProviderContainer(
    overrides: [
      mockGroupStoreProvider.overrideWithValue(store),
      authRepositoryProvider.overrideWithValue(
        MockAuthRepository(
          latency: Duration.zero,
          store: store,
          restoredUser: kDefaultTestAuthUser,
        ),
      ),
      clockProvider.overrideWithValue(() => DateTime(2026, 11, 6)),
      approvalsRepositoryProvider.overrideWithValue(
        MockApprovalsRepository(
          latency: Duration.zero,
          store: store,
          groups: store.groups,
          currentUser: user,
          now: () => DateTime(2026, 11, 6),
        ),
      ),
      dashboardRepositoryProvider.overrideWithValue(
        MockDashboardRepository(
          latency: Duration.zero,
          store: store,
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
          store: store,
          groups: store.groups,
          currentUser: user,
          currentUserId: () => user()?.id,
          now: () => DateTime(2026, 11, 6),
        ),
      ),
      groupsRepositoryProvider.overrideWithValue(
        MockGroupsRepository(
          latency: Duration.zero,
          store: store,
          groups: store.groups,
          currentUser: user,
          now: () => DateTime(2026, 11, 6),
        ),
      ),
      updatesRepositoryProvider.overrideWithValue(
        MockUpdatesRepository(
          latency: Duration.zero,
          store: store,
          currentUser: user,
          now: () => DateTime(2026, 11, 6),
        ),
      ),
      profileRepositoryProvider.overrideWithValue(
        MockProfileRepository(
          latency: Duration.zero,
          groups: store.groups,
          currentUserId: () => user()?.id,
        ),
      ),
      transactionsRepositoryProvider.overrideWithValue(
        MockTransactionsRepository(
          latency: Duration.zero,
          store: store,
          groups: store.groups,
          currentUser: user,
          now: () => DateTime(2026, 11, 6),
        ),
      ),
      paymentsRepositoryProvider.overrideWithValue(
        MockPaymentsRepository(
          latency: Duration.zero,
          store: store,
          currentUser: user,
        ),
      ),
      reportsRepositoryProvider.overrideWithValue(
        reportsRepository ??
            MockReportsRepository(
              latency: Duration.zero,
              store: store,
              groups: store.groups,
              currentUser: user,
              now: () => DateTime(2026, 11, 6),
            ),
      ),
      reconciliationRepositoryProvider.overrideWithValue(
        reconciliationRepository ??
            MockReconciliationRepository(
              latency: Duration.zero,
              store: store,
              currentUser: user,
              now: () => DateTime(2026, 11, 6),
            ),
      ),
    ],
  );
  return container;
}

/// Sets the demo user's roster roles in the fresh [store].
void _setDemoRoles(MockGroupStore store, Set<GroupRole> roles) {
  final roster = store.groups['g1']!.roster;
  final index = roster.indexWhere((member) => member.id == 'm1');
  final member = roster[index];
  roster[index] = MockRosterMember(
    id: member.id,
    name: member.name,
    roles: roles,
    joinedAt: member.joinedAt,
    expectedPaisa: member.expectedPaisa,
    userId: member.userId,
  );
}

/// Links the demo-user roster members to test auth users for voting.
void _linkRosterUsers(MockGroupStore store) {
  final roster = store.groups['g1']!.roster;
  const entries = [('m2', 'u-sita'), ('m3', 'u-ram')];
  for (final (memberId, userId) in entries) {
    final index = roster.indexWhere((member) => member.id == memberId);
    final member = roster[index];
    roster[index] = MockRosterMember(
      id: member.id,
      name: member.name,
      roles: member.roles,
      joinedAt: member.joinedAt,
      expectedPaisa: member.expectedPaisa,
      userId: userId,
    );
  }
}

/// Reaches the reports hub via Profile -> Group details -> Reports.
Future<void> _openReportsHub(WidgetTester tester) async {
  await _selectTab(tester, 'Profile');
  await tester.tap(find.text('Group details'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Reports'));
  await tester.pumpAndSettle();
  expect(find.text('Monthly report'), findsOneWidget);
}

/// Opens a report card from the reports hub.
Future<void> _openReportCard(WidgetTester tester, String title) async {
  await tester.tap(find.text(title));
  await tester.pumpAndSettle();
}

/// Opens the reconciliation form and enters the given bank balance.
Future<void> _openReconciliationForm(WidgetTester tester, String amount) async {
  await tester.tap(find.text('Record reconciliation'));
  await tester.pumpAndSettle();
  expect(find.text('Statement date'), findsOneWidget);
  await tester.enterText(find.byType(TextField).at(0), amount);
  await tester.pumpAndSettle();
}

/// Picks 31 October 2026 in the form's date picker.
Future<void> _pickStatementDate(WidgetTester tester) async {
  await tester.tap(find.text('Statement date'));
  await tester.pumpAndSettle();
  await tester.tap(find.byIcon(Icons.chevron_left));
  await tester.pumpAndSettle();
  await tester.tap(find.text('31'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
}

/// Submits the reconciliation form.
Future<void> _submitReconciliation(WidgetTester tester) async {
  await tester.tap(find.widgetWithText(FilledButton, 'Save reconciliation'));
  await tester.pumpAndSettle();
}

/// Records a reconciliation through the repository.
Future<void> _recordReconciliation(
  ReconciliationRepository repository,
  DateTime date,
  Money bankBalance,
) => repository.recordReconciliation(
  groupId: 'g1',
  statementDate: date,
  bankBalance: bankBalance,
);

/// Reports repository that throws once on the first call of each method.
class _FlakyReportsRepository implements ReportsRepository {
  _FlakyReportsRepository(this.delegate);

  final ReportsRepository delegate;
  int monthlyCalls = 0;
  int memberCalls = 0;
  int annualCalls = 0;
  int outflowCalls = 0;

  @override
  Future<MonthlyReport> getMonthlyReport({
    required String groupId,
    required DateTime month,
  }) async {
    if (monthlyCalls++ < 1) throw Exception('network');
    return delegate.getMonthlyReport(groupId: groupId, month: month);
  }

  @override
  Future<MemberReport> getMemberReport({
    required String groupId,
    required DateTime month,
  }) async {
    if (memberCalls++ < 1) throw Exception('network');
    return delegate.getMemberReport(groupId: groupId, month: month);
  }

  @override
  Future<AnnualReport> getAnnualReport({
    required String groupId,
    required int year,
    required DateTime lastMonth,
  }) async {
    if (annualCalls++ < 1) throw Exception('network');
    return delegate.getAnnualReport(
      groupId: groupId,
      year: year,
      lastMonth: lastMonth,
    );
  }

  @override
  Future<OutflowReport> getOutflowReport({
    required String groupId,
    required int year,
    required ActivityKind kind,
  }) async {
    if (outflowCalls++ < 1) throw Exception('network');
    return delegate.getOutflowReport(groupId: groupId, year: year, kind: kind);
  }
}

/// Reconciliation repository that throws once on the first history call.
class _FlakyReconciliationRepository implements ReconciliationRepository {
  _FlakyReconciliationRepository(this.delegate);

  final ReconciliationRepository delegate;
  int historyCalls = 0;

  @override
  Future<List<Reconciliation>> getReconciliations({
    required String groupId,
  }) async {
    if (historyCalls++ < 1) throw Exception('network');
    return delegate.getReconciliations(groupId: groupId);
  }

  @override
  Future<Money> getRecordedBalance({
    required String groupId,
    required DateTime date,
  }) => delegate.getRecordedBalance(groupId: groupId, date: date);

  @override
  Future<Reconciliation> recordReconciliation({
    required String groupId,
    required DateTime statementDate,
    required Money bankBalance,
    String? note,
    String? idempotencyKey,
  }) => delegate.recordReconciliation(
    groupId: groupId,
    statementDate: statementDate,
    bankBalance: bankBalance,
    note: note,
    idempotencyKey: idempotencyKey,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  Future<void> pumpApp(WidgetTester tester, ProviderContainer container) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_app(container));
    await tester.pumpAndSettle();
  }

  group('reports navigation', () {
    testWidgets(
      'Profile -> Group details -> Reports -> Monthly -> back x3 returns to Profile root',
      (tester) async {
        final store = MockGroupStore();
        final container = _container(store);
        await pumpApp(tester, container);

        await _openReportsHub(tester);
        await _openReportCard(tester, 'Monthly report');
        expect(find.text('November 2026'), findsOneWidget);

        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.text('Bank reconciliation'), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.text('Group details'), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.byType(NavigationBar), findsOneWidget);
        await _selectTab(tester, 'Profile');
        expect(find.text('Group'), findsOneWidget);
      },
    );
  });

  group('reports hub', () {
    testWidgets(
      'shows six cards and the reconciliation hint after recording one',
      (tester) async {
        final store = MockGroupStore();
        final container = _container(store);
        await pumpApp(tester, container);

        await _openReportsHub(tester);
        expect(find.text('Member-wise report'), findsOneWidget);
        expect(find.text('Annual savings'), findsOneWidget);
        expect(find.text('Expense report'), findsOneWidget);
        expect(find.text('Withdrawal report'), findsOneWidget);
        expect(find.text('Bank reconciliation'), findsOneWidget);
        expect(find.textContaining('Not reconciled yet'), findsOneWidget);

        await _recordReconciliation(
          container.read(reconciliationRepositoryProvider),
          DateTime(2026, 10, 31),
          Money.rupees(5200),
        );
        container.invalidate(reconciliationsProvider);
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Last: 31 Oct 2026 · matched'),
          findsOneWidget,
        );
      },
    );
  });

  group('monthly report', () {
    testWidgets(
      'shows November numbers and the selector moves to October and September',
      (tester) async {
        final store = MockGroupStore();
        final container = _container(store);
        await pumpApp(tester, container);

        await _openReportsHub(tester);
        await _openReportCard(tester, 'Monthly report');
        expect(find.text('November 2026'), findsOneWidget);
        expect(find.text('NPR 5,200'), findsOneWidget);
        expect(find.text('NPR 7,300'), findsOneWidget);
        expect(find.text('Not included in verified balance'), findsOneWidget);
        expect(find.text('3 of 4'), findsOneWidget);

        final next = tester.widget<IconButton>(
          find
              .ancestor(
                of: find.byTooltip('Next month'),
                matching: find.byType(IconButton),
              )
              .first,
        );
        expect(next.onPressed, isNull);

        await tester.tap(find.byTooltip('Previous month'));
        await tester.pumpAndSettle();
        expect(find.text('October 2026'), findsOneWidget);
        expect(find.text('+NPR 100'), findsOneWidget);
        expect(find.text('-NPR 500'), findsOneWidget);
        expect(find.text('NPR 5,200'), findsOneWidget);

        await tester.tap(find.byTooltip('Previous month'));
        await tester.pumpAndSettle();
        expect(find.text('September 2026'), findsOneWidget);
        final previous = tester.widget<IconButton>(
          find
              .ancestor(
                of: find.byTooltip('Previous month'),
                matching: find.byType(IconButton),
              )
              .first,
        );
        expect(previous.onPressed, isNull);
      },
    );
  });

  group('member report', () {
    testWidgets('shows November rows including Hari pending and totals', (
      tester,
    ) async {
      final store = MockGroupStore();
      final container = _container(store);
      await pumpApp(tester, container);

      await _openReportsHub(tester);
      await _openReportCard(tester, 'Member-wise report');
      expect(find.text('November 2026'), findsOneWidget);
      expect(find.text('Nirvan'), findsOneWidget);
      expect(find.text('Hari'), findsOneWidget);
      expect(find.text('Pending verification'), findsOneWidget);
      expect(find.textContaining('Totals: Expected NPR 2,800'), findsOneWidget);
    });
  });

  group('annual report', () {
    testWidgets('shows 2026 totals and chart semantics naming three months', (
      tester,
    ) async {
      final store = MockGroupStore();
      final container = _container(store);
      await pumpApp(tester, container);

      await _openReportsHub(tester);
      await _openReportCard(tester, 'Annual savings');
      expect(find.text('2026 summary'), findsOneWidget);
      expect(find.text('NPR 7,700'), findsOneWidget);
      expect(find.text('NPR 100'), findsWidgets);
      expect(find.text('-NPR 500'), findsWidgets);
      expect(find.text('Closing balance by month'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('September')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('October')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('November')), findsOneWidget);
    });
  });

  group('outflow reports', () {
    testWidgets('expense report lists Group dinner and opens the detail', (
      tester,
    ) async {
      final store = MockGroupStore();
      final container = _container(store);
      await pumpApp(tester, container);

      await _openReportsHub(tester);
      await _openReportCard(tester, 'Expense report');
      expect(find.text('Group dinner'), findsOneWidget);
      expect(find.text('-NPR 500'), findsOneWidget);
      await tester.tap(find.text('Group dinner'));
      await tester.pumpAndSettle();
      expect(find.text('Transaction'), findsOneWidget);
      expect(find.text('Group dinner'), findsOneWidget);
    });

    testWidgets(
      'withdrawal report shows the empty state then rows after approval execution',
      (tester) async {
        final store = MockGroupStore();
        _linkRosterUsers(store);
        final container = _container(store);
        await pumpApp(tester, container);

        await _openReportsHub(tester);
        await _openReportCard(tester, 'Withdrawal report');
        expect(find.text('No withdrawals recorded'), findsOneWidget);

        const sita = AuthUser(
          id: 'u-sita',
          name: 'Sita',
          email: 'sita@example.com',
          groupId: 'g1',
        );
        const ram = AuthUser(
          id: 'u-ram',
          name: 'Ram',
          email: 'ram@example.com',
          groupId: 'g1',
        );
        final approvals = MockApprovalsRepository(
          latency: Duration.zero,
          store: store,
          groups: store.groups,
          currentUser: () => kDefaultTestAuthUser,
          now: () => DateTime(2026, 11, 6),
        );
        final request = await approvals.createApproval(
          groupId: 'g1',
          kind: ActivityKind.withdrawal,
          amount: Money.rupees(2000),
          title: 'Trek permits',
          payee: 'Everest Trek Co',
        );
        for (final voter in [sita, ram]) {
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
        await approvals.executeApproval(groupId: 'g1', requestId: request.id);

        container.invalidate(outflowReportProvider);
        await tester.pumpAndSettle();
        expect(find.text('Trek permits'), findsOneWidget);
        expect(find.text('-NPR 2,000'), findsOneWidget);
      },
    );
  });

  group('reconciliation', () {
    testWidgets('treasurer records a matched entry and Home caption updates', (
      tester,
    ) async {
      final store = MockGroupStore();
      final container = _container(store);
      await pumpApp(tester, container);

      await _selectTab(tester, 'Home');
      expect(find.text('Not reconciled yet'), findsOneWidget);

      await _openReportsHub(tester);
      await _openReportCard(tester, 'Bank reconciliation');
      expect(find.text('Record reconciliation'), findsOneWidget);
      await _openReconciliationForm(tester, '5200');
      await _pickStatementDate(tester);
      expect(
        find.textContaining('Recorded balance on 31 Oct 2026'),
        findsOneWidget,
      );
      await _submitReconciliation(tester);
      expect(find.text('Reconciliation recorded'), findsOneWidget);
      expect(find.text('Matched'), findsOneWidget);
      expect(find.text('Bank balance: NPR 5,200'), findsOneWidget);
      expect(find.text('Recorded balance: NPR 5,200'), findsOneWidget);
      expect(find.text('Difference: matches'), findsOneWidget);
      expect(find.text('Recorded by Nirvan on 6 Nov 2026'), findsOneWidget);

      await _selectTab(tester, 'Home');
      expect(
        find.text('Last reconciled 31 Oct 2026 · matched'),
        findsOneWidget,
      );
    });

    testWidgets('treasurer records a mismatch with the difference', (
      tester,
    ) async {
      final store = MockGroupStore();
      final container = _container(store);
      await pumpApp(tester, container);

      await _openReportsHub(tester);
      await _openReportCard(tester, 'Bank reconciliation');
      await _openReconciliationForm(tester, '5000');
      await _pickStatementDate(tester);
      expect(find.textContaining('Difference: -NPR 200'), findsOneWidget);
      await _submitReconciliation(tester);
      expect(find.text('Mismatch'), findsOneWidget);
      expect(find.text('Difference: -NPR 200 (bank is lower)'), findsOneWidget);
      expect(
        find.text(
          'The bank and the app differ. Check for payments not yet verified or entries not yet recorded.',
        ),
        findsOneWidget,
      );
      await _selectTab(tester, 'Home');
      expect(
        find.text(
          'Last reconciled 31 Oct 2026 · difference -NPR 200 (bank is lower)',
        ),
        findsOneWidget,
      );
    });

    testWidgets('duplicate date shows the banner', (tester) async {
      final store = MockGroupStore();
      final container = _container(store);
      await pumpApp(tester, container);

      await _recordReconciliation(
        container.read(reconciliationRepositoryProvider),
        DateTime(2026, 10, 31),
        Money.rupees(5200),
      );
      await _openReportsHub(tester);
      await _openReportCard(tester, 'Bank reconciliation');
      await _openReconciliationForm(tester, '5200');
      await _pickStatementDate(tester);
      await _submitReconciliation(tester);
      expect(
        find.text('A reconciliation for this date already exists.'),
        findsOneWidget,
      );
    });

    testWidgets('non-treasurer sees the history but no record button', (
      tester,
    ) async {
      final store = MockGroupStore();
      _setDemoRoles(store, {GroupRole.member});
      final container = _container(store);
      await pumpApp(tester, container);

      await _openReportsHub(tester);
      await _openReportCard(tester, 'Bank reconciliation');
      expect(find.text('No reconciliations yet'), findsOneWidget);
      expect(find.text('Record reconciliation'), findsNothing);
    });

    testWidgets(
      'owner without treasurer sees the history but no record button',
      (tester) async {
        final store = MockGroupStore();
        _setDemoRoles(store, {GroupRole.owner});
        final container = _container(store);
        await pumpApp(tester, container);

        await _openReportsHub(tester);
        await _openReportCard(tester, 'Bank reconciliation');
        expect(find.text('No reconciliations yet'), findsOneWidget);
        expect(find.text('Record reconciliation'), findsNothing);
      },
    );

    testWidgets('double tap records exactly once', (tester) async {
      final store = MockGroupStore();
      var recordCalls = 0;
      final delegate = MockReconciliationRepository(
        latency: Duration.zero,
        store: store,
        currentUser: () => kDefaultTestAuthUser,
        now: () => DateTime(2026, 11, 6),
      );
      final countingRepo = _CountingReconciliationRepository(
        delegate,
        onRecord: () => recordCalls++,
      );
      final container = _container(
        store,
        reconciliationRepository: countingRepo,
      );
      await pumpApp(tester, container);

      await _openReportsHub(tester);
      await _openReportCard(tester, 'Bank reconciliation');
      await _openReconciliationForm(tester, '5200');
      await _pickStatementDate(tester);
      final button = find.widgetWithText(FilledButton, 'Save reconciliation');
      await tester.tap(button, warnIfMissed: false);
      await tester.tap(button, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(recordCalls, 1);
      expect(find.text('Reconciliation recorded'), findsOneWidget);
    });

    testWidgets('invalidInput shows the banner', (tester) async {
      final store = MockGroupStore();
      final throwingRepo = _ThrowingReconciliationRepository(
        delegate: MockReconciliationRepository(
          latency: Duration.zero,
          store: store,
          currentUser: () => kDefaultTestAuthUser,
          now: () => DateTime(2026, 11, 6),
        ),
        code: _ThrowingCode.invalidInput,
      );
      final container = _container(
        store,
        reconciliationRepository: throwingRepo,
      );
      await pumpApp(tester, container);

      await _openReportsHub(tester);
      await _openReportCard(tester, 'Bank reconciliation');
      await _openReconciliationForm(tester, '5200');
      await _pickStatementDate(tester);
      await _submitReconciliation(tester);
      expect(find.text('Check the details and try again.'), findsOneWidget);
    });

    testWidgets('permission denied shows the banner', (tester) async {
      final store = MockGroupStore();
      final throwingRepo = _ThrowingReconciliationRepository(
        delegate: MockReconciliationRepository(
          latency: Duration.zero,
          store: store,
          currentUser: () => kDefaultTestAuthUser,
          now: () => DateTime(2026, 11, 6),
        ),
        code: _ThrowingCode.permissionDenied,
      );
      final container = _container(
        store,
        reconciliationRepository: throwingRepo,
      );
      await pumpApp(tester, container);

      await _openReportsHub(tester);
      await _openReportCard(tester, 'Bank reconciliation');
      await _openReconciliationForm(tester, '5200');
      await _pickStatementDate(tester);
      await _submitReconciliation(tester);
      expect(
        find.text("You can't record reconciliations for this group."),
        findsOneWidget,
      );
    });

    testWidgets('unknown error shows the banner', (tester) async {
      final store = MockGroupStore();
      final throwingRepo = _ThrowingReconciliationRepository(
        delegate: MockReconciliationRepository(
          latency: Duration.zero,
          store: store,
          currentUser: () => kDefaultTestAuthUser,
          now: () => DateTime(2026, 11, 6),
        ),
        code: _ThrowingCode.unknown,
      );
      final container = _container(
        store,
        reconciliationRepository: throwingRepo,
      );
      await pumpApp(tester, container);

      await _openReportsHub(tester);
      await _openReportCard(tester, 'Bank reconciliation');
      await _openReconciliationForm(tester, '5200');
      await _pickStatementDate(tester);
      await _submitReconciliation(tester);
      expect(
        find.text("We couldn't save the reconciliation. Please try again."),
        findsOneWidget,
      );
    });
  });

  group('report screens error with retry', () {
    testWidgets('monthly report shows the fixed error text and recovers', (
      tester,
    ) async {
      final store = MockGroupStore();
      final reportsRepo = MockReportsRepository(
        latency: Duration.zero,
        store: store,
        currentUser: () => kDefaultTestAuthUser,
        now: () => DateTime(2026, 11, 6),
      );
      final container = _container(
        store,
        reportsRepository: _FlakyReportsRepository(reportsRepo),
      );
      await pumpApp(tester, container);

      await _openReportsHub(tester);
      await _openReportCard(tester, 'Monthly report');
      expect(
        find.text(
          "We couldn't load this report. Check your connection and try again.",
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('Opening balance'), findsOneWidget);
    });

    testWidgets('member report shows the fixed error text and recovers', (
      tester,
    ) async {
      final store = MockGroupStore();
      final reportsRepo = MockReportsRepository(
        latency: Duration.zero,
        store: store,
        currentUser: () => kDefaultTestAuthUser,
        now: () => DateTime(2026, 11, 6),
      );
      final container = _container(
        store,
        reportsRepository: _FlakyReportsRepository(reportsRepo),
      );
      await pumpApp(tester, container);

      await _openReportsHub(tester);
      await _openReportCard(tester, 'Member-wise report');
      expect(
        find.text(
          "We couldn't load this report. Check your connection and try again.",
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('Nirvan'), findsOneWidget);
    });

    testWidgets('annual report shows the fixed error text and recovers', (
      tester,
    ) async {
      final store = MockGroupStore();
      final reportsRepo = MockReportsRepository(
        latency: Duration.zero,
        store: store,
        currentUser: () => kDefaultTestAuthUser,
        now: () => DateTime(2026, 11, 6),
      );
      final container = _container(
        store,
        reportsRepository: _FlakyReportsRepository(reportsRepo),
      );
      await pumpApp(tester, container);

      await _openReportsHub(tester);
      await _openReportCard(tester, 'Annual savings');
      expect(
        find.text(
          "We couldn't load this report. Check your connection and try again.",
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('2026 summary'), findsOneWidget);
    });

    testWidgets('expense report shows the fixed error text and recovers', (
      tester,
    ) async {
      final store = MockGroupStore();
      final reportsRepo = MockReportsRepository(
        latency: Duration.zero,
        store: store,
        currentUser: () => kDefaultTestAuthUser,
        now: () => DateTime(2026, 11, 6),
      );
      final container = _container(
        store,
        reportsRepository: _FlakyReportsRepository(reportsRepo),
      );
      await pumpApp(tester, container);

      await _openReportsHub(tester);
      await _openReportCard(tester, 'Expense report');
      expect(
        find.text(
          "We couldn't load this report. Check your connection and try again.",
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('Group dinner'), findsOneWidget);
    });

    testWidgets('withdrawal report shows the fixed error text and recovers', (
      tester,
    ) async {
      final store = MockGroupStore();
      final reportsRepo = MockReportsRepository(
        latency: Duration.zero,
        store: store,
        currentUser: () => kDefaultTestAuthUser,
        now: () => DateTime(2026, 11, 6),
      );
      final container = _container(
        store,
        reportsRepository: _FlakyReportsRepository(reportsRepo),
      );
      await pumpApp(tester, container);

      await _openReportsHub(tester);
      await _openReportCard(tester, 'Withdrawal report');
      expect(
        find.text(
          "We couldn't load this report. Check your connection and try again.",
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('No withdrawals recorded'), findsOneWidget);
    });

    testWidgets(
      'reconciliation screen shows the fixed error text and recovers',
      (tester) async {
        final store = MockGroupStore();
        final reconciliationRepo = MockReconciliationRepository(
          latency: Duration.zero,
          store: store,
          currentUser: () => kDefaultTestAuthUser,
          now: () => DateTime(2026, 11, 6),
        );
        final container = _container(
          store,
          reconciliationRepository: _FlakyReconciliationRepository(
            reconciliationRepo,
          ),
        );
        await pumpApp(tester, container);

        await _openReportsHub(tester);
        await _openReportCard(tester, 'Bank reconciliation');
        expect(
          find.text(
            "We couldn't load this report. Check your connection and try again.",
          ),
          findsOneWidget,
        );
        await tester.tap(find.text('Try again'));
        await tester.pumpAndSettle();
        expect(find.text('No reconciliations yet'), findsOneWidget);
      },
    );
  });
}

class _CountingReconciliationRepository implements ReconciliationRepository {
  final ReconciliationRepository delegate;
  final VoidCallback onRecord;

  _CountingReconciliationRepository(this.delegate, {required this.onRecord});

  @override
  Future<List<Reconciliation>> getReconciliations({required String groupId}) =>
      delegate.getReconciliations(groupId: groupId);

  @override
  Future<Money> getRecordedBalance({
    required String groupId,
    required DateTime date,
  }) => delegate.getRecordedBalance(groupId: groupId, date: date);

  @override
  Future<Reconciliation> recordReconciliation({
    required String groupId,
    required DateTime statementDate,
    required Money bankBalance,
    String? note,
    String? idempotencyKey,
  }) async {
    onRecord();
    return delegate.recordReconciliation(
      groupId: groupId,
      statementDate: statementDate,
      bankBalance: bankBalance,
      note: note,
      idempotencyKey: idempotencyKey,
    );
  }
}

/// Reconciliation repository that throws a configured error on record.
/// Error codes for the throwing reconciliation fake.
enum _ThrowingCode { invalidInput, permissionDenied, unknown }

class _ThrowingReconciliationRepository implements ReconciliationRepository {
  final ReconciliationRepository delegate;
  final _ThrowingCode code;

  _ThrowingReconciliationRepository({
    required this.delegate,
    required this.code,
  });

  @override
  Future<List<Reconciliation>> getReconciliations({required String groupId}) =>
      delegate.getReconciliations(groupId: groupId);

  @override
  Future<Money> getRecordedBalance({
    required String groupId,
    required DateTime date,
  }) => delegate.getRecordedBalance(groupId: groupId, date: date);

  @override
  Future<Reconciliation> recordReconciliation({
    required String groupId,
    required DateTime statementDate,
    required Money bankBalance,
    String? note,
    String? idempotencyKey,
  }) async {
    switch (code) {
      case _ThrowingCode.invalidInput:
        throw const ReconciliationException(
          ReconciliationErrorCode.invalidInput,
        );
      case _ThrowingCode.permissionDenied:
        throw const PermissionDeniedException();
      case _ThrowingCode.unknown:
        throw Exception('network');
    }
  }
}
