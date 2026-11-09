import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/core/error/group_access_exception.dart';
import 'package:broke_travelers/core/error/permission_denied_exception.dart';
import 'package:broke_travelers/core/mock/mock_group_store.dart';
import 'package:broke_travelers/core/mock/mock_ledger_data.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_user.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_state.dart';
import 'package:broke_travelers/features/contributions/data/repositories/mock_contributions_repository.dart';
import 'package:broke_travelers/features/contributions/presentation/providers/contributions_providers.dart';
import 'package:broke_travelers/features/dashboard/data/repositories/mock_dashboard_repository.dart';
import 'package:broke_travelers/features/dashboard/presentation/providers/dashboard_providers.dart';
import 'package:broke_travelers/features/group/data/repositories/mock_invitations_repository.dart';
import 'package:broke_travelers/features/members/data/repositories/mock_members_repository.dart';
import 'package:broke_travelers/features/payments/data/repositories/mock_payments_repository.dart';
import 'package:broke_travelers/features/payments/domain/entities/rejection_reason.dart';
import 'package:broke_travelers/features/payments/domain/payment_review_exception.dart';
import 'package:broke_travelers/features/payments/presentation/providers/payments_providers.dart';
import 'package:broke_travelers/features/transactions/data/repositories/mock_transactions_repository.dart';
import 'package:broke_travelers/shared/enums/activity_kind.dart';
import 'package:broke_travelers/shared/enums/group_role.dart';
import 'package:broke_travelers/shared/enums/payment_method.dart';
import 'package:broke_travelers/shared/enums/payment_status.dart';
import 'package:broke_travelers/shared/models/money.dart';

import '../../helpers/test_app.dart';
import 'payment_test_support.dart';

const _owner = AuthUser(
  id: 'u-demo',
  name: 'Nirvan',
  email: 'nirvan@example.com',
  groupId: 'g1',
);
final _now = DateTime(2026, 11, 12, 10);

void _setHariUser(MockGroupStore store) {
  final hari = store.groups['g1']!.roster[3];
  store.groups['g1']!.roster[3] = MockRosterMember(
    id: hari.id,
    name: hari.name,
    roles: hari.roles,
    joinedAt: hari.joinedAt,
    expectedPaisa: hari.expectedPaisa,
    userId: 'u-hari',
    leftAt: hari.leftAt,
  );
}

