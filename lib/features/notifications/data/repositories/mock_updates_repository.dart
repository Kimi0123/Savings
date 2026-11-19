/// Mock data; replaced by an API-backed repository later.
library;

import 'package:intl/intl.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/error/group_access_exception.dart';
import '../../../../core/mock/mock_group_store.dart';
import '../../../../core/mock/mock_ledger_data.dart';
import '../../../../core/mock/obligation_status.dart';
import '../../../../shared/enums/activity_kind.dart';
import '../../../../shared/enums/group_role.dart';
import '../../../../shared/enums/payment_status.dart';
import '../../../../shared/models/money.dart';
import '../../../../shared/utils/calendar_date_utils.dart';
import '../../../authentication/domain/entities/auth_user.dart';
import '../../domain/entities/update_item.dart';
import '../../domain/repositories/updates_repository.dart';

/// In-memory mock implementation of [UpdatesRepository] deriving all update
/// items dynamically from the shared [MockGroupStore] and ledger state.
class MockUpdatesRepository implements UpdatesRepository {
  /// Simulated latency before completing queries.
  final Duration latency;

  /// Shared store instance holding groups, submissions, approvals, and reconciliations.
  final MockGroupStore store;

  /// Returns the authenticated session user.
  final AuthUser? Function()? currentUser;

  /// Clock function providing current time.
  final DateTime Function() _now;

  /// Optional custom update items for testing overrides.
  final List<UpdateItem>? updates;

  /// Creates a [MockUpdatesRepository].
  MockUpdatesRepository({
    this.latency = const Duration(milliseconds: 400),
    MockGroupStore? store,
    Map<String, MockGroupData>? groups,
    this.currentUser,
    DateTime Function()? now,
    this.updates,
  }) : store = store ?? _resolveStore(groups),
       _now = now ?? DateTime.now;

  static MockGroupStore _resolveStore(Map<String, MockGroupData>? groups) {
    if (groups == null) return MockGroupStore();
    return MockGroupStore(groups: groups);
  }

  Future<void> _delay() async {
    if (latency > Duration.zero) {
      await Future<void>.delayed(latency);
    }
  }

  ({MockGroupData group, MockRosterMember member, AuthUser user}) _authorize(
    String groupId,
  ) {
    final group = store.groups[groupId];
    if (group == null) throw const GroupAccessException();

    final user =
        currentUser?.call() ??
        (group.roster.any((m) => m.userId == 'u-demo')
            ? const AuthUser(
                id: 'u-demo',
                name: 'Nirvan',
                email: 'nirvan@example.com',
                groupId: 'g1',
              )
            : null);

    if (user == null || user.groupId != groupId) {
      throw const GroupAccessException();
    }

    // Active roster only; removed members (leftAt != null) have no access.
    final member = group.activeRoster
        .where((rosterMember) => rosterMember.userId == user.id)
        .firstOrNull;

    if (member == null) {
      throw const GroupAccessException();
    }

    return (group: group, member: member, user: user);
  }

  String _rejectionReasonLabel(MockPaymentSubmission? submission) {
    return switch (submission?.rejectionReason) {
      MockRejectionReason.notReceived => 'Payment not received',
      MockRejectionReason.wrongAmount => 'Wrong amount',
      MockRejectionReason.referenceNotFound => 'Reference not found',
      MockRejectionReason.other =>
        submission?.rejectionNote != null &&
                submission!.rejectionNote!.trim().isNotEmpty
            ? submission.rejectionNote!.trim()
            : 'Other',
      null => 'Payment could not be verified',
    };
  }

