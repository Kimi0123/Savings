import '../../../../core/error/group_access_exception.dart';
import '../../../../core/error/permission_denied_exception.dart';
import '../../../../core/mock/mock_group_store.dart';
import '../../../../core/mock/mock_ledger_data.dart';
import '../../../../core/mock/obligation_status.dart';
import '../../../../shared/enums/activity_kind.dart';
import '../../../../shared/enums/group_role.dart';
import '../../../../shared/enums/payment_method.dart';
import '../../../../shared/enums/payment_status.dart';
import '../../../../shared/models/money.dart';
import '../../../authentication/domain/entities/auth_user.dart';
import '../../domain/entities/pending_review.dart';
import '../../domain/entities/rejection_reason.dart';
import '../../domain/entities/payment_submission.dart';
import '../../domain/payment_reference.dart';
import '../../domain/payment_review_exception.dart';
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
  ///
  /// Pass [store] when providing [groups]; stores deep-copy group maps, so a
  /// groups-only constructor would detach this repository from its writers.
  factory MockPaymentsRepository({
    Duration latency = const Duration(milliseconds: 400),
    MockGroupStore? store,
    Map<String, MockGroupData>? groups,
    AuthUser? Function()? currentUser,
    DateTime Function()? now,
  }) {
    if (store == null && groups != null) {
      throw ArgumentError(
        'Pass store: (a MockGroupStore) instead of groups: so repositories share '
        'one data set; a groups map would be copied.',
      );
    }
    final resolvedStore = store ?? MockGroupStore();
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

  ({AuthUser user, MockGroupData group, MockRosterMember member})
  _authorizeTreasurer(String groupId) {
    final access = _authorize(groupId);
    if (!access.member.roles.contains(GroupRole.treasurer)) {
      throw const PermissionDeniedException();
    }
    return access;
  }

  MockLedgerEntry _pendingEntry(MockGroupData group, String submissionId) {
    final entry = group.entries
        .where(
          (item) =>
              item.id == submissionId && item.kind == ActivityKind.contribution,
        )
        .firstOrNull;
    if (entry == null) {
      throw const PaymentReviewException(PaymentReviewErrorCode.notFound);
    }
    if (entry.status != PaymentStatus.pendingVerification) {
      throw const PaymentReviewException(
        PaymentReviewErrorCode.alreadyReviewed,
      );
    }
    return entry;
  }

  void _ensureCanReviewOwnSubmission({
    required MockGroupData group,
    required MockRosterMember caller,
    required MockLedgerEntry entry,
  }) {
    if (entry.memberId != caller.id) return;
    final hasOtherTreasurer = group.activeRoster.any(
      (member) =>
          member.id != caller.id && member.roles.contains(GroupRole.treasurer),
    );
    if (hasOtherTreasurer) {
      throw const PaymentReviewException(PaymentReviewErrorCode.ownSubmission);
    }
  }

  void _applyReview({
    required ({AuthUser user, MockGroupData group, MockRosterMember member})
    access,
    required MockLedgerEntry entry,
    required PaymentStatus status,
    required String action,
    required String actionSuffix,
    required RejectionReason? reason,
    required String? note,
  }) {
    final reviewedAt = (now ?? DateTime.now)();
    final memberId = entry.memberId;
    if (memberId == null) {
      throw const PaymentReviewException(PaymentReviewErrorCode.notFound);
    }
    final index = access.group.entries.indexWhere(
      (item) => item.id == entry.id,
    );
    access.group.entries[index] = entry.copyWith(status: status);

    final submissionIndex = store.submissions.indexWhere(
      (submission) =>
          submission.groupId == access.group.id &&
          submission.ledgerEntryId == entry.id,
    );
    final existing = submissionIndex < 0
        ? null
        : store.submissions[submissionIndex];
    final submission =
        existing ??
        MockPaymentSubmission(
          id: entry.id,
          groupId: access.group.id,
          ledgerEntryId: entry.id,
          memberId: memberId,
          method: entry.paymentMethod,
          reference: null,
          note: entry.note,
          submittedAt: entry.occurredAt,
        );
    final metadata = submission.copyWith(
      reviewedByUserId: access.user.id,
      reviewedAt: reviewedAt,
      rejectionReason: switch (reason) {
        null => null,
        RejectionReason.notReceived => MockRejectionReason.notReceived,
        RejectionReason.wrongAmount => MockRejectionReason.wrongAmount,
        RejectionReason.referenceNotFound =>
          MockRejectionReason.referenceNotFound,
        RejectionReason.other => MockRejectionReason.other,
      },
      rejectionNote: note,
    );
    if (submissionIndex < 0) {
      store.submissions.add(metadata);
    } else {
      store.submissions[submissionIndex] = metadata;
    }

    final selfSuffix = entry.memberId == access.member.id ? '.self' : '';
    store.auditLog.add(
      MockAuditEntry(
        id: 'audit-${store.auditLog.length + 1}',
        groupId: access.group.id,
        actorUserId: access.user.id,
        action: '$action$selfSuffix',
        field: 'submission:${entry.id}',
        before: 'pendingVerification',
        after: actionSuffix,
        at: reviewedAt,
      ),
    );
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
    String? idempotencyKey,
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

    final trimmedReference = reference?.trim();
    final storedReference = trimmedReference?.isEmpty == true
        ? null
        : trimmedReference;
    final normalizedReference = storedReference == null
        ? null
        : normalizePaymentReference(storedReference);
    if (normalizedReference != null &&
        _hasActiveDuplicateReference(
          groupId: groupId,
          method: method,
          reference: normalizedReference,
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
      return PaymentSubmission(
        id: entry.id,
        periodMonth: entry.effectivePeriodMonth,
        amount: Money.paisa(entry.magnitudePaisa),
        method: metadata?.method ?? entry.paymentMethod,
        reference: metadata?.reference,
        note: metadata?.note ?? entry.note,
        submittedAt: metadata?.submittedAt ?? entry.occurredAt,
        status: entry.status,
        rejectionReason: switch (metadata?.rejectionReason) {
          null => null,
          MockRejectionReason.notReceived => RejectionReason.notReceived,
          MockRejectionReason.wrongAmount => RejectionReason.wrongAmount,
          MockRejectionReason.referenceNotFound =>
            RejectionReason.referenceNotFound,
          MockRejectionReason.other => RejectionReason.other,
        },
        rejectionNote: metadata?.rejectionNote,
      );
    }).toList();
  }

  @override
  Future<List<PendingPaymentReview>> getPendingReviews({
    required String groupId,
  }) async {
    await _delay();
    final access = _authorizeTreasurer(groupId);
    final metadataByEntryId = {
      for (final submission in store.submissions)
        if (submission.groupId == groupId) submission.ledgerEntryId: submission,
    };
    final entries =
        access.group.entries
            .where(
              (entry) =>
                  entry.kind == ActivityKind.contribution &&
                  entry.status == PaymentStatus.pendingVerification,
            )
            .toList()
          ..sort((first, second) {
            final firstSubmittedAt =
                metadataByEntryId[first.id]?.submittedAt ?? first.occurredAt;
            final secondSubmittedAt =
                metadataByEntryId[second.id]?.submittedAt ?? second.occurredAt;
            final byDate = secondSubmittedAt.compareTo(firstSubmittedAt);
            return byDate != 0 ? byDate : first.id.compareTo(second.id);
          });

    return entries.map((entry) {
      final memberId = entry.memberId;
      if (memberId == null) {
        throw StateError('Pending contribution has no roster member');
      }
      final member = access.group.roster
          .where((rosterMember) => rosterMember.id == memberId)
          .firstOrNull;
      if (member == null) {
        throw StateError('Pending contribution has no roster member');
      }
      final metadata = metadataByEntryId[entry.id];
      return PendingPaymentReview(
        submissionId: entry.id,
        memberId: memberId,
        memberName: member.name,
        periodMonth: entry.effectivePeriodMonth,
        amount: Money.paisa(entry.magnitudePaisa),
        method: metadata?.method ?? entry.paymentMethod,
        reference: metadata?.reference,
        note: metadata?.note ?? entry.note,
        submittedAt: metadata?.submittedAt ?? entry.occurredAt,
        isOwnSubmission: memberId == access.member.id,
      );
    }).toList();
  }

  @override
  Future<void> verifyPayment({
    required String groupId,
    required String submissionId,
    String? idempotencyKey,
  }) async {
    await _delay();
    final access = _authorizeTreasurer(groupId);
    final entry = _pendingEntry(access.group, submissionId);
    _ensureCanReviewOwnSubmission(
      group: access.group,
      caller: access.member,
      entry: entry,
    );
    _applyReview(
      access: access,
      entry: entry,
      status: PaymentStatus.verified,
      action: 'payment.verified',
      actionSuffix: 'verified',
      reason: null,
      note: null,
    );
  }

  @override
  Future<void> rejectPayment({
    required String groupId,
    required String submissionId,
    required RejectionReason reason,
    String? note,
    String? idempotencyKey,
  }) async {
    await _delay();
    final access = _authorizeTreasurer(groupId);
    final entry = _pendingEntry(access.group, submissionId);
    _ensureCanReviewOwnSubmission(
      group: access.group,
      caller: access.member,
      entry: entry,
    );
    final trimmedNote = note?.trim();
    if (trimmedNote != null && trimmedNote.length > 200) {
      throw const PaymentReviewException(PaymentReviewErrorCode.invalidInput);
    }
    _applyReview(
      access: access,
      entry: entry,
      status: PaymentStatus.rejected,
      action: 'payment.rejected',
      actionSuffix: 'rejected',
      reason: reason,
      note: trimmedNote?.isEmpty == true ? null : trimmedNote,
    );
  }
}
