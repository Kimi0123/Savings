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
import 'package:broke_travelers/features/payments/presentation/providers/payments_providers.dart';
import 'package:broke_travelers/features/profile/data/repositories/mock_profile_repository.dart';
import 'package:broke_travelers/features/profile/presentation/providers/profile_providers.dart';
import 'package:broke_travelers/features/transactions/data/repositories/mock_transactions_repository.dart';
import 'package:broke_travelers/features/transactions/presentation/providers/transactions_providers.dart';
import 'package:broke_travelers/shared/enums/activity_kind.dart';
import 'package:broke_travelers/shared/enums/payment_method.dart';
import 'package:broke_travelers/shared/enums/payment_status.dart';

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
  required String pending,
  String verified = 'NPR 7,300',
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
  expect(find.text('Pending verification: $pending'), findsOneWidget);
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

Future<void> _openSubmitPayment(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Submit payment'));
  await tester.tap(find.text('Submit payment'));
  await tester.pumpAndSettle();
  expect(find.text('Submit for verification'), findsOneWidget);
}

Future<void> _submitPayment(
  WidgetTester tester, {
  required PaymentMethod method,
  required String reference,
}) async {
  await tester.ensureVisible(find.text(method.label));
  await tester.tap(find.text(method.label));
  await tester.pumpAndSettle();
  await tester.enterText(
    find.byKey(const ValueKey('payment-reference')),
    reference,
  );
  final submitButton = find.text('Submit for verification');
  await tester.ensureVisible(submitButton);
  await tester.tap(submitButton);
  await tester.pumpAndSettle();
}