void main() {
  group('MockPaymentsRepository payment review', () {
    late MockGroupStore store;
    late AuthUser? viewer;
    late DateTime clock;

    setUp(() {
      store = MockGroupStore();
      viewer = _owner;
      clock = _now;
    });

    MockPaymentsRepository repository() => MockPaymentsRepository(
      latency: Duration.zero,
      store: store,
      groups: store.groups,
      currentUser: () => viewer,
      now: () => clock,
    );

    Future<AuthUser> joinMember({
      required String id,
      required String name,
    }) async {
      final user = AuthUser(id: id, name: name, email: '$id@example.com');
      await MockInvitationsRepository(
        store: store,
        currentUser: () => user,
        now: () => clock,
        latency: Duration.zero,
      ).acceptInvitation(code: 'HIMA2345');
      return user.copyWith(groupId: 'g1');
    }

    Future<void> expectReviewCode(
      Future<Object?> Function() operation,
      PaymentReviewErrorCode code,
    ) async {
      await expectLater(
        operation,
        throwsA(
          isA<PaymentReviewException>().having(
            (error) => error.code,
            'code',
            code,
          ),
        ),
      );
    }

    test(
      'verifying seeded Hari payment updates balances, periods, activity, and audit',
      () async {
        _setHariUser(store);
        final repositoryInstance = repository();
        await repositoryInstance.verifyPayment(
          groupId: 'g1',
          submissionId: 'e14',
        );

        final entry = store.groups['g1']!.entries.singleWhere(
          (item) => item.id == 'e14',
        );
        expect(entry.status, PaymentStatus.verified);
        final dashboard = await MockDashboardRepository(
          latency: Duration.zero,
          groups: store.groups,
        ).getDashboardSummary(groupId: 'g1');
        expect(dashboard.verifiedBalance, Money.rupees(8000));
        expect(dashboard.pendingAmount, const Money.zero());
        expect(dashboard.verifiedThisPeriod, Money.rupees(2800));
        expect(dashboard.verifiedMemberCount, 4);
        expect(dashboard.totalMemberCount, 4);
        expect(
          dashboard.balanceHistory
              .singleWhere((point) => point.month == DateTime(2026, 11, 1))
              .verifiedBalanceAtMonthEnd,
          Money.rupees(8000),
        );

        final november = await MockContributionsRepository(
          latency: Duration.zero,
          groups: store.groups,
        ).getPeriod(groupId: 'g1', periodId: '2026-11');
        expect(november!.summary.verifiedReceived, Money.rupees(2800));
        expect(november.summary.aggregateStatus, PaymentStatus.verified);
        expect(
          november.obligations
              .singleWhere((item) => item.memberId == 'm4')
              .status,
          PaymentStatus.verified,
        );
        final periods = await MockContributionsRepository(
          latency: Duration.zero,
          groups: store.groups,
        ).getPeriods(groupId: 'g1');
        final verifiedReceived = periods.fold(
          const Money.zero(),
          (total, period) => total + period.verifiedReceived,
        );
        expect(
          verifiedReceived + Money.rupees(100) - Money.rupees(500),
          Money.rupees(8000),
        );
        final activity = await MockTransactionsRepository(
          latency: Duration.zero,
          store: store,
          groups: store.groups,
        ).getTransactions(groupId: 'g1');
        expect(
          activity.singleWhere((item) => item.id == 'e14').status,
          PaymentStatus.verified,
        );
        expect(store.submissions, hasLength(1));
        expect(store.submissions.single.memberId, 'm4');
        expect(store.submissions.single.method, PaymentMethod.cash);
        expect(store.submissions.single.reference, isNull);
        expect(store.submissions.single.submittedAt, DateTime(2026, 11, 4));
        expect(store.submissions.single.reviewedByUserId, _owner.id);
        expect(store.submissions.single.reviewedAt, _now);
        expect(store.auditLog.single.action, 'payment.verified');
        expect(store.auditLog.single.field, 'submission:e14');
        expect(store.auditLog.single.actorUserId, _owner.id);
        expect(store.auditLog.single.before, 'pendingVerification');
        expect(store.auditLog.single.after, 'verified');
      },
    );

    test(
      'rejecting records reason and allows a member with a user id to resubmit',
      () async {
        _setHariUser(store);
        await repository().rejectPayment(
          groupId: 'g1',
          submissionId: 'e14',
          reason: RejectionReason.wrongAmount,
          note: '  Received a different amount  ',
        );
        final hariEntry = store.groups['g1']!.entries.singleWhere(
          (entry) => entry.id == 'e14',
        );
        expect(hariEntry.status, PaymentStatus.rejected);
        final dashboard = await MockDashboardRepository(
          latency: Duration.zero,
          groups: store.groups,
        ).getDashboardSummary(groupId: 'g1');
        expect(dashboard.verifiedBalance, Money.rupees(7300));
        expect(dashboard.pendingAmount, const Money.zero());
        final november = await MockContributionsRepository(
          latency: Duration.zero,
          groups: store.groups,
        ).getPeriod(groupId: 'g1', periodId: '2026-11');
        expect(
          november!.obligations
              .singleWhere((item) => item.memberId == 'm4')
              .status,
          PaymentStatus.rejected,
        );
        expect(
          store.submissions.single.rejectionReason,
          MockRejectionReason.wrongAmount,
        );
        expect(
          store.submissions.single.rejectionNote,
          'Received a different amount',
        );
        expect(store.submissions.single.reviewedByUserId, _owner.id);
        expect(store.submissions.single.reviewedAt, _now);
        expect(store.auditLog.single.action, 'payment.rejected');
        expect(store.auditLog.single.before, 'pendingVerification');
        expect(store.auditLog.single.after, 'rejected');

        viewer = const AuthUser(
          id: 'u-hari',
          name: 'Hari',
          email: 'hari@example.com',
          groupId: 'g1',
        );
        final rejectedPayment = (await repository().getMyPayments(
          groupId: 'g1',
        )).singleWhere((payment) => payment.id == 'e14');
        expect(rejectedPayment.rejectionReason, RejectionReason.wrongAmount);
        expect(rejectedPayment.rejectionNote, 'Received a different amount');
        final resubmission = await repository().submitPayment(
          groupId: 'g1',
          periodId: '2026-11',
          method: PaymentMethod.cash,
        );
        expect(resubmission.status, PaymentStatus.pendingVerification);
        expect(
          (await MockDashboardRepository(
            latency: Duration.zero,
            groups: store.groups,
          ).getDashboardSummary(groupId: 'g1')).verifiedBalance,
          Money.rupees(7300),
        );
        expect(
          store.groups['g1']!.entries
              .singleWhere((entry) => entry.id == 'e14')
              .status,
          PaymentStatus.rejected,
        );
      },
    );

    test(
      'requires treasurer role even for the owner and for review-list reads',
      () async {
        final member = await joinMember(id: 'u-b', name: 'Member B');
        viewer = member;
        await expectLater(
          () => repository().getPendingReviews(groupId: 'g1'),
          throwsA(isA<PermissionDeniedException>()),
        );
        await expectLater(
          () => repository().verifyPayment(groupId: 'g1', submissionId: 'e14'),
          throwsA(isA<PermissionDeniedException>()),
        );
        await expectLater(
          () => repository().rejectPayment(
            groupId: 'g1',
            submissionId: 'e14',
            reason: RejectionReason.other,
          ),
          throwsA(isA<PermissionDeniedException>()),
        );

        final members = MockMembersRepository(
          latency: Duration.zero,
          groups: store.groups,
          store: store,
          currentUser: () => _owner,
          now: () => clock,
        );
        await members.setTreasurerRole(
          groupId: 'g1',
          memberId: 'm2',
          isTreasurer: true,
        );
        await members.setTreasurerRole(
          groupId: 'g1',
          memberId: 'm1',
          isTreasurer: false,
        );
        viewer = _owner;
        await expectLater(
          () => repository().verifyPayment(groupId: 'g1', submissionId: 'e14'),
          throwsA(isA<PermissionDeniedException>()),
        );
      },
    );

    test(
      'enforces separation of duties and permits an only treasurer to self-review',
      () async {
        final member = await joinMember(id: 'u-b', name: 'Member B');
        final group = store.groups['g1']!;
        final memberIndex = group.roster.indexWhere(
          (rosterMember) => rosterMember.userId == member.id,
        );
        final members = MockMembersRepository(
          latency: Duration.zero,
          groups: store.groups,
          store: store,
          currentUser: () => _owner,
          now: () => clock,
        );
        await members.setTreasurerRole(
          groupId: 'g1',
          memberId: group.roster[memberIndex].id,
          isTreasurer: true,
        );
        viewer = member;
        final ownPayment = await repository().submitPayment(
          groupId: 'g1',
          periodId: '2026-11',
          method: PaymentMethod.khalti,
          reference: 'KH-778899',
        );
        await expectReviewCode(
          () => repository().verifyPayment(
            groupId: 'g1',
            submissionId: ownPayment.id,
          ),
          PaymentReviewErrorCode.ownSubmission,
        );

        viewer = _owner;
        await repository().verifyPayment(
          groupId: 'g1',
          submissionId: ownPayment.id,
        );
        expect(
          store.groups['g1']!.entries
              .singleWhere((entry) => entry.id == ownPayment.id)
              .status,
          PaymentStatus.verified,
        );

        await members.setTreasurerRole(
          groupId: 'g1',
          memberId: group.roster[memberIndex].id,
          isTreasurer: false,
        );
        store.groups['g1']!.entries.add(
          MockLedgerEntry(
            id: 'self-pending',
            kind: ActivityKind.contribution,
            title: "Nirvan's contribution",
            occurredAt: DateTime(2026, 11, 10),
            magnitudePaisa: 70000,
            status: PaymentStatus.pendingVerification,
            memberId: 'm1',
            paymentMethod: PaymentMethod.cash,
            periodMonth: DateTime(2026, 11, 1),
          ),
        );
        await repository().verifyPayment(
          groupId: 'g1',
          submissionId: 'self-pending',
        );
        expect(store.auditLog.last.action, 'payment.verified.self');
        expect(store.auditLog.last.actorUserId, _owner.id);
      },
    );

    test(
      'reports already reviewed and foreign or unknown submission ids safely',
      () async {
        await expectReviewCode(
          () => repository().verifyPayment(
            groupId: 'g1',
            submissionId: 'missing',
          ),
          PaymentReviewErrorCode.notFound,
        );
        store.groups['g2'] = MockGroupData(
          id: 'g2',
          name: 'Other group',
          expectedPaisa: 70000,
          dueDay: 5,
          createdAt: DateTime(2026, 9, 1),
          roster: const [],
          entries: [
            MockLedgerEntry(
              id: 'foreign-pending',
              kind: ActivityKind.contribution,
              title: 'Foreign payment',
              occurredAt: DateTime(2026, 11, 4),
              magnitudePaisa: 70000,
              status: PaymentStatus.pendingVerification,
              memberId: 'foreign-member',
            ),
          ],
        );
        await expectReviewCode(
          () => repository().verifyPayment(
            groupId: 'g1',
            submissionId: 'foreign-pending',
          ),
          PaymentReviewErrorCode.notFound,
        );
        await repository().verifyPayment(groupId: 'g1', submissionId: 'e14');
        await expectReviewCode(
          () => repository().verifyPayment(groupId: 'g1', submissionId: 'e14'),
          PaymentReviewErrorCode.alreadyReviewed,
        );
        store.groups['g1']!.entries.add(
          MockLedgerEntry(
            id: 'rejected-pending',
            kind: ActivityKind.contribution,
            title: "Hari's contribution",
            occurredAt: DateTime(2026, 11, 10),
            magnitudePaisa: 70000,
            status: PaymentStatus.pendingVerification,
            memberId: 'm4',
            paymentMethod: PaymentMethod.cash,
            periodMonth: DateTime(2026, 11, 1),
          ),
        );
        await repository().rejectPayment(
          groupId: 'g1',
          submissionId: 'rejected-pending',
          reason: RejectionReason.other,
        );
        await expectReviewCode(
          () => repository().rejectPayment(
            groupId: 'g1',
            submissionId: 'rejected-pending',
            reason: RejectionReason.other,
          ),
          PaymentReviewErrorCode.alreadyReviewed,
        );
      },
    );

    test(
      'rejects invalid notes and enforces group membership before role',
      () async {
        await expectReviewCode(
          () => repository().rejectPayment(
            groupId: 'g1',
            submissionId: 'e14',
            reason: RejectionReason.other,
            note: 'n' * 201,
          ),
          PaymentReviewErrorCode.invalidInput,
        );

        viewer = const AuthUser(
          id: 'u-nonmember',
          name: 'Non-member',
          email: 'nonmember@example.com',
          groupId: 'g1',
        );
        await expectLater(
          () => repository().getPendingReviews(groupId: 'g1'),
          throwsA(isA<GroupAccessException>()),
        );
        store.groups['g1']!.roster.add(
          MockRosterMember(
            id: 'm-left',
            name: 'Former member',
            roles: const {GroupRole.treasurer},
            joinedAt: DateTime(2026, 9, 1),
            expectedPaisa: 70000,
            userId: 'u-left',
            leftAt: DateTime(2026, 11, 2),
          ),
        );
        viewer = const AuthUser(
          id: 'u-left',
          name: 'Former member',
          email: 'left@example.com',
          groupId: 'g1',
        );
        await expectLater(
          () => repository().verifyPayment(groupId: 'g1', submissionId: 'e14'),
          throwsA(isA<GroupAccessException>()),
        );
        viewer = null;
        await expectLater(
          () => repository().rejectPayment(
            groupId: 'g1',
            submissionId: 'e14',
            reason: RejectionReason.other,
          ),
          throwsA(isA<GroupAccessException>()),
        );
        final safeError = const PaymentReviewException(
          PaymentReviewErrorCode.notFound,
        ).toString();
        expect(safeError, 'notFound');
        expect(safeError, isNot(contains('foreign-pending')));
        expect(safeError, isNot(contains('u-nonmember')));
        expect(safeError, isNot(contains('KH-778899')));
      },
    );

    test(
      'lists pending reviews newest first with full roster names and own flags',
      () async {
        final member = await joinMember(id: 'u-b', name: 'Member B');
        final group = store.groups['g1']!;
        final hariIndex = group.roster.indexWhere(
          (rosterMember) => rosterMember.id == 'm4',
        );
        group.roster[hariIndex] = group.roster[hariIndex].copyWith(
          leftAt: DateTime(2026, 11, 10),
        );
        final memberIndex = group.roster.indexWhere(
          (rosterMember) => rosterMember.userId == member.id,
        );
        await MockMembersRepository(
          latency: Duration.zero,
          groups: store.groups,
          store: store,
          currentUser: () => _owner,
          now: () => clock,
        ).setTreasurerRole(
          groupId: 'g1',
          memberId: group.roster[memberIndex].id,
          isTreasurer: true,
        );
        clock = DateTime(2026, 11, 11);
        viewer = member;
        final submission = await repository().submitPayment(
          groupId: 'g1',
          periodId: '2026-11',
          method: PaymentMethod.khalti,
          reference: 'KH-778899',
        );

        final reviews = await repository().getPendingReviews(groupId: 'g1');
        expect(reviews, hasLength(2));
        expect(reviews.first.submissionId, submission.id);
        expect(reviews.first.memberName, 'Member B');
        expect(reviews.first.periodMonth, DateTime(2026, 11, 1));
        expect(reviews.first.amount, Money.rupees(700));
        expect(reviews.first.method, PaymentMethod.khalti);
        expect(reviews.first.reference, 'KH-778899');
        expect(reviews.first.submittedAt, clock);
        expect(reviews.first.isOwnSubmission, isTrue);
        expect(reviews.last.submissionId, 'e14');
        expect(reviews.last.memberName, 'Hari');
        expect(reviews.last.method, PaymentMethod.cash);
        expect(reviews.last.isOwnSubmission, isFalse);

        viewer = _owner;
        await repository().verifyPayment(
          groupId: 'g1',
          submissionId: submission.id,
        );
        await repository().verifyPayment(groupId: 'g1', submissionId: 'e14');
        expect(await repository().getPendingReviews(groupId: 'g1'), isEmpty);
      },
    );

    test(
      'review provider refreshes pending reviews and balance after verification',
      () async {
        final session = await createDemoPaymentSession();
        final container = ProviderContainer(
          overrides: [
            ...session.overrides(),
            ...testAuthOverrides(fixedState: const Authenticated(_owner)),
          ],
        );
        addTearDown(container.dispose);
        final pendingSubscription = container.listen(
          pendingReviewsProvider,
          (previous, next) {},
        );
        addTearDown(pendingSubscription.close);
        expect(
          await container.read(pendingReviewsProvider.future),
          hasLength(1),
        );

        await container
            .read(reviewPaymentControllerProvider.notifier)
            .verify('e14');

        expect(await container.read(pendingReviewsProvider.future), isEmpty);
        final november = await container.read(
          contributionPeriodProvider('2026-11').future,
        );
        expect(november!.summary.verifiedReceived, Money.rupees(2800));
        final dashboard = await container.read(dashboardSummaryProvider.future);
        expect(dashboard.verifiedBalance, Money.rupees(8000));
        expect(dashboard.pendingAmount, const Money.zero());
      },
    );

    test(
      'review leaves amount unchanged and conserves verified plus pending',
      () async {
        final before = await MockDashboardRepository(
          latency: Duration.zero,
          groups: store.groups,
        ).getDashboardSummary(groupId: 'g1');
        final beforeTotal = before.verifiedBalance + before.pendingAmount;
        await repository().verifyPayment(groupId: 'g1', submissionId: 'e14');
        final after = await MockDashboardRepository(
          latency: Duration.zero,
          groups: store.groups,
        ).getDashboardSummary(groupId: 'g1');
        expect(after.verifiedBalance + after.pendingAmount, beforeTotal);

        final member = await joinMember(
          id: 'u-balance',
          name: 'Balance Member',
        );
        viewer = member;
        final submission = await repository().submitPayment(
          groupId: 'g1',
          periodId: '2026-11',
          method: PaymentMethod.cash,
        );
        final afterSubmission = await MockDashboardRepository(
          latency: Duration.zero,
          groups: store.groups,
        ).getDashboardSummary(groupId: 'g1');
        expect(
          afterSubmission.verifiedBalance + afterSubmission.pendingAmount,
          beforeTotal + Money.rupees(700),
        );
        viewer = _owner;
        await repository().verifyPayment(
          groupId: 'g1',
          submissionId: submission.id,
        );
        final afterNewReview = await MockDashboardRepository(
          latency: Duration.zero,
          groups: store.groups,
        ).getDashboardSummary(groupId: 'g1');
        expect(
          afterNewReview.verifiedBalance + afterNewReview.pendingAmount,
          afterSubmission.verifiedBalance + afterSubmission.pendingAmount,
        );
        expect(
          store.groups['g1']!.entries
              .singleWhere((entry) => entry.id == 'e14')
              .magnitudePaisa,
          70000,
        );
        expect(
          const PaymentReviewException(
            PaymentReviewErrorCode.invalidInput,
          ).toString(),
          'invalidInput',
        );
      },
    );
  });
}
