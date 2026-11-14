import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/core/error/group_access_exception.dart';
import 'package:broke_travelers/core/mock/mock_group_store.dart';
import 'package:broke_travelers/core/mock/mock_ledger_data.dart';
import 'package:broke_travelers/core/mock/obligation_status.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_user.dart';
import 'package:broke_travelers/features/contributions/data/repositories/mock_contributions_repository.dart';
import 'package:broke_travelers/features/dashboard/data/repositories/mock_dashboard_repository.dart';
import 'package:broke_travelers/features/group/data/repositories/mock_invitations_repository.dart';
import 'package:broke_travelers/features/payments/data/repositories/mock_payments_repository.dart';
import 'package:broke_travelers/features/payments/domain/payment_submission_exception.dart';
import 'package:broke_travelers/features/transactions/data/repositories/mock_transactions_repository.dart';
import 'package:broke_travelers/shared/enums/group_role.dart';
import 'package:broke_travelers/shared/enums/payment_method.dart';
import 'package:broke_travelers/shared/enums/payment_status.dart';
import 'package:broke_travelers/shared/models/money.dart';

const _demo = AuthUser(
  id: 'u-demo',
  name: 'Nirvan',
  email: 'nirvan@example.com',
  groupId: 'g1',
);
final _clockNow = DateTime(2026, 11, 8, 10);

void _addMember(
  MockGroupStore store, {
  required String id,
  required String userId,
  required String name,
  DateTime? joinedAt,
  DateTime? leftAt,
}) {
  store.groups['g1']!.roster.add(
    MockRosterMember(
      id: id,
      name: name,
      roles: const {GroupRole.member},
      joinedAt: joinedAt ?? DateTime(2026, 9, 1),
      expectedPaisa: 70000,
      userId: userId,
      leftAt: leftAt,
    ),
  );
}

Future<AuthUser> _joinMember(
  MockGroupStore store, {
  required String id,
  required String name,
}) async {
  final user = AuthUser(id: id, name: name, email: '$id@example.com');
  await MockInvitationsRepository(
    store: store,
    currentUser: () => user,
    now: () => _clockNow,
    latency: Duration.zero,
  ).acceptInvitation(code: 'HIMA2345');
  return user.copyWith(groupId: 'g1');
}

MockGroupData _groupWithMember({
  String id = 'g2',
  required String userId,
  String name = 'Other Group',
  int expectedPaisa = 90000,
}) => MockGroupData(
  id: id,
  name: name,
  expectedPaisa: expectedPaisa,
  dueDay: 15,
  createdAt: DateTime(2026, 9, 1),
  roster: [
    MockRosterMember(
      id: '$id-member',
      name: 'Other Member',
      roles: const {GroupRole.owner, GroupRole.treasurer},
      joinedAt: DateTime(2026, 9, 1),
      expectedPaisa: expectedPaisa,
      userId: userId,
    ),
  ],
  entries: const [],
);