Future<AuthUser> _registerAndJoin(
  WidgetTester tester,
  ProviderContainer container, {
  required String name,
  required String email,
  required String invitationCode,
}) async {
  final auth = container.read(authControllerProvider.notifier);
  await auth.register(name: name, email: email, password: 'ValidPassword1');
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

Future<void> _expectMemberPending(
  WidgetTester tester,
  String memberName,
) async {
  await _expectMemberStatus(
    tester,
    memberName,
    PaymentStatus.pendingVerification.label,
  );
}

Future<void> _expectMemberStatus(
  WidgetTester tester,
  String memberName,
  String status,
) async {
  final memberNameFinder = find.text('$memberName (you)');
  expect(memberNameFinder, findsOneWidget);
  final memberColumn = find
      .ancestor(of: memberNameFinder, matching: find.byType(Column))
      .first;
  expect(
    find.descendant(of: memberColumn, matching: find.text(status)),
    findsOneWidget,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets(
    'members submit payments, duplicate references are method-scoped, and balances reconcile',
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
          clockProvider.overrideWithValue(() => DateTime(2026, 11, 8, 10)),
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
              now: () => DateTime(2026, 11, 8, 10),
            ),
          ),
          groupsRepositoryProvider.overrideWithValue(
            MockGroupsRepository(
              latency: Duration.zero,
              groups: store.groups,
              store: store,
              currentUser: user,
              now: () => DateTime(2026, 11, 8, 10),
            ),
          ),
          invitationsRepositoryProvider.overrideWithValue(
            MockInvitationsRepository(
              store: store,
              currentUser: () => user(),
              now: () => DateTime(2026, 11, 8, 10),
              latency: Duration.zero,
            ),
          ),
          paymentsRepositoryProvider.overrideWithValue(
            MockPaymentsRepository(
              latency: Duration.zero,
              store: store,
              currentUser: user,
              now: () => DateTime(2026, 11, 8, 10),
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
      await _expectHomeTotals(tester, pending: 'NPR 700');

      final auth = container.read(authControllerProvider.notifier);
      final memberB = await _registerAndJoin(
        tester,
        container,
        name: 'Member B',
        email: 'member-b@example.com',
        invitationCode: 'HIMA2345',
      );
      expect(memberB.id, isNot(owner.id));
      await _expectHomeTotals(tester, pending: 'NPR 700');
      await _openContributions(tester);
      expect(find.text('3 of 5 members verified'), findsOneWidget);
      expect(find.text('NPR 2,100 received of NPR 3,500'), findsOneWidget);
      await _openNovember(tester);
      await tester.ensureVisible(find.text('Member B (you)'));
      expect(find.text('Not submitted'), findsOneWidget);
      await _openSubmitPayment(tester);
      await _submitPayment(
        tester,
        method: PaymentMethod.khalti,
        reference: 'KH-778899',
      );
      expect(find.text('Payment submitted for verification'), findsOneWidget);
      await _expectMemberPending(tester, 'Member B');
      expect(
        find.text('Your payment is waiting for verification.'),
        findsOneWidget,
      );
      expect(find.text('Submit payment'), findsNothing);
      await _expectHomeTotals(tester, pending: 'NPR 1,400');

      await _selectTab(tester, 'Activity');
      final memberBActivity = find.text("Member B's contribution").first;
      await tester.ensureVisible(memberBActivity);
      await tester.tap(memberBActivity);
      await tester.pumpAndSettle();
      expect(find.text('Khalti'), findsOneWidget);
      expect(
        find.text(
          'Awaiting verification. Not included in the verified balance.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('NPR 700'), findsOneWidget);

      await _expectHomeTotals(tester, pending: 'NPR 1,400');
      await _openContributions(tester);
      await tester.tap(find.text('My payments'));
      await tester.pumpAndSettle();
      expect(find.text('My payments'), findsOneWidget);
      expect(find.text('Ref ••••8899'), findsOneWidget);
      expect(find.text('Khalti'), findsOneWidget);
      expect(find.text('Pending verification'), findsOneWidget);

      await _expectHomeTotals(tester, pending: 'NPR 1,400');
      await _openContributions(tester);
      await _openNovember(tester);
      expect(
        find.text('Your payment is waiting for verification.'),
        findsOneWidget,
      );
      expect(find.text('Submit payment'), findsNothing);

      await auth.signOut();
      await tester.pumpAndSettle();
      await auth.signIn(
        email: MockAuthData.demoUserEmail,
        password: MockAuthData.demoUserPassword,
      );
      await tester.pumpAndSettle();
      await _openContributions(tester);
      await tester.tap(find.text('Verify payments'));
      await tester.pumpAndSettle();
      final memberBCard = find
          .ancestor(of: find.text('Member B'), matching: find.byType(Card))
          .first;
      final rejectMemberB = find.descendant(
        of: memberBCard,
        matching: find.text('Reject'),
      );
      await tester.ensureVisible(rejectMemberB);
      await tester.tap(rejectMemberB);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reference not found'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Note (optional)'),
        'No matching transfer',
      );
      final confirmReject = find.widgetWithText(FilledButton, 'Reject').last;
      await tester.ensureVisible(confirmReject);
      await tester.tap(confirmReject);
      await tester.pumpAndSettle();
      expect(find.text('Payment rejected'), findsOneWidget);

      await auth.signOut();
      await tester.pumpAndSettle();
      await auth.signIn(
        email: 'member-b@example.com',
        password: 'ValidPassword1',
      );
      await tester.pumpAndSettle();
      await _expectHomeTotals(tester, pending: 'NPR 700');
      await _openContributions(tester);
      await tester.tap(find.text('My payments'));
      await tester.pumpAndSettle();
      expect(find.text('Rejected: Reference not found'), findsOneWidget);
      expect(find.text('No matching transfer'), findsOneWidget);

      await _expectHomeTotals(tester, pending: 'NPR 700');
      await _openContributions(tester);
      await _openNovember(tester);
      expect(
        find.text('Your last payment was rejected. You can submit again.'),
        findsOneWidget,
      );
      expect(find.text('Submit payment'), findsOneWidget);
      await _openSubmitPayment(tester);
      const resubmissionReference = 'KH-778899-RESUBMIT';
      await _submitPayment(
        tester,
        method: PaymentMethod.khalti,
        reference: resubmissionReference,
      );
      expect(find.text('Payment submitted for verification'), findsOneWidget);
      await _expectMemberPending(tester, 'Member B');
      await _expectHomeTotals(tester, pending: 'NPR 1,400');

      await auth.signOut();
      await tester.pumpAndSettle();
      await auth.signIn(
        email: MockAuthData.demoUserEmail,
        password: MockAuthData.demoUserPassword,
      );
      await tester.pumpAndSettle();
      final invitation = await container
          .read(invitationsRepositoryProvider)
          .createInvitation(groupId: 'g1');
      await _expectHomeTotals(tester, pending: 'NPR 1,400');

      await auth.signOut();
      await tester.pumpAndSettle();
      final memberC = await _registerAndJoin(
        tester,
        container,
        name: 'Member C',
        email: 'member-c@example.com',
        invitationCode: invitation.code,
      );
      expect(memberC.id, isNot(memberB.id));
      await _expectHomeTotals(tester, pending: 'NPR 1,400');
      await _openContributions(tester);
      expect(find.text('3 of 6 members verified'), findsOneWidget);
      expect(find.text('NPR 2,100 received of NPR 4,200'), findsOneWidget);
      await _openNovember(tester);
      await tester.ensureVisible(find.text('Member C (you)'));
      expect(find.text('Not submitted'), findsOneWidget);
      await _openSubmitPayment(tester);
      await tester.ensureVisible(find.text('Khalti'));
      await tester.tap(find.text('Khalti'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('payment-reference')),
        'kh 778899 resubmit',
      );
      final submitButton = find.text('Submit for verification');
      await tester.ensureVisible(submitButton);
      await tester.tap(submitButton);
      await tester.pumpAndSettle();
      expect(
        find.text('This reference has already been used for another payment.'),
        findsOneWidget,
      );
      await _expectHomeTotals(tester, pending: 'NPR 1,400');

      await _openContributions(tester);
      await _openNovember(tester);
      await _openSubmitPayment(tester);
      await _submitPayment(
        tester,
        method: PaymentMethod.esewa,
        reference: 'kh 778899 resubmit',
      );
      expect(find.text('Payment submitted for verification'), findsOneWidget);
      await _expectMemberPending(tester, 'Member C');
      await _expectHomeTotals(tester, pending: 'NPR 2,100');

      await auth.signOut();
      await tester.pumpAndSettle();
      await auth.signIn(
        email: MockAuthData.demoUserEmail,
        password: MockAuthData.demoUserPassword,
      );
      await tester.pumpAndSettle();
      await _expectHomeTotals(tester, pending: 'NPR 2,100');
      await _openContributions(tester);
      expect(find.text('3 of 6 members verified'), findsOneWidget);
      expect(find.text('NPR 2,100 received of NPR 4,200'), findsOneWidget);
      await _openNovember(tester);
      for (final name in [
        'Nirvan (you)',
        'Sita',
        'Ram',
        'Hari',
        'Member B',
        'Member C',
      ]) {
        await tester.ensureVisible(find.text(name));
        expect(find.text(name), findsOneWidget);
      }
      // Three individual submissions (Hari, B, and C) plus the aggregate chip.
      expect(find.text('Pending verification'), findsNWidgets(4));
      expect(find.text('Expected total'), findsOneWidget);
      expect(find.text('NPR 4,200'), findsOneWidget);
      expect(find.text('Verified received'), findsOneWidget);
      expect(find.text('NPR 2,100'), findsWidgets);

      final group = store.groups['g1']!;
      final periods = await MockContributionsRepository(
        latency: Duration.zero,
        groups: store.groups,
        currentUserId: () => owner.id,
      ).getPeriods(groupId: 'g1');
      final periodVerifiedPaisa = periods.fold(
        0,
        (total, period) => total + period.verifiedReceived.paisa,
      );
      final verifiedInterestPaisa = group.entries
          .where(
            (entry) =>
                entry.kind == ActivityKind.interest &&
                entry.status == PaymentStatus.verified,
          )
          .fold(0, (total, entry) => total + entry.magnitudePaisa);
      final verifiedExpensePaisa = group.entries
          .where(
            (entry) =>
                entry.kind == ActivityKind.expense &&
                entry.status == PaymentStatus.verified,
          )
          .fold(0, (total, entry) => total + entry.magnitudePaisa);
      final reconciledPaisa =
          periodVerifiedPaisa + verifiedInterestPaisa - verifiedExpensePaisa;
      final dashboard = await MockDashboardRepository(
        latency: Duration.zero,
        groups: store.groups,
        currentUserId: () => owner.id,
      ).getDashboardSummary(groupId: 'g1');
      expect(periodVerifiedPaisa, 770000);
      expect(verifiedInterestPaisa, 10000);
      expect(verifiedExpensePaisa, 50000);
      expect(reconciledPaisa, dashboard.verifiedBalance.paisa);
      expect(dashboard.verifiedBalance.paisa, 730000);

      final memberBMemberId = group.activeRoster
          .singleWhere((member) => member.userId == memberB.id)
          .id;
      final memberBResubmission = store.submissions.singleWhere(
        (submission) =>
            submission.memberId == memberBMemberId &&
            submission.reference == resubmissionReference,
      );
      await container
          .read(paymentsRepositoryProvider)
          .verifyPayment(
            groupId: 'g1',
            submissionId: memberBResubmission.ledgerEntryId,
          );

      await auth.signOut();
      await tester.pumpAndSettle();
      await auth.signIn(
        email: 'member-b@example.com',
        password: 'ValidPassword1',
      );
      await tester.pumpAndSettle();
      await _expectHomeTotals(
        tester,
        pending: 'NPR 1,400',
        verified: 'NPR 8,000',
      );
      await _openContributions(tester);
      await _openNovember(tester);
      await tester.ensureVisible(find.text('Member B (you)'));
      await _expectMemberStatus(
        tester,
        'Member B',
        PaymentStatus.verified.label,
      );
      expect(find.text('Submit payment'), findsNothing);

      await _selectTab(tester, 'Activity');
      await tester.tap(find.byTooltip('Filter by status: Verified'));
      await tester.pumpAndSettle();
      final verifiedMemberBActivity = find
          .text("Member B's contribution")
          .first;
      await tester.ensureVisible(verifiedMemberBActivity);
      await tester.tap(verifiedMemberBActivity);
      await tester.pumpAndSettle();
      expect(find.text(PaymentStatus.verified.label), findsOneWidget);
      expect(find.text("Member B's contribution"), findsOneWidget);

      await _expectHomeTotals(
        tester,
        pending: 'NPR 1,400',
        verified: 'NPR 8,000',
      );
      await _openContributions(tester);
      await tester.tap(find.text('My payments'));
      await tester.pumpAndSettle();
      expect(find.text(PaymentStatus.verified.label), findsOneWidget);
      expect(find.text('Rejected: Reference not found'), findsOneWidget);
    },
  );
}
