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

  group('verifiedBalancePaisa', () {
    MockLedgerEntry testEntry({
      required String id,
      required ActivityKind kind,
      required int magnitudePaisa,
      PaymentStatus status = PaymentStatus.verified,
      DateTime? occurredAt,
      String? reversesEntryId,
    }) => MockLedgerEntry(
      id: id,
      kind: kind,
      title: 'Test entry',
      occurredAt: occurredAt ?? DateTime(2026, 10, 15),
      magnitudePaisa: magnitudePaisa,
      status: status,
      reversesEntryId: reversesEntryId,
    );

    test('empty ledger returns 0', () {
      expect(verifiedBalancePaisa(const []), 0);
    });

    test('only pending and rejected entries are ignored', () {
      final entries = [
        testEntry(
          id: 'e1',
          kind: ActivityKind.contribution,
          magnitudePaisa: 70000,
          status: PaymentStatus.pendingVerification,
        ),
        testEntry(
          id: 'e2',
          kind: ActivityKind.contribution,
          magnitudePaisa: 70000,
          status: PaymentStatus.rejected,
        ),
      ];
      expect(verifiedBalancePaisa(entries), 0);
    });

    test('mixed inflows and outflows calculate correct verified net', () {
      final entries = [
        testEntry(
          id: 'e1',
          kind: ActivityKind.contribution,
          magnitudePaisa: 70000,
        ), // +700
        testEntry(
          id: 'e2',
          kind: ActivityKind.interest,
          magnitudePaisa: 10000,
        ), // +100
        testEntry(
          id: 'e3',
          kind: ActivityKind.expense,
          magnitudePaisa: 20000,
        ), // -200
        testEntry(
          id: 'e4',
          kind: ActivityKind.withdrawal,
          magnitudePaisa: 15000,
        ), // -150
        testEntry(
          id: 'e5',
          kind: ActivityKind.contribution,
          magnitudePaisa: 70000,
          status: PaymentStatus.pendingVerification,
        ), // ignored
      ];
      expect(
        verifiedBalancePaisa(entries),
        45000,
      ); // 70000 + 10000 - 20000 - 15000 = 45000
    });

    test('reversal entries correctly invert sign of reversed entries', () {
      final entries = [
        testEntry(
          id: 'e1',
          kind: ActivityKind.contribution,
          magnitudePaisa: 50000,
        ), // +500
        testEntry(
          id: 'e2',
          kind: ActivityKind.expense,
          magnitudePaisa: 20000,
        ), // -200
        testEntry(
          id: 'e3',
          kind: ActivityKind.expense,
          magnitudePaisa: 20000,
          reversesEntryId: 'e2',
        ), // +200 (reversal of expense)
      ];
      expect(verifiedBalancePaisa(entries), 50000);
    });

    test(
      'asOf at end of day boundary (23:59:59 included, next day excluded)',
      () {
        final entries = [
          testEntry(
            id: 'e1',
            kind: ActivityKind.contribution,
            magnitudePaisa: 10000,
            occurredAt: DateTime(2026, 10, 31, 23, 59, 59),
          ),
          testEntry(
            id: 'e2',
            kind: ActivityKind.contribution,
            magnitudePaisa: 20000,
            occurredAt: DateTime(2026, 11, 1, 0, 0, 0),
          ),
        ];
        expect(
          verifiedBalancePaisa(entries, asOf: DateTime(2026, 10, 31)),
          10000,
        );
        expect(
          verifiedBalancePaisa(
            entries,
            asOf: DateTime(2026, 10, 31, 23, 59, 59),
          ),
          10000,
        );
        expect(
          verifiedBalancePaisa(entries, asOf: DateTime(2026, 11, 1)),
          30000,
        );
      },
    );

    test('entry exactly at asOf is included', () {
      final at = DateTime(2026, 10, 15, 12, 30);
      final entries = [
        testEntry(
          id: 'e1',
          kind: ActivityKind.contribution,
          magnitudePaisa: 10000,
          occurredAt: at,
        ),
      ];
      expect(verifiedBalancePaisa(entries, asOf: at), 10000);
    });

    test('negative result is returned as-is (posting guard is separate)', () {
      final entries = [
        testEntry(id: 'e1', kind: ActivityKind.expense, magnitudePaisa: 50000),
      ];
      expect(verifiedBalancePaisa(entries), -50000);
    });
  });
}
