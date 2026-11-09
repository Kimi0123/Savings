import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/core/mock/mock_group_store.dart';
import 'package:broke_travelers/features/approvals/data/repositories/mock_approvals_repository.dart';
import 'package:broke_travelers/features/approvals/domain/entities/approval_request.dart';
import 'package:broke_travelers/features/approvals/presentation/providers/approvals_providers.dart';
import 'package:broke_travelers/features/approvals/presentation/screens/approvals_screen.dart';
import 'package:broke_travelers/shared/enums/activity_kind.dart';
import 'package:broke_travelers/shared/models/money.dart';

void main() {
  testWidgets('shows empty state and new request action', (tester) async {
    final store = MockGroupStore();
    final repository = MockApprovalsRepository(
      latency: Duration.zero,
      store: store,
      currentUser: () => null,
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          approvalsProvider.overrideWith((ref) async => const []),
          approvalsRepositoryProvider.overrideWithValue(repository),
        ],
        child: const MaterialApp(home: ApprovalsScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No requests yet'), findsOneWidget);
    expect(find.text('New request'), findsOneWidget);
  });

  testWidgets('renders request status and voting hint', (tester) async {
    final store = MockGroupStore();
    final repository = MockApprovalsRepository(
      latency: Duration.zero,
      store: store,
      currentUser: () => null,
    );
    final request = ApprovalRequest(
      id: 'approval-1',
      kind: ActivityKind.withdrawal,
      title: 'Trek permits',
      payee: 'Everest Trek Co',
      description: null,
      amount: Money.rupees(2000),
      requesterMemberId: 'm2',
      requesterName: 'Sita',
      createdAt: DateTime(2026, 11, 9),
      expiresAt: DateTime(2026, 11, 16),
      status: ApprovalStatus.open,
      eligibleCount: 3,
      approveCount: 0,
      rejectCount: 0,
      votesNeeded: 2,
      votes: const [],
      myVote: null,
      isMine: false,
      canVote: true,
      closedAt: null,
      executedTransactionId: null,
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          approvalsProvider.overrideWith((ref) async => [request]),
          approvalsRepositoryProvider.overrideWithValue(repository),
        ],
        child: const MaterialApp(home: ApprovalsScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Trek permits'), findsOneWidget);
    expect(find.text('Withdrawal · Sita'), findsOneWidget);
    expect(find.text('Your vote is needed'), findsOneWidget);
    expect(find.text('Open'), findsNWidgets(2));
  });
}
