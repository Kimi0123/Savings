import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/core/mock/mock_group_store.dart';
import 'package:broke_travelers/core/mock/mock_ledger_data.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_user.dart';
import 'package:broke_travelers/features/group/data/repositories/mock_invitations_repository.dart';
import 'package:broke_travelers/shared/enums/payment_method.dart';

void main() {
  test('deep-copies payment submission seed records per store', () {
    final seed = [
      MockPaymentSubmission(
        id: 'payment-1',
        groupId: 'g1',
        ledgerEntryId: 'p-1',
        memberId: 'm1',
        method: PaymentMethod.cash,
        reference: null,
        note: null,
        submittedAt: DateTime(2026, 11, 8),
        reviewedByUserId: 'u-reviewer',
        reviewedAt: DateTime(2026, 11, 9),
        rejectionReason: MockRejectionReason.wrongAmount,
        rejectionNote: 'Mismatch',
      ),
    ];
    final storeA = MockGroupStore(submissions: seed);
    final storeB = MockGroupStore(submissions: seed);

    expect(storeA.submissions.single, isNot(same(seed.single)));
    expect(storeA.submissions.single.reviewedByUserId, 'u-reviewer');
    expect(storeA.submissions.single.reviewedAt, DateTime(2026, 11, 9));
    expect(
      storeA.submissions.single.rejectionReason,
      MockRejectionReason.wrongAmount,
    );
    expect(storeA.submissions.single.rejectionNote, 'Mismatch');
    storeA.submissions.clear();
    expect(seed, hasLength(1));
    expect(storeB.submissions, hasLength(1));
  });

  test(
    'stores deep-copy defaults and isolate roster and invitation mutation',
    () async {
      final storeA = MockGroupStore();
      final storeB = MockGroupStore();
      storeA.submissions.add(
        MockPaymentSubmission(
          id: 'payment-1',
          groupId: 'g1',
          ledgerEntryId: 'p-1',
          memberId: 'm1',
          method: PaymentMethod.cash,
          reference: null,
          note: null,
          submittedAt: DateTime(2026, 11, 8),
        ),
      );
      const joiner = AuthUser(
        id: 'u-isolated',
        name: 'Isla',
        email: 'i@example.com',
      );
      final invitations = MockInvitationsRepository(
        store: storeA,
        currentUser: () => joiner,
        now: () => DateTime(2026, 11, 10),
        latency: Duration.zero,
      );

      await invitations.acceptInvitation(code: 'HIMA2345');

      expect(storeA.groups['g1']!.roster, hasLength(5));
      expect(storeB.groups['g1']!.roster, hasLength(4));
      expect(MockGroupStore().groups['g1']!.roster, hasLength(4));
      expect(kMockGroups['g1']!.roster, hasLength(4));
      expect(
        () => kMockGroups['g1']!.roster.add(kMockGroups['g1']!.roster.first),
        throwsUnsupportedError,
      );
      expect(storeA.invitations.single.status, MockInvitationStatus.accepted);
      expect(storeB.invitations.single.status, MockInvitationStatus.pending);
      expect(storeA.submissions, hasLength(1));
      expect(storeB.submissions, isEmpty);
    },
  );
}
