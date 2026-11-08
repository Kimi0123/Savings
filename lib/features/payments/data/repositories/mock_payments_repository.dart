import '../../../../core/error/group_access_exception.dart';
import '../../../../core/mock/mock_group_store.dart';
import '../../../../core/mock/mock_ledger_data.dart';
import '../../../../core/mock/obligation_status.dart';
import '../../../../shared/enums/activity_kind.dart';
import '../../../../shared/enums/payment_method.dart';
import '../../../../shared/enums/payment_status.dart';
import '../../../../shared/models/money.dart';
import '../../../authentication/domain/entities/auth_user.dart';
import '../../domain/entities/payment_submission.dart';
import '../../domain/payment_reference.dart';
import '../../domain/payment_submission_exception.dart';
import '../../domain/payment_validators.dart';
import '../../domain/repositories/payments_repository.dart';

/// Mock data; replaced by an API-backed repository later.
class MockPaymentsRepository implements PaymentsRepository {
  /// Artificial delay simulated on repository operations.
  final Duration latency;

  /// Shared mock store containing group data and submissions.
  final MockGroupStore store;

  /// Group map; this must be the identical map instance as [store]'s groups.
  final Map<String, MockGroupData> groups;

  /// Returns the authenticated session user.
  final AuthUser? Function()? currentUser;

  /// Returns the current time.
  final DateTime Function()? now;

  int _entryCounter = 0;

  /// Creates a [MockPaymentsRepository].
  factory MockPaymentsRepository({
    Duration latency = const Duration(milliseconds: 400),
    MockGroupStore? store,
    Map<String, MockGroupData>? groups,
    AuthUser? Function()? currentUser,
    DateTime Function()? now,
  }) {
    final resolvedStore = store ?? MockGroupStore(groups: groups);
    if (store != null &&
        groups != null &&
        !identical(groups, resolvedStore.groups)) {
      throw ArgumentError(
        'groups must be the same map instance as store.groups',
      );
    }
    return MockPaymentsRepository._(
      latency: latency,
      store: resolvedStore,
      groups: resolvedStore.groups,
      currentUser: currentUser,
      now: now,
    );
  }

  MockPaymentsRepository._({
    required this.latency,
    required this.store,
    required this.groups,
    required this.currentUser,
    required this.now,
  });

  Future<void> _delay() async {
    if (latency > Duration.zero) {
      await Future<void>.delayed(latency);
    }
  }

  ({AuthUser user, MockGroupData group, MockRosterMember member}) _authorize(
    String groupId,
  ) {
    final user = currentUser?.call();
    final group = groups[groupId];
    if (user == null || group == null) {
      throw const GroupAccessException();
    }
    final member = group.activeRoster
        .where((rosterMember) => rosterMember.userId == user.id)
        .firstOrNull;
    if (member == null) throw const GroupAccessException();
    return (user: user, group: group, member: member);
  }

  DateTime _earliestPeriodStart(MockGroupData group) {
    var earliest = monthStart(group.createdAt);
    final anchor = monthStart(kMockPeriodStart);
    if (anchor.isBefore(earliest)) earliest = anchor;
    for (final entry in group.entries) {
      final entryMonth = entry.kind == ActivityKind.contribution
          ? entry.effectivePeriodMonth
          : monthStart(entry.occurredAt);
      if (entryMonth.isBefore(earliest)) earliest = entryMonth;
    }
    return earliest;
  }

  bool _isAvailablePeriod(MockGroupData group, DateTime month) =>
      !month.isBefore(_earliestPeriodStart(group)) &&
      !month.isAfter(monthStart(kMockPeriodStart));

  DateTime? _parsePeriodId(String periodId) {
    if (!RegExp(r'^\d{4}-(0[1-9]|1[0-2])$').hasMatch(periodId)) return null;
    final year = int.parse(periodId.substring(0, 4));
    final month = int.parse(periodId.substring(5, 7));
    final parsed = DateTime(year, month);
    if (parsed.year != year || parsed.month != month) return null;
    return parsed;
  }

  String _nextLedgerEntryId() {
    while (true) {
      _entryCounter++;
      final id = 'p-$_entryCounter';
      if (!store.groups.values.any(
        (data) => data.entries.any((entry) => entry.id == id),
      )) {
        return id;
      }
    }
  }

  void _appendEntry(MockGroupData group, MockLedgerEntry entry) {
    groups[group.id] = MockGroupData(
      id: group.id,
      name: group.name,
      expectedPaisa: group.expectedPaisa,
      dueDay: group.dueDay,
      createdAt: group.createdAt,
      roster: List.of(group.roster),
      entries: [...group.entries, entry],
    );
  }

  bool _hasActiveDuplicateReference({
    required String groupId,
    required PaymentMethod method,
    required String reference,
  }) {
    for (final submission in store.submissions) {
      if (submission.groupId != groupId ||
          submission.method != method ||
          submission.reference == null ||
          normalizePaymentReference(submission.reference!) != reference) {
        continue;
      }
      final group = groups[groupId];
      final entry = group?.entries
          .where((item) => item.id == submission.ledgerEntryId)
          .firstOrNull;
      if (entry != null &&
          (entry.status == PaymentStatus.pendingVerification ||
              entry.status == PaymentStatus.verified)) {
        return true;
      }
    }
    return false;
  }

