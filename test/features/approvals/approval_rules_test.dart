import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/features/approvals/domain/approval_rules.dart';
import 'package:broke_travelers/features/approvals/domain/entities/approval_request.dart';

void main() {
  test('votes needed is strict majority', () {
    expect(
      [for (var eligible = 2; eligible <= 8; eligible++) votesNeeded(eligible)],
      [2, 2, 3, 3, 4, 4, 5],
    );
  });

  test('open status resolves approvals and rejections', () {
    expect(
      resolveOpenStatus(eligible: 3, approvals: 2, rejections: 0),
      ApprovalStatus.approved,
    );
    expect(
      resolveOpenStatus(eligible: 3, approvals: 0, rejections: 2),
      ApprovalStatus.rejected,
    );
    expect(
      resolveOpenStatus(eligible: 4, approvals: 2, rejections: 1),
      ApprovalStatus.open,
    );
  });
}
