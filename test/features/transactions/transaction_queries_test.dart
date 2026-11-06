import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/features/transactions/domain/entities/activity_filter.dart';
import 'package:broke_travelers/features/transactions/domain/entities/transaction_record.dart';
import 'package:broke_travelers/features/transactions/domain/transaction_queries.dart';
import 'package:broke_travelers/shared/enums/activity_kind.dart';
import 'package:broke_travelers/shared/enums/payment_status.dart';
import 'package:broke_travelers/shared/models/money.dart';

TransactionRecord _createRecord({
  required String id,
  required ActivityKind kind,
  required DateTime occurredAt,
  required PaymentStatus status,
  int paisa = 70000,
}) {
  return TransactionRecord(
    id: id,
    kind: kind,
    title: 'Tx $id',
    occurredAt: occurredAt,
    amount: Money.paisa(paisa),
    status: status,
  );
}

void main() {
  group('TransactionQueries', () {
    final tx1 = _createRecord(
      id: 'tx1',
      kind: ActivityKind.contribution,
      occurredAt: DateTime(2026, 11, 4),
      status: PaymentStatus.pendingVerification,
    );
    final tx2 = _createRecord(
      id: 'tx2',
      kind: ActivityKind.contribution,
      occurredAt: DateTime(2026, 11, 1),
      status: PaymentStatus.verified,
    );
    final tx3 = _createRecord(
      id: 'tx3',
      kind: ActivityKind.expense,
      occurredAt: DateTime(2026, 10, 30),
      status: PaymentStatus.verified,
    );
    final tx4 = _createRecord(
      id: 'tx4',
      kind: ActivityKind.interest,
      occurredAt: DateTime(2026, 10, 28),
      status: PaymentStatus.verified,
    );
    final tx5 = _createRecord(
      id: 'tx5',
      kind: ActivityKind.withdrawal,
      occurredAt: DateTime(2026, 9, 15),
      status: PaymentStatus.rejected,
    );

    final allItems = [tx1, tx2, tx3, tx4, tx5];

    group('applyActivityFilter', () {
      test('none filter preserves all items and original order', () {
        final result = applyActivityFilter(
          allItems,
          const ActivityFilter.none(),
        );
        expect(result, equals(allItems));
      });

      test('kind-only filter preserves order', () {
        final result = applyActivityFilter(
          allItems,
          const ActivityFilter(kind: ActivityKind.contribution),
        );
        expect(result, equals([tx1, tx2]));
      });

      test('status-only filter preserves order', () {
        final result = applyActivityFilter(
          allItems,
          const ActivityFilter(status: PaymentStatus.verified),
        );
        expect(result, equals([tx2, tx3, tx4]));
      });

      test('combined kind and status filter narrows accurately', () {
        final result = applyActivityFilter(
          allItems,
          const ActivityFilter(
            kind: ActivityKind.contribution,
            status: PaymentStatus.pendingVerification,
          ),
        );
        expect(result, equals([tx1]));
      });

      test('filter with no matches returns empty list', () {
        final result = applyActivityFilter(
          allItems,
          const ActivityFilter(
            kind: ActivityKind.expense,
            status: PaymentStatus.rejected,
          ),
        );
        expect(result, isEmpty);
      });
    });

    group('groupByMonth', () {
      test('empty list returns empty groups', () {
        final groups = groupByMonth([]);
        expect(groups, isEmpty);
      });

      test('groups items by month newest first and items newest first', () {
        final groups = groupByMonth([tx5, tx4, tx3, tx2, tx1]);

        expect(groups.length, equals(3));

        // Group 1: November 2026
        expect(groups[0].month, equals(DateTime(2026, 11)));
        expect(groups[0].items.map((i) => i.id).toList(), ['tx1', 'tx2']);

        // Group 2: October 2026
        expect(groups[1].month, equals(DateTime(2026, 10)));
        expect(groups[1].items.map((i) => i.id).toList(), ['tx3', 'tx4']);

        // Group 3: September 2026
        expect(groups[2].month, equals(DateTime(2026, 9)));
        expect(groups[2].items.map((i) => i.id).toList(), ['tx5']);
      });
    });
  });
}
