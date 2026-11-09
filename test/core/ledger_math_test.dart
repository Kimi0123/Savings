import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/core/mock/ledger_math.dart';
import 'package:broke_travelers/core/mock/mock_ledger_data.dart';
import 'package:broke_travelers/shared/enums/activity_kind.dart';
import 'package:broke_travelers/shared/enums/payment_status.dart';

void main() {
  MockLedgerEntry entry(ActivityKind kind, {String? reversesEntryId}) =>
      MockLedgerEntry(
        id: 'entry',
        kind: kind,
        title: 'Entry',
        occurredAt: DateTime(2026, 11),
        magnitudePaisa: 100,
        status: PaymentStatus.verified,
        reversesEntryId: reversesEntryId,
      );

  test('signedPaisa applies activity and reversal signs', () {
    expect(signedPaisa(entry(ActivityKind.interest)), 100);
    expect(signedPaisa(entry(ActivityKind.expense)), -100);
    expect(signedPaisa(entry(ActivityKind.withdrawal)), -100);
    expect(
      signedPaisa(entry(ActivityKind.expense, reversesEntryId: 'original')),
      100,
    );
    expect(
      signedPaisa(entry(ActivityKind.interest, reversesEntryId: 'original')),
      -100,
    );
    expect(signedPaisa(entry(ActivityKind.contribution)), 100);
  });
}