void main() {
  group('MockPaymentsRepository', () {
    late MockGroupStore store;
    late AuthUser? viewer;

    setUp(() {
      store = MockGroupStore();
      viewer = _demo;
    });

    MockPaymentsRepository repository() => MockPaymentsRepository(
      latency: Duration.zero,
      store: store,
      groups: store.groups,
      currentUser: () => viewer,
      now: () => _clockNow,
    );

    Future<void> expectSubmissionCode(
      Future<Object?> Function() operation,
      PaymentSubmissionErrorCode code,
    ) async {
      await expectLater(
        operation,
        throwsA(
          isA<PaymentSubmissionException>().having(
            (error) => error.code,
            'code',
            code,
          ),
        ),
      );
    }

    test(
      'new member submission is pending and updates ledger-backed views and audit',
      () async {
        final member = await _joinMember(store, id: 'u-b', name: 'Member B');
        viewer = member;
        final payment = await repository().submitPayment(
          groupId: 'g1',
          periodId: '2026-11',
          method: PaymentMethod.esewa,
          reference: 'ESW123456',
        );

        expect(payment.amount, Money.rupees(700));
        expect(payment.status, PaymentStatus.pendingVerification);
        expect(payment.periodMonth, DateTime(2026, 11, 1));
        expect(payment.reference, 'ESW123456');
        expect(
          store.groups['g1']!.entries.last.paymentMethod,
          PaymentMethod.esewa,
        );

        final dashboard = await MockDashboardRepository(
          latency: Duration.zero,
          groups: store.groups,
        ).getDashboardSummary(groupId: 'g1');
        expect(dashboard.pendingAmount, Money.rupees(1400));
        expect(dashboard.verifiedBalance, Money.rupees(7300));
        final november = await MockContributionsRepository(
          latency: Duration.zero,
          groups: store.groups,
          currentUserId: () => member.id,
        ).getPeriod(groupId: 'g1', periodId: '2026-11');
        expect(
          november!.obligations
              .singleWhere((item) => item.isCurrentUser)
              .status,
          PaymentStatus.pendingVerification,
        );
        final activity = await MockTransactionsRepository(
          latency: Duration.zero,
          store: store,
          groups: store.groups,
        ).getTransactions(groupId: 'g1');
        expect(activity.first.id, payment.id);
        expect(activity.first.status, PaymentStatus.pendingVerification);
        expect(store.auditLog, hasLength(1));
        expect(store.auditLog.single.action, 'payment.submitted');
        expect(store.auditLog.single.actorUserId, member.id);
        expect(store.auditLog.single.field, 'period:2026-11');
      },
    );

    test('period validation precedes obligation validation', () async {
      final member = await _joinMember(store, id: 'u-b', name: 'Member B');
      viewer = member;
      await expectSubmissionCode(
        () => repository().submitPayment(
          groupId: 'g1',
          periodId: '2026-09',
          method: PaymentMethod.cash,
        ),
        PaymentSubmissionErrorCode.notObligated,
      );
      await expectSubmissionCode(
        () => repository().submitPayment(
          groupId: 'g1',
          periodId: '2026-12',
          method: PaymentMethod.cash,
        ),
        PaymentSubmissionErrorCode.periodNotOpen,
      );
      await expectSubmissionCode(
        () => repository().submitPayment(
          groupId: 'g1',
          periodId: 'bogus',
          method: PaymentMethod.cash,
        ),
        PaymentSubmissionErrorCode.periodNotOpen,
      );
    });

    test(
      'verified and pending obligations cannot be submitted again',
      () async {
        store.groups['g1']!.roster[3] = MockRosterMember(
          id: 'm4',
          name: 'Hari',
          roles: const {GroupRole.member},
          joinedAt: DateTime(2026, 9, 1),
          expectedPaisa: 70000,
          userId: 'u-hari',
        );
        viewer = const AuthUser(
          id: 'u-hari',
          name: 'Hari',
          email: 'hari@example.com',
          groupId: 'g1',
        );
        await expectSubmissionCode(
          () => repository().submitPayment(
            groupId: 'g1',
            periodId: '2026-11',
            method: PaymentMethod.cash,
          ),
          PaymentSubmissionErrorCode.alreadySubmitted,
        );

        viewer = _demo;
        await expectSubmissionCode(
          () => repository().submitPayment(
            groupId: 'g1',
            periodId: '2026-11',
            method: PaymentMethod.cash,
          ),
          PaymentSubmissionErrorCode.alreadySubmitted,
        );
      },
    );

    test(
      'active duplicate references block but rejected references can be reused',
      () async {
        final first = await _joinMember(store, id: 'u-first', name: 'First');
        _addMember(store, id: 'm-extra', userId: 'u-extra', name: 'Extra');
        viewer = first;
        final submitted = await repository().submitPayment(
          groupId: 'g1',
          periodId: '2026-11',
          method: PaymentMethod.khalti,
          reference: 'KH-778899',
        );
        expect(submitted.reference, 'KH-778899');
        expect(store.submissions.last.reference, 'KH-778899');
        expect(
          (await repository().getMyPayments(groupId: 'g1')).first.reference,
          'KH-778899',
        );
        viewer = const AuthUser(
          id: 'u-extra',
          name: 'Extra',
          email: 'extra@example.com',
          groupId: 'g1',
        );

        await expectSubmissionCode(
          () => repository().submitPayment(
            groupId: 'g1',
            periodId: '2026-11',
            method: PaymentMethod.khalti,
            reference: 'kh 778899',
          ),
          PaymentSubmissionErrorCode.duplicateReference,
        );

        final group = store.groups['g1']!;
        final entryIndex = group.entries.indexWhere(
          (entry) => entry.id == submitted.id,
        );
        group.entries[entryIndex] = MockLedgerEntry(
          id: submitted.id,
          kind: group.entries[entryIndex].kind,
          title: group.entries[entryIndex].title,
          occurredAt: group.entries[entryIndex].occurredAt,
          magnitudePaisa: group.entries[entryIndex].magnitudePaisa,
          status: PaymentStatus.rejected,
          memberId: group.entries[entryIndex].memberId,
          paymentMethod: group.entries[entryIndex].paymentMethod,
          note: group.entries[entryIndex].note,
          periodMonth: group.entries[entryIndex].periodMonth,
        );
        final reused = await repository().submitPayment(
          groupId: 'g1',
          periodId: '2026-11',
          method: PaymentMethod.khalti,
          reference: 'KH-778899',
        );
        expect(reused.status, PaymentStatus.pendingVerification);
        expect(
          deriveObligationStatus(
            entries: store.groups['g1']!.entries,
            memberId: 'm-extra',
            periodStart: DateTime(2026, 11, 1),
            anchorPeriodStart: DateTime(2026, 11, 1),
          ),
          PaymentStatus.pendingVerification,
        );

        _addMember(store, id: 'm-third', userId: 'u-third', name: 'Third');
        viewer = const AuthUser(
          id: 'u-third',
          name: 'Third',
          email: 'third@example.com',
          groupId: 'g1',
        );
        final otherMethod = await repository().submitPayment(
          groupId: 'g1',
          periodId: '2026-11',
          method: PaymentMethod.esewa,
          reference: 'ESW123456',
        );
        expect(otherMethod.method, PaymentMethod.esewa);
      },
    );

    test(
      'catch-up submission uses the requested period and November occurrence time',
      () async {
        _addMember(
          store,
          id: 'm-catchup',
          userId: 'u-catchup',
          name: 'Catch-up',
        );
        viewer = const AuthUser(
          id: 'u-catchup',
          name: 'Catch-up',
          email: 'catchup@example.com',
          groupId: 'g1',
        );
        final beforeDashboard = await MockDashboardRepository(
          latency: Duration.zero,
          groups: store.groups,
        ).getDashboardSummary(groupId: 'g1');
        final beforeOctober = await MockContributionsRepository(
          latency: Duration.zero,
          groups: store.groups,
        ).getPeriod(groupId: 'g1', periodId: '2026-10');
        final beforeNovember = await MockContributionsRepository(
          latency: Duration.zero,
          groups: store.groups,
        ).getPeriod(groupId: 'g1', periodId: '2026-11');

        final payment = await repository().submitPayment(
          groupId: 'g1',
          periodId: '2026-10',
          method: PaymentMethod.cash,
        );
        expect(payment.submittedAt, _clockNow);
        expect(payment.periodMonth, DateTime(2026, 10, 1));
        final entry = store.groups['g1']!.entries.singleWhere(
          (item) => item.id == payment.id,
        );
        expect(entry.occurredAt, _clockNow);
        expect(entry.periodMonth, DateTime(2026, 10, 1));

        final contributions = MockContributionsRepository(
          latency: Duration.zero,
          groups: store.groups,
        );
        final october = await contributions.getPeriod(
          groupId: 'g1',
          periodId: '2026-10',
        );
        final november = await contributions.getPeriod(
          groupId: 'g1',
          periodId: '2026-11',
        );
        expect(
          october!.summary.verifiedReceived,
          beforeOctober!.summary.verifiedReceived,
        );
        expect(october.summary.pendingTotal, Money.rupees(700));
        expect(
          october.obligations
              .singleWhere((item) => item.memberId == 'm-catchup')
              .status,
          PaymentStatus.pendingVerification,
        );
        expect(november!.summary, beforeNovember!.summary);

        final afterDashboard = await MockDashboardRepository(
          latency: Duration.zero,
          groups: store.groups,
        ).getDashboardSummary(groupId: 'g1');
        expect(afterDashboard.verifiedBalance, beforeDashboard.verifiedBalance);
        expect(
          afterDashboard.balanceHistory
              .map((point) => (point.month, point.verifiedBalanceAtMonthEnd))
              .toList(),
          beforeDashboard.balanceHistory
              .map((point) => (point.month, point.verifiedBalanceAtMonthEnd))
              .toList(),
        );
      },
    );

    test(
      'validates inputs and accepts a cash submission without a reference',
      () async {
        final member = await _joinMember(store, id: 'u-b', name: 'Member B');
        viewer = member;
        Future<void> invalid({
          PaymentMethod method = PaymentMethod.esewa,
          String? reference,
          String? note,
        }) => expectSubmissionCode(
          () => repository().submitPayment(
            groupId: 'g1',
            periodId: '2026-11',
            method: method,
            reference: reference,
            note: note,
          ),
          PaymentSubmissionErrorCode.invalidInput,
        );

        await invalid();
        await invalid(reference: 'abc');
        await invalid(reference: 'abc!123');
        await invalid(reference: 'A' * 41);
        await invalid(reference: 'ESW1234', note: 'n' * 201);
        final cash = await repository().submitPayment(
          groupId: 'g1',
          periodId: '2026-11',
          method: PaymentMethod.cash,
        );
        expect(cash.reference, isNull);
        expect(cash.status, PaymentStatus.pendingVerification);
      },
    );

    test(
      'enforces active roster and group access and scopes submissions',
      () async {
        final group = store.groups['g1']!;
        group.roster.add(
          MockRosterMember(
            id: 'm-left',
            name: 'Left Member',
            roles: const {GroupRole.member},
            joinedAt: DateTime(2026, 9, 1),
            expectedPaisa: 70000,
            userId: 'u-left',
            leftAt: DateTime(2026, 11, 2),
          ),
        );
        store.groups['g2'] = _groupWithMember(
          userId: 'u-other',
          expectedPaisa: 90000,
        );
        await expectLater(
          () => repository().submitPayment(
            groupId: 'missing',
            periodId: '2026-11',
            method: PaymentMethod.cash,
          ),
          throwsA(isA<GroupAccessException>()),
        );
        viewer = null;
        await expectLater(
          () => repository().submitPayment(
            groupId: 'g1',
            periodId: '2026-11',
            method: PaymentMethod.cash,
          ),
          throwsA(isA<GroupAccessException>()),
        );
        viewer = const AuthUser(
          id: 'u-left',
          name: 'Left Member',
          email: 'left@example.com',
          groupId: 'g1',
        );
        await expectLater(
          () => repository().submitPayment(
            groupId: 'g1',
            periodId: '2026-11',
            method: PaymentMethod.cash,
          ),
          throwsA(isA<GroupAccessException>()),
        );

        viewer = const AuthUser(
          id: 'u-other',
          name: 'Other',
          email: 'other@example.com',
          groupId: 'g2',
        );
        await expectLater(
          () => repository().submitPayment(
            groupId: 'g1',
            periodId: '2026-11',
            method: PaymentMethod.cash,
          ),
          throwsA(isA<GroupAccessException>()),
        );
        final g2Payment = await repository().submitPayment(
          groupId: 'g2',
          periodId: '2026-11',
          method: PaymentMethod.cash,
        );
        expect(g2Payment.amount, Money.rupees(900));

        viewer = _demo;
        final ownerPayments = await repository().getMyPayments(groupId: 'g1');
        expect(ownerPayments, hasLength(3));
        expect(ownerPayments.map((item) => item.id), ['e11', 'e05', 'e01']);
      },
    );

    test(
      'returns viewer history newest first including rejected statuses',
      () async {
        final ownerPayments = await repository().getMyPayments(groupId: 'g1');
        expect(ownerPayments, hasLength(3));
        expect(ownerPayments.map((item) => item.periodMonth), [
          DateTime(2026, 11),
          DateTime(2026, 10),
          DateTime(2026, 9),
        ]);
        expect(
          ownerPayments.map((item) => item.status),
          everyElement(PaymentStatus.verified),
        );
        expect(
          ownerPayments.map((item) => item.amount),
          everyElement(Money.rupees(700)),
        );

        final member = await _joinMember(store, id: 'u-b', name: 'Member B');
        viewer = member;
        final submitted = await repository().submitPayment(
          groupId: 'g1',
          periodId: '2026-11',
          method: PaymentMethod.esewa,
          reference: 'ESW123456',
        );
        expect(await repository().getMyPayments(groupId: 'g1'), hasLength(1));
        final group = store.groups['g1']!;
        final index = group.entries.indexWhere(
          (item) => item.id == submitted.id,
        );
        final pending = group.entries[index];
        group.entries[index] = MockLedgerEntry(
          id: pending.id,
          kind: pending.kind,
          title: pending.title,
          occurredAt: pending.occurredAt,
          magnitudePaisa: pending.magnitudePaisa,
          status: PaymentStatus.rejected,
          memberId: pending.memberId,
          paymentMethod: pending.paymentMethod,
          note: pending.note,
          periodMonth: pending.periodMonth,
        );
        expect(
          (await repository().getMyPayments(groupId: 'g1')).single.status,
          PaymentStatus.rejected,
        );
      },
    );

    test(
      'payment history allows contributions without a recorded method',
      () async {
        final group = store.groups['g1']!;
        final index = group.entries.indexWhere((entry) => entry.id == 'e11');
        final entry = group.entries[index];
        group.entries[index] = MockLedgerEntry(
          id: entry.id,
          kind: entry.kind,
          title: entry.title,
          occurredAt: entry.occurredAt,
          magnitudePaisa: entry.magnitudePaisa,
          status: entry.status,
          memberId: entry.memberId,
          note: entry.note,
          periodMonth: entry.periodMonth,
        );

        final payments = await repository().getMyPayments(groupId: 'g1');

        expect(payments, hasLength(3));
        expect(payments.first.id, 'e11');
        expect(payments.first.method, isNull);
      },
    );

    test(
      'pending submission preserves verified reconciliation and safe exceptions',
      () async {
        final member = await _joinMember(store, id: 'u-b', name: 'Member B');
        viewer = member;
        await repository().submitPayment(
          groupId: 'g1',
          periodId: '2026-11',
          method: PaymentMethod.esewa,
          reference: 'SECRET123',
        );
        final periods = await MockContributionsRepository(
          latency: Duration.zero,
          groups: store.groups,
        ).getPeriods(groupId: 'g1');
        final sumVerified = periods.fold(
          const Money.zero(),
          (total, period) => total + period.verifiedReceived,
        );
        expect(
          sumVerified + Money.rupees(100) - Money.rupees(500),
          Money.rupees(7300),
        );
        expect(periods.first.pendingTotal, Money.rupees(1400));
        final dashboard = await MockDashboardRepository(
          latency: Duration.zero,
          groups: store.groups,
        ).getDashboardSummary(groupId: 'g1');
        expect(dashboard.verifiedBalance, Money.rupees(7300));
        expect(dashboard.pendingAmount, periods.first.pendingTotal);

        const duplicateError = PaymentSubmissionException(
          PaymentSubmissionErrorCode.duplicateReference,
        );
        expect(duplicateError.toString(), 'duplicateReference');
        expect(duplicateError.toString(), isNot(contains('SECRET123')));
        expect(duplicateError.toString(), isNot(contains(member.id)));
      },
    );
  });
}
