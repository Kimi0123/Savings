import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:broke_travelers/app/app.dart';
import 'package:broke_travelers/core/mock/mock_auth_data.dart';
import 'package:broke_travelers/core/mock/mock_group_store.dart';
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
import 'package:broke_travelers/features/group/presentation/providers/invitations_providers.dart';
import 'package:broke_travelers/features/members/data/repositories/mock_members_repository.dart';
import 'package:broke_travelers/features/members/presentation/providers/members_providers.dart';
import 'package:broke_travelers/features/notifications/data/repositories/mock_updates_repository.dart';
import 'package:broke_travelers/features/notifications/presentation/providers/updates_providers.dart';
import 'package:broke_travelers/features/payments/data/repositories/mock_payments_repository.dart';
import 'package:broke_travelers/features/payments/domain/entities/rejection_reason.dart';
import 'package:broke_travelers/features/payments/presentation/providers/payments_providers.dart';
import 'package:broke_travelers/features/profile/data/repositories/mock_profile_repository.dart';
import 'package:broke_travelers/features/profile/presentation/providers/profile_providers.dart';
import 'package:broke_travelers/features/transactions/data/repositories/mock_transactions_repository.dart';
import 'package:broke_travelers/features/transactions/presentation/providers/transactions_providers.dart';
import 'package:broke_travelers/shared/enums/activity_kind.dart';
import 'package:broke_travelers/shared/enums/payment_method.dart';
import 'package:broke_travelers/shared/enums/payment_status.dart';
import 'package:broke_travelers/shared/models/money.dart';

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

Future<void> _expectHomeTotals(
  WidgetTester tester, {
  required String verified,
  required String pending,
}) async {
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
  expect(find.text(verified), findsOneWidget);
  if (pending == 'NPR 0') {
    expect(find.text('No pending payments'), findsOneWidget);
  } else {
    expect(find.text('Pending verification: $pending'), findsOneWidget);
  }
}

Future<void> _openContributions(WidgetTester tester) async {
  await tester.scrollUntilVisible(
    find.text('November 2026 contributions'),
    250,
  );
  await tester.tap(find.text('November 2026 contributions'));
  await tester.pumpAndSettle();
  expect(find.text('Contributions'), findsOneWidget);
}

Future<void> _openNovember(WidgetTester tester) async {
  await tester.ensureVisible(find.text('November 2026'));
  await tester.tap(find.text('November 2026'));
  await tester.pumpAndSettle();
  expect(find.text('Member obligations'), findsOneWidget);
}

Future<AuthUser> _registerAndJoin(
  WidgetTester tester,
  ProviderContainer container, {
  required String name,
  required String email,
  required String invitationCode,
}) async {
  await container
      .read(authControllerProvider.notifier)
      .register(name: name, email: email, password: 'ValidPassword1');
  await tester.pumpAndSettle();
  expect(find.text('Set up your group'), findsWidgets);
  await tester.tap(find.text('Join with an invitation code'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextFormField).first, invitationCode);
  await tester.tap(find.text('Join group'));
  await tester.pumpAndSettle();
  expect(container.read(authControllerProvider), isA<Authenticated>());
  final user = _currentUser(container)!;
  expect(user.groupId, 'g1');
  return user;
}

Future<void> _submitPayment(
  WidgetTester tester, {
  required String reference,
}) async {
  await tester.ensureVisible(find.text('Submit payment'));
  await tester.tap(find.text('Submit payment'));
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text(PaymentMethod.khalti.label));
  await tester.tap(find.text(PaymentMethod.khalti.label));
  await tester.pumpAndSettle();
  await tester.enterText(
    find.byKey(const ValueKey('payment-reference')),
    reference,
  );
  await tester.ensureVisible(find.text('Submit for verification'));
  await tester.tap(find.text('Submit for verification'));
  await tester.pumpAndSettle();
  expect(find.text('Payment submitted for verification'), findsOneWidget);
}

Finder _reviewCard(WidgetTester tester, String memberName) =>
    find.ancestor(of: find.text(memberName), matching: find.byType(Card)).first;

Future<void> _verifyPayment(
  WidgetTester tester,
  String memberName, {
  String expectedMessage = 'Payment verified',
}) async {
  final button = find.descendant(
    of: _reviewCard(tester, memberName),
    matching: find.widgetWithText(FilledButton, 'Verify'),
  );
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
  expect(find.text('Verify this payment?'), findsOneWidget);
  await tester.tap(find.widgetWithText(FilledButton, 'Verify').last);
  await tester.pumpAndSettle();
  expect(find.text(expectedMessage), findsOneWidget);
}