  @override
  Future<List<UpdateItem>> getUpdates({required String groupId}) async {
    await _delay();

    final auth = _authorize(groupId);
    final group = auth.group;
    final viewerMember = auth.member;

    if (updates != null) {
      final sorted = [...updates!];
      sorted.sort((a, b) {
        final cmp = b.createdAt.compareTo(a.createdAt);
        if (cmp != 0) return cmp;
        return b.id.compareTo(a.id);
      });
      return sorted;
    }

    final items = <UpdateItem>[];
    final now = _now();

    // -------------------------------------------------------------------------
    // 1. Member's own payments (verified, rejected, pending)
    // -------------------------------------------------------------------------
    final viewerEntries = group.entries.where(
      (entry) =>
          entry.memberId == viewerMember.id &&
          entry.kind == ActivityKind.contribution,
    );

    for (final entry in viewerEntries) {
      final submission = store.submissions
          .where((s) => s.groupId == groupId && s.ledgerEntryId == entry.id)
          .firstOrNull;
      final periodLabel = DateFormat(
        'MMMM y',
      ).format(entry.effectivePeriodMonth);
      final amount = Money.paisa(entry.magnitudePaisa).formatted;

      switch (entry.status) {
        case PaymentStatus.verified:
          items.add(
            UpdateItem(
              id: 'pay-${entry.id}-verified',
              kind: UpdateKind.paymentVerification,
              title: 'Payment verified',
              body: 'Your $amount contribution for $periodLabel was verified.',
              createdAt: submission?.reviewedAt ?? entry.occurredAt,
              isRead: false,
              target: const UpdateTarget.payments(),
            ),
          );
        case PaymentStatus.rejected:
          final reasonText = _rejectionReasonLabel(submission);
          items.add(
            UpdateItem(
              id: 'pay-${entry.id}-rejected',
              kind: UpdateKind.paymentVerification,
              title: 'Payment rejected',
              body:
                  'Your $amount contribution for $periodLabel was rejected: $reasonText.',
              createdAt: submission?.reviewedAt ?? entry.occurredAt,
              isRead: false,
              target: const UpdateTarget.payments(),
            ),
          );
        case PaymentStatus.pendingVerification:
          items.add(
            UpdateItem(
              id: 'pay-${entry.id}-pending',
              kind: UpdateKind.paymentVerification,
              title: 'Payment awaiting verification',
              body:
                  'Your $amount contribution for $periodLabel is pending verification. It is not included in the verified balance.',
              createdAt: submission?.submittedAt ?? entry.occurredAt,
              isRead: false,
              target: const UpdateTarget.payments(),
            ),
          );
        case PaymentStatus.notSubmitted:
        case PaymentStatus.overdue:
          break;
      }
    }

    // -------------------------------------------------------------------------
    // 2. Due date reminder for current open period
    // -------------------------------------------------------------------------
    final currentPeriod = monthStart(now);
    final periodEnd = nextMonthStart(currentPeriod);
    final isObligated =
        viewerMember.joinedAt.isBefore(periodEnd) &&
        (viewerMember.leftAt == null ||
            !viewerMember.leftAt!.isBefore(periodEnd));

    if (isObligated) {
      final status = deriveObligationStatus(
        entries: group.entries,
        memberId: viewerMember.id,
        periodStart: currentPeriod,
        anchorPeriodStart: kMockPeriodStart,
      );

      if (status != PaymentStatus.verified) {
        final dueDate = dueDateFor(
          currentPeriod.year,
          currentPeriod.month,
          group.dueDay,
        );
        final dueDayMonth = DateFormat('d MMM').format(dueDate);
        final dueMonthLong = DateFormat('MMMM').format(dueDate);

        items.add(
          UpdateItem(
            id: 'due-${currentPeriod.year}-${currentPeriod.month.toString().padLeft(2, '0')}',
            kind: UpdateKind.reminder,
            title: 'Contributions due $dueDayMonth',
            body: '$dueMonthLong contributions are due on $dueDayMonth.',
            createdAt: dueDate,
            isRead: false,
            target: const UpdateTarget.contributions(),
          ),
        );
      }
    }

    // -------------------------------------------------------------------------
    // 3. Approvals
    // -------------------------------------------------------------------------
    final groupApprovals = store.approvals.where((a) => a.groupId == groupId);
    for (final req in groupApprovals) {
      final isExpired =
          req.status == MockApprovalStatus.open &&
          now.isAfter(req.createdAt.add(const Duration(days: 7)));
      final formattedAmount = Money.paisa(req.amountPaisa).formatted;

      if (req.status == MockApprovalStatus.open && !isExpired) {
        // Needs vote check
        final isEligible = req.eligibleMemberIds.contains(viewerMember.id);
        final hasVoted = store.votes.any(
          (v) => v.requestId == req.id && v.memberId == viewerMember.id,
        );

        if (isEligible && !hasVoted) {
          items.add(
            UpdateItem(
              id: 'appr-${req.id}-needs-vote',
              kind: UpdateKind.approval,
              title: 'Vote needed: ${req.title}',
              body: '${req.title} for $formattedAmount needs your vote.',
              createdAt: req.createdAt,
              isRead: false,
              target: UpdateTarget.approvalDetail(req.id),
            ),
          );
        }
      }

      // Requester notifications
      if (req.requesterMemberId == viewerMember.id) {
        if (isExpired) {
          items.add(
            UpdateItem(
              id: 'appr-${req.id}-expired',
              kind: UpdateKind.approval,
              title: 'Request expired: ${req.title}',
              body:
                  'Your request for $formattedAmount expired without reaching a decision.',
              createdAt: req.createdAt.add(const Duration(days: 7)),
              isRead: false,
              target: UpdateTarget.approvalDetail(req.id),
            ),
          );
        } else {
          switch (req.status) {
            case MockApprovalStatus.approved:
              items.add(
                UpdateItem(
                  id: 'appr-${req.id}-approved',
                  kind: UpdateKind.approval,
                  title: 'Request approved: ${req.title}',
                  body: 'Your request for $formattedAmount was approved.',
                  createdAt: req.closedAt ?? req.createdAt,
                  isRead: false,
                  target: UpdateTarget.approvalDetail(req.id),
                ),
              );
            case MockApprovalStatus.rejected:
              items.add(
                UpdateItem(
                  id: 'appr-${req.id}-rejected',
                  kind: UpdateKind.approval,
                  title: 'Request rejected: ${req.title}',
                  body: 'Your request for $formattedAmount was rejected.',
                  createdAt: req.closedAt ?? req.createdAt,
                  isRead: false,
                  target: UpdateTarget.approvalDetail(req.id),
                ),
              );
            case MockApprovalStatus.executed:
              items.add(
                UpdateItem(
                  id: 'appr-${req.id}-executed',
                  kind: UpdateKind.approval,
                  title: 'Request executed: ${req.title}',
                  body:
                      'Your approved request for $formattedAmount has been recorded by the treasurer.',
                  createdAt: req.closedAt ?? req.createdAt,
                  isRead: false,
                  target: UpdateTarget.approvalDetail(req.id),
                ),
              );
            case MockApprovalStatus.open:
            case MockApprovalStatus.cancelled:
              break;
          }
        }
      }
    }

    // -------------------------------------------------------------------------
    // 4. Reconciliations (visible to all active members)
    // -------------------------------------------------------------------------
    final groupReconciliations = store.reconciliations.where(
      (r) => r.groupId == groupId,
    );
    for (final rec in groupReconciliations) {
      final dateLabel = DateFormat('d MMM y').format(rec.statementDate);
      if (rec.differencePaisa == 0) {
        items.add(
          UpdateItem(
            id: 'rec-${rec.id}',
            kind: UpdateKind.reconciliation,
            title: 'Bank reconciliation matched',
            body: 'Reconciliation for $dateLabel matched the recorded balance.',
            createdAt: rec.recordedAt,
            isRead: false,
            target: const UpdateTarget.reconciliation(),
          ),
        );
      } else {
        final diff = Money.paisa(rec.differencePaisa);
        final direction = diff.isNegative ? 'bank is lower' : 'bank is higher';
        items.add(
          UpdateItem(
            id: 'rec-${rec.id}',
            kind: UpdateKind.reconciliation,
            title: 'Bank reconciliation mismatch',
            body:
                'Reconciliation for $dateLabel: difference ${diff.formatted} ($direction).',
            createdAt: rec.recordedAt,
            isRead: false,
            target: const UpdateTarget.reconciliation(),
          ),
        );
      }
    }

    // -------------------------------------------------------------------------
    // 5. Treasurer additional queue items
    // -------------------------------------------------------------------------
    if (viewerMember.roles.contains(GroupRole.treasurer)) {
      final hasOtherTreasurer = group.activeRoster.any(
        (m) => m.id != viewerMember.id && m.roles.contains(GroupRole.treasurer),
      );

      final pendingEntries = group.entries
          .where(
            (entry) =>
                entry.kind == ActivityKind.contribution &&
                entry.status == PaymentStatus.pendingVerification &&
                (!hasOtherTreasurer || entry.memberId != viewerMember.id),
          )
          .toList();

      if (pendingEntries.isNotEmpty) {
        final count = pendingEntries.length;
        final latestPendingTime = pendingEntries
            .map((e) => e.occurredAt)
            .reduce((a, b) => a.isAfter(b) ? a : b);

        items.add(
          UpdateItem(
            id: 'treasurer-pending-payments',
            kind: UpdateKind.paymentVerification,
            title: 'Payments awaiting verification',
            body: count == 1
                ? '1 payment is awaiting verification.'
                : '$count payments are awaiting verification.',
            createdAt: latestPendingTime,
            isRead: false,
            target: const UpdateTarget.verifyPayments(),
          ),
        );
      }

      final awaitingExecution = store.approvals.where(
        (req) =>
            req.groupId == groupId &&
            req.status == MockApprovalStatus.approved &&
            req.executedEntryId == null,
      );

      for (final req in awaitingExecution) {
        items.add(
          UpdateItem(
            id: 'appr-${req.id}-awaiting-execution',
            kind: UpdateKind.approval,
            title: 'Request awaiting execution: ${req.title}',
            body:
                '${req.title} for ${Money.paisa(req.amountPaisa).formatted} is approved and ready to be recorded.',
            createdAt: req.closedAt ?? req.createdAt,
            isRead: false,
            target: UpdateTarget.approvalDetail(req.id),
          ),
        );
      }
    }

    // Sort newest first; tie-break by id descending.
    items.sort((a, b) {
      final cmp = b.createdAt.compareTo(a.createdAt);
      if (cmp != 0) return cmp;
      return b.id.compareTo(a.id);
    });

    if (items.length > AppConstants.maxUpdatesFeedCount) {
      return items.sublist(0, AppConstants.maxUpdatesFeedCount);
    }
    return items;
  }

  @override
  Future<void> markRead({
    required String groupId,
    required List<String> ids,
  }) async {
    // In-memory mock: no-op, read state is tracked by ReadUpdateIdsNotifier.
  }

  @override
  Future<void> markAllRead({required String groupId}) async {
    // In-memory mock: no-op, read state is tracked by ReadUpdateIdsNotifier.
  }
}
