import 'package:broke_travelers/core/mock/mock_group_store.dart';
import 'package:broke_travelers/features/approvals/data/repositories/mock_approvals_repository.dart';
import 'package:broke_travelers/features/approvals/domain/approval_rules.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_user.dart';
import 'package:broke_travelers/shared/enums/activity_kind.dart';

import 'date_serialization.dart';

Future<Map<String, dynamic>> buildApprovalRulesVectors() async {
  final cases = <Map<String, dynamic>>[];

  // 1. Strict-majority thresholds for 2..8 eligible voters: votesNeeded(n)
  for (var eligible = 2; eligible <= 8; eligible++) {
    final needed = votesNeeded(eligible);
    cases.add({
      'name': 'votes_needed_${eligible}_eligible',
      'input': {'eligible': eligible},
      'expected': {'votesNeeded': needed},
    });
  }

  // 2. resolveOpenStatus cases
  void addResolveCase({
    required String name,
    required int eligible,
    required int approvals,
    required int rejections,
  }) {
    final status = resolveOpenStatus(
      eligible: eligible,
      approvals: approvals,
      rejections: rejections,
    );
    cases.add({
      'name': name,
      'input': {
        'approvals': approvals,
        'eligible': eligible,
        'rejections': rejections,
      },
      'expected': {'status': status.name},
    });
  }

  // Approved
  addResolveCase(
    name: 'resolve_status_approved_exact_threshold',
    eligible: 5,
    approvals: 3,
    rejections: 0,
  );
  addResolveCase(
    name: 'resolve_status_approved_with_some_rejections',
    eligible: 5,
    approvals: 3,
    rejections: 1,
  );

  // Early rejection (impossible to reach strict majority)
  addResolveCase(
    name: 'resolve_status_early_rejection_no_approvals',
    eligible: 5,
    approvals: 0,
    rejections: 3,
  );
  addResolveCase(
    name: 'resolve_status_early_rejection_one_approval',
    eligible: 5,
    approvals: 1,
    rejections: 3,
  );

  // Tie causes rejection (strict majority is impossible)
  addResolveCase(
    name: 'resolve_status_tie_causes_rejection_four_eligible',
    eligible: 4,
    approvals: 2,
    rejections: 2,
  );
  addResolveCase(
    name: 'resolve_status_tie_causes_rejection_six_eligible',
    eligible: 6,
    approvals: 3,
    rejections: 3,
  );

  // Open (voting in progress)
  addResolveCase(
    name: 'resolve_status_open_zero_votes',
    eligible: 5,
    approvals: 0,
    rejections: 0,
  );
  addResolveCase(
    name: 'resolve_status_open_in_progress',
    eligible: 5,
    approvals: 2,
    rejections: 1,
  );

  // 3. Expiry cases at 7 days boundary via MockApprovalsRepository
  final createdAt = DateTime(2026, 11, 1, 12, 0, 0);
  const currentUser = AuthUser(
    id: 'u-demo',
    name: 'Nirvan',
    email: 'nirvan@example.com',
    groupId: 'g1',
  );

  Future<void> addExpiryCase({
    required String name,
    required DateTime now,
    required String description,
  }) async {
    final store = MockGroupStore();
    const requestId = 'appr-expiry-test';
    store.approvals.add(
      MockApprovalRequest(
        id: requestId,
        groupId: 'g1',
        kind: ActivityKind.expense,
        title: 'Expiry test request',
        payee: 'Payee',
        description: 'Expiry description',
        amountPaisa: 50000,
        requesterMemberId: 'm-nirvan',
        createdAt: createdAt,
        status: MockApprovalStatus.open,
        eligibleMemberIds: const {'m-nirvan', 'm-hari', 'm-sita'},
        closedAt: null,
        executedEntryId: null,
      ),
    );

    final repo = MockApprovalsRepository(
      store: store,
      latency: Duration.zero,
      currentUser: () => currentUser,
      now: () => now,
    );

    final result = await repo.getApproval(groupId: 'g1', requestId: requestId);

    cases.add({
      'name': name,
      'input': {
        'createdAt': dateTimeToMap(createdAt),
        'now': dateTimeToMap(now),
      },
      'expected': {'status': result?.status.name},
    });
  }

  // 1 second before 7 days -> open
  await addExpiryCase(
    name: 'approval_expiry_before_seven_days_is_open',
    now: createdAt.add(
      const Duration(days: 6, hours: 23, minutes: 59, seconds: 59),
    ),
    description: '1 second before 7 days is open',
  );

  // Exactly at 7 days -> expired
  await addExpiryCase(
    name: 'approval_expiry_exactly_at_seven_days_is_expired',
    now: createdAt.add(const Duration(days: 7)),
    description: 'Exactly at 7 days is expired',
  );

  // 1 second after 7 days -> expired
  await addExpiryCase(
    name: 'approval_expiry_one_second_after_seven_days_is_expired',
    now: createdAt.add(const Duration(days: 7, seconds: 1)),
    description: '1 second after 7 days is expired',
  );

  return {
    'schemaVersion': 1,
    'domain': 'approval_rules',
    'source':
        'lib/features/approvals/domain/approval_rules.dart:votesNeeded,resolveOpenStatus,lib/features/approvals/data/repositories/mock_approvals_repository.dart:MockApprovalsRepository.getApproval',
    'cases': cases,
  };
}