Future<void> _rejectPayment(
  WidgetTester tester, {
  required String memberName,
  required String note,
}) async {
  final button = find.descendant(
    of: _reviewCard(tester, memberName),
    matching: find.widgetWithText(OutlinedButton, 'Reject'),
  );
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
  await tester.tap(find.text(RejectionReason.referenceNotFound.label));
  await tester.pumpAndSettle();
  await tester.enterText(
    find.widgetWithText(TextField, 'Note (optional)'),
    note,
  );
  final confirm = find.widgetWithText(FilledButton, 'Reject').last;
  await tester.ensureVisible(confirm);
  await tester.tap(confirm);
  await tester.pumpAndSettle();
  expect(find.text('Payment rejected'), findsOneWidget);
}

Future<void> _signOutAndSignIn(
  WidgetTester tester,
  ProviderContainer container, {
  required String email,
  required String password,
}) async {
  final auth = container.read(authControllerProvider.notifier);
  await auth.signOut();
  await tester.pumpAndSettle();
  await auth.signIn(email: email, password: password);
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets(
    'payment verification covers rejection, approvals, and treasurer separation',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final store = MockGroupStore();
      const owner = AuthUser(
        id: MockAuthData.demoUserId,
        name: MockAuthData.demoUserName,
        email: MockAuthData.demoUserEmail,
        groupId: MockAuthData.demoUserGroupId,
      );
      final authRepository = MockAuthRepository(
        latency: Duration.zero,
        store: store,
        restoredUser: owner,
      );
      late ProviderContainer container;
      AuthUser? user() => _currentUser(container);

      container = ProviderContainer(
        overrides: [
          mockGroupStoreProvider.overrideWithValue(store),
          authRepositoryProvider.overrideWithValue(authRepository),
          clockProvider.overrideWithValue(() => DateTime(2026, 11, 9, 10)),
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
              now: () => DateTime(2026, 11, 9, 10),
            ),
          ),
          groupsRepositoryProvider.overrideWithValue(
            MockGroupsRepository(
              latency: Duration.zero,
              groups: store.groups,
              store: store,
              currentUser: user,
              now: () => DateTime(2026, 11, 9, 10),
            ),
          ),
          invitationsRepositoryProvider.overrideWithValue(
            MockInvitationsRepository(
              store: store,
              currentUser: user,
              now: () => DateTime(2026, 11, 9, 10),
              latency: Duration.zero,
            ),
          ),
          paymentsRepositoryProvider.overrideWithValue(
            MockPaymentsRepository(
              latency: Duration.zero,
              store: store,
              currentUser: user,
              now: () => DateTime(2026, 11, 9, 10),
            ),
          ),
          transactionsRepositoryProvider.overrideWithValue(
            MockTransactionsRepository(
              latency: Duration.zero,
              store: store,
              groups: store.groups,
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
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(_app(container));
      await tester.pumpAndSettle();
      await _expectHomeTotals(
        tester,
        verified: 'NPR 7,300',
        pending: 'NPR 700',
      );

      final memberB = await _registerAndJoin(
        tester,
        container,
        name: 'Member B',
        email: 'member-b@example.com',
        invitationCode: 'HIMA2345',
      );
      await _expectHomeTotals(
        tester,
        verified: 'NPR 7,300',
        pending: 'NPR 700',
      );
      await _openContributions(tester);
      expect(find.text('Verify payments'), findsNothing);
      await _openNovember(tester);
      await _submitPayment(tester, reference: 'KH-778899');
      await _expectHomeTotals(
        tester,
        verified: 'NPR 7,300',
        pending: 'NPR 1,400',
      );
      await _openContributions(tester);
      expect(find.text('Verify payments'), findsNothing);

      await _signOutAndSignIn(
        tester,
        container,
        email: MockAuthData.demoUserEmail,
        password: MockAuthData.demoUserPassword,
      );
      await _expectHomeTotals(
        tester,
        verified: 'NPR 7,300',
        pending: 'NPR 1,400',
      );
      await _openContributions(tester);
      expect(find.text('2 waiting'), findsOneWidget);
      await tester.tap(find.text('Verify payments'));
      await tester.pumpAndSettle();
      expect(find.text('Hari'), findsOneWidget);
      expect(find.text('Member B'), findsOneWidget);
      expect(find.text('KH-778899'), findsOneWidget);
      await _rejectPayment(
        tester,
        memberName: 'Member B',
        note: 'No matching transfer',
      );
      expect(find.text('Hari'), findsOneWidget);
      expect(find.text('Member B'), findsNothing);
      await _expectHomeTotals(
        tester,
        verified: 'NPR 7,300',
        pending: 'NPR 700',
      );
      expect(
        store.auditLog
            .where((entry) => entry.action.startsWith('payment.'))
            .map((entry) => entry.action)
            .toList(),
        ['payment.submitted', 'payment.rejected'],
      );

      await _signOutAndSignIn(
        tester,
        container,
        email: 'member-b@example.com',
        password: 'ValidPassword1',
      );
      await _expectHomeTotals(
        tester,
        verified: 'NPR 7,300',
        pending: 'NPR 700',
      );
      await _openContributions(tester);
      await tester.tap(find.text('My payments'));
      await tester.pumpAndSettle();
      expect(find.text('Rejected: Reference not found'), findsOneWidget);
      expect(find.text('No matching transfer'), findsOneWidget);
      expect(await tester.binding.handlePopRoute(), isTrue);
      await tester.pumpAndSettle();
      expect(find.text('Your contributions'), findsOneWidget);
      await _openNovember(tester);
      expect(
        find.text('Your last payment was rejected. You can submit again.'),
        findsOneWidget,
      );
      expect(find.text('Submit payment'), findsOneWidget);
      await _submitPayment(tester, reference: 'KH-778900');
      await _expectHomeTotals(
        tester,
        verified: 'NPR 7,300',
        pending: 'NPR 1,400',
      );
      expect(
        store.auditLog
            .where((entry) => entry.action.startsWith('payment.'))
            .map((entry) => entry.action)
            .toList(),
        ['payment.submitted', 'payment.rejected', 'payment.submitted'],
      );

      await _signOutAndSignIn(
        tester,
        container,
        email: MockAuthData.demoUserEmail,
        password: MockAuthData.demoUserPassword,
      );
      await _expectHomeTotals(
        tester,
        verified: 'NPR 7,300',
        pending: 'NPR 1,400',
      );
      await _openContributions(tester);
      await tester.tap(find.text('Verify payments'));
      await tester.pumpAndSettle();
      await _verifyPayment(tester, 'Hari');
      await _expectHomeTotals(
        tester,
        verified: 'NPR 8,000',
        pending: 'NPR 700',
      );
      await _openContributions(tester);
      await tester.tap(find.text('Verify payments'));
      await tester.pumpAndSettle();
      await _verifyPayment(tester, 'Member B');
      await _expectHomeTotals(tester, verified: 'NPR 8,700', pending: 'NPR 0');
      await _openContributions(tester);
      expect(find.text('5 of 5 members verified'), findsOneWidget);
      expect(find.text('NPR 3,500 received of NPR 3,500'), findsOneWidget);

      final dashboard = await container
          .read(dashboardRepositoryProvider)
          .getDashboardSummary(groupId: 'g1');
      expect(dashboard.verifiedBalance, Money.rupees(8700));
      expect(dashboard.pendingAmount, const Money.zero());
      expect(dashboard.verifiedThisPeriod, Money.rupees(3500));
      expect(dashboard.verifiedMemberCount, 5);
      expect(dashboard.totalMemberCount, 5);
      expect(
        dashboard.balanceHistory
            .singleWhere((point) => point.month == DateTime(2026, 11, 1))
            .verifiedBalanceAtMonthEnd,
        Money.rupees(8700),
      );
      final periods = await container
          .read(contributionsRepositoryProvider)
          .getPeriods(groupId: 'g1');
      expect(
        periods
            .singleWhere((period) => period.month == DateTime(2026, 9, 1))
            .verifiedReceived,
        Money.rupees(2800),
      );
      expect(
        periods
            .singleWhere((period) => period.month == DateTime(2026, 10, 1))
            .verifiedReceived,
        Money.rupees(2800),
      );
      expect(
        periods
            .singleWhere((period) => period.month == DateTime(2026, 11, 1))
            .verifiedReceived,
        Money.rupees(3500),
      );
      expect(
        periods.fold(
              const Money.zero(),
              (total, period) => total + period.verifiedReceived,
            ) +
            Money.rupees(100) -
            Money.rupees(500),
        Money.rupees(8700),
      );
      expect(
        store.auditLog
            .where((entry) => entry.action.startsWith('payment.'))
            .map((entry) => entry.action)
            .toList(),
        [
          'payment.submitted',
          'payment.rejected',
          'payment.submitted',
          'payment.verified',
          'payment.verified',
        ],
      );

      final bRosterMember = store.groups['g1']!.activeRoster.firstWhere(
        (member) => member.userId == memberB.id,
      );
      final ownerMembers = container.read(membersRepositoryProvider);
      await ownerMembers.setTreasurerRole(
        groupId: 'g1',
        memberId: bRosterMember.id,
        isTreasurer: true,
      );
      final invitation = await container
          .read(invitationsRepositoryProvider)
          .createInvitation(groupId: 'g1');
      await _signOutAndSignIn(
        tester,
        container,
        email: 'member-b@example.com',
        password: 'ValidPassword1',
      );
      await _expectHomeTotals(tester, verified: 'NPR 8,700', pending: 'NPR 0');
      await _openContributions(tester);
      await tester.tap(find.text('Verify payments'));
      await tester.pumpAndSettle();
      expect(find.text('Nothing to verify'), findsOneWidget);

      await container.read(authControllerProvider.notifier).signOut();
      await tester.pumpAndSettle();
      final memberC = await _registerAndJoin(
        tester,
        container,
        name: 'Member C',
        email: 'member-c@example.com',
        invitationCode: invitation.code,
      );
      expect(memberC.id, isNot(memberB.id));
      await _expectHomeTotals(tester, verified: 'NPR 8,700', pending: 'NPR 0');
      await _openContributions(tester);
      await _openNovember(tester);
      await _submitPayment(tester, reference: 'kh 778899');
      await _expectHomeTotals(
        tester,
        verified: 'NPR 8,700',
        pending: 'NPR 700',
      );
      await _signOutAndSignIn(
        tester,
        container,
        email: 'member-b@example.com',
        password: 'ValidPassword1',
      );
      await _expectHomeTotals(
        tester,
        verified: 'NPR 8,700',
        pending: 'NPR 700',
      );
      await _openContributions(tester);
      await tester.tap(find.text('Verify payments'));
      await tester.pumpAndSettle();
      await _verifyPayment(tester, 'Member C');
      await _expectHomeTotals(tester, verified: 'NPR 9,400', pending: 'NPR 0');
      expect(
        store.auditLog
            .where((entry) => entry.action.startsWith('payment.'))
            .map((entry) => entry.action)
            .toList(),
        [
          'payment.submitted',
          'payment.rejected',
          'payment.submitted',
          'payment.verified',
          'payment.verified',
          'payment.submitted',
          'payment.verified',
        ],
      );

      store.groups['g1']!.entries.add(
        MockLedgerEntry(
          id: 'e-own-b-pending',
          kind: ActivityKind.contribution,
          title: "Member B's contribution",
          occurredAt: DateTime(2026, 11, 9, 10),
          magnitudePaisa: 70000,
          status: PaymentStatus.pendingVerification,
          memberId: bRosterMember.id,
          paymentMethod: PaymentMethod.khalti,
          periodMonth: DateTime(2026, 11, 1),
        ),
      );
      container.invalidate(pendingReviewsProvider);
      container.invalidate(dashboardSummaryProvider);
      await _expectHomeTotals(
        tester,
        verified: 'NPR 9,400',
        pending: 'NPR 700',
      );
      await _openContributions(tester);
      await tester.tap(find.text('Verify payments'));
      await tester.pumpAndSettle();
      await _verifyPayment(
        tester,
        'Member B',
        expectedMessage: 'Another treasurer must review your own payment.',
      );
      expect(
        find.text('Another treasurer must review your own payment.'),
        findsOneWidget,
      );
      await _expectHomeTotals(
        tester,
        verified: 'NPR 9,400',
        pending: 'NPR 700',
      );

      await _signOutAndSignIn(
        tester,
        container,
        email: MockAuthData.demoUserEmail,
        password: MockAuthData.demoUserPassword,
      );
      await _expectHomeTotals(
        tester,
        verified: 'NPR 9,400',
        pending: 'NPR 700',
      );
      await _openContributions(tester);
      await tester.tap(find.text('Verify payments'));
      await tester.pumpAndSettle();
      await _verifyPayment(tester, 'Member B');
      await _expectHomeTotals(tester, verified: 'NPR 10,100', pending: 'NPR 0');
      expect(
        store.auditLog
            .where((entry) => entry.action.startsWith('payment.'))
            .map((entry) => entry.action)
            .toList(),
        [
          'payment.submitted',
          'payment.rejected',
          'payment.submitted',
          'payment.verified',
          'payment.verified',
          'payment.submitted',
          'payment.verified',
          'payment.verified',
        ],
      );
    },
  );
}
