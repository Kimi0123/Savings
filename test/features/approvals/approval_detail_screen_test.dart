import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/features/approvals/domain/entities/approval_request.dart';
import 'package:broke_travelers/features/approvals/presentation/providers/approvals_providers.dart';
import 'package:broke_travelers/features/approvals/presentation/screens/approval_detail_screen.dart';
import 'package:broke_travelers/features/profile/data/repositories/mock_profile_repository.dart';
import 'package:broke_travelers/features/profile/presentation/providers/profile_providers.dart';
import 'package:broke_travelers/shared/enums/activity_kind.dart';
import 'package:broke_travelers/shared/models/money.dart';

import '../../helpers/test_app.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_state.dart';

void main() {
  testWidgets('shows request summary and vote actions', (tester) async {
    final request = ApprovalRequest(
      id: 'approval-1',
      kind: ActivityKind.expense,
      title: 'Group dinner',
      payee: 'Restaurant',
      description: 'Dinner',
      amount: Money.rupees(500),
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
          ...testAuthOverrides(
            fixedState: const Authenticated(kDefaultTestAuthUser),
          ),
          profileRepositoryProvider.overrideWithValue(
            MockProfileRepository(latency: Duration.zero),
          ),
          approvalProvider('approval-1').overrideWith((ref) async => request),
        ],
        child: const MaterialApp(
          home: ApprovalDetailScreen(requestId: 'approval-1'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Group dinner'), findsOneWidget);
    expect(find.text('Approve'), findsOneWidget);
    expect(find.text('Reject'), findsOneWidget);
    expect(find.textContaining('2 needed of 3 eligible'), findsOneWidget);
  });
}