  @override
  Future<PaymentSubmission> submitPayment({
    required String groupId,
    required String periodId,
    required PaymentMethod method,
    String? reference,
    String? note,
  }) async {
    await _delay();
    final access = _authorize(groupId);

    if (validatePaymentReference(method, reference) != null ||
        validatePaymentNote(note) != null) {
      throw const PaymentSubmissionException(
        PaymentSubmissionErrorCode.invalidInput,
      );
    }

    final month = _parsePeriodId(periodId);
    if (month == null || !_isAvailablePeriod(access.group, month)) {
      throw const PaymentSubmissionException(
        PaymentSubmissionErrorCode.periodNotOpen,
      );
    }
    final periodEnd = nextMonthStart(month);
    if (!access.member.joinedAt.isBefore(periodEnd) ||
        (access.member.leftAt != null &&
            access.member.leftAt!.isBefore(periodEnd))) {
      throw const PaymentSubmissionException(
        PaymentSubmissionErrorCode.notObligated,
      );
    }

    final status = deriveObligationStatus(
      entries: access.group.entries,
      memberId: access.member.id,
      periodStart: month,
      anchorPeriodStart: kMockPeriodStart,
    );
    if (status == PaymentStatus.verified ||
        status == PaymentStatus.pendingVerification) {
      throw const PaymentSubmissionException(
        PaymentSubmissionErrorCode.alreadySubmitted,
      );
    }

    final normalizedReference = reference == null
        ? null
        : normalizePaymentReference(reference);
    final storedReference = normalizedReference?.isEmpty == true
        ? null
        : normalizedReference;
    if (storedReference != null &&
        _hasActiveDuplicateReference(
          groupId: groupId,
          method: method,
          reference: storedReference,
        )) {
      throw const PaymentSubmissionException(
        PaymentSubmissionErrorCode.duplicateReference,
      );
    }

    final submittedAt = (now ?? DateTime.now)();
    final entryId = _nextLedgerEntryId();
    final entry = MockLedgerEntry(
      id: entryId,
      kind: ActivityKind.contribution,
      title: "${access.member.name}'s contribution",
      occurredAt: submittedAt,
      magnitudePaisa: access.group.expectedPaisa,
      status: PaymentStatus.pendingVerification,
      memberId: access.member.id,
      paymentMethod: method,
      note: note?.trim().isEmpty == true ? null : note?.trim(),
      periodMonth: month,
    );
    _appendEntry(access.group, entry);
    store.submissions.add(
      MockPaymentSubmission(
        id: entryId,
        groupId: groupId,
        ledgerEntryId: entryId,
        memberId: access.member.id,
        method: method,
        reference: storedReference,
        note: entry.note,
        submittedAt: submittedAt,
      ),
    );
    store.auditLog.add(
      MockAuditEntry(
        id: 'audit-${store.auditLog.length + 1}',
        groupId: groupId,
        actorUserId: access.user.id,
        action: 'payment.submitted',
        field: 'period:$periodId',
        before: 'none',
        after: 'pendingVerification',
        at: submittedAt,
      ),
    );

    return PaymentSubmission(
      id: entryId,
      periodMonth: month,
      amount: Money.paisa(access.group.expectedPaisa),
      method: method,
      reference: storedReference,
      note: entry.note,
      submittedAt: submittedAt,
      status: PaymentStatus.pendingVerification,
    );
  }

  @override
  Future<List<PaymentSubmission>> getMyPayments({
    required String groupId,
  }) async {
    await _delay();
    final access = _authorize(groupId);
    final group = access.group;
    final metadataByEntryId = {
      for (final submission in store.submissions)
        if (submission.groupId == groupId) submission.ledgerEntryId: submission,
    };
    final entries =
        group.entries
            .where(
              (entry) =>
                  entry.kind == ActivityKind.contribution &&
                  entry.memberId == access.member.id,
            )
            .toList()
          ..sort((first, second) {
            final byDate = second.occurredAt.compareTo(first.occurredAt);
            return byDate != 0 ? byDate : first.id.compareTo(second.id);
          });

    return entries.map((entry) {
      final metadata = metadataByEntryId[entry.id];
      final method = entry.paymentMethod;
      if (method == null) {
        throw StateError('Contribution ledger entry has no payment method');
      }
      return PaymentSubmission(
        id: entry.id,
        periodMonth: entry.effectivePeriodMonth,
        amount: Money.paisa(entry.magnitudePaisa),
        method: metadata?.method ?? method,
        reference: metadata?.reference,
        note: metadata?.note ?? entry.note,
        submittedAt: metadata?.submittedAt ?? entry.occurredAt,
        status: entry.status,
      );
    }).toList();
  }
}
