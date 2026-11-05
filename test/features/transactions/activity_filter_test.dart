import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/features/transactions/domain/entities/activity_filter.dart';
import 'package:broke_travelers/shared/enums/activity_kind.dart';
import 'package:broke_travelers/shared/enums/payment_status.dart';

void main() {
  group('ActivityFilter', () {
    test('ActivityFilter.none has null properties and isActive false', () {
      const filter = ActivityFilter.none();
      expect(filter.kind, isNull);
      expect(filter.status, isNull);
      expect(filter.isActive, isFalse);
    });

    test('isActive returns true when either kind or status is set', () {
      const kindOnly = ActivityFilter(kind: ActivityKind.contribution);
      expect(kindOnly.isActive, isTrue);

      const statusOnly = ActivityFilter(status: PaymentStatus.verified);
      expect(statusOnly.isActive, isTrue);

      const both = ActivityFilter(
        kind: ActivityKind.expense,
        status: PaymentStatus.rejected,
      );
      expect(both.isActive, isTrue);
    });

    test('equality and hashCode support value comparisons', () {
      const f1 = ActivityFilter(
        kind: ActivityKind.contribution,
        status: PaymentStatus.verified,
      );
      const f2 = ActivityFilter(
        kind: ActivityKind.contribution,
        status: PaymentStatus.verified,
      );
      const f3 = ActivityFilter(
        kind: ActivityKind.expense,
        status: PaymentStatus.verified,
      );

      expect(f1, equals(f2));
      expect(f1.hashCode, equals(f2.hashCode));
      expect(f1, isNot(equals(f3)));
    });

    test('copyWith preserves unset values and updates provided values', () {
      const original = ActivityFilter(
        kind: ActivityKind.contribution,
        status: PaymentStatus.verified,
      );

      final updatedKind = original.copyWith(kind: ActivityKind.expense);
      expect(updatedKind.kind, equals(ActivityKind.expense));
      expect(updatedKind.status, equals(PaymentStatus.verified));

      final updatedStatus = original.copyWith(
        status: PaymentStatus.pendingVerification,
      );
      expect(updatedStatus.kind, equals(ActivityKind.contribution));
      expect(updatedStatus.status, equals(PaymentStatus.pendingVerification));
    });

    test('copyWith can clear fields back to null', () {
      const original = ActivityFilter(
        kind: ActivityKind.contribution,
        status: PaymentStatus.verified,
      );

      // Clearing via clearKind / clearStatus flags
      final clearedKind = original.copyWith(clearKind: true);
      expect(clearedKind.kind, isNull);
      expect(clearedKind.status, equals(PaymentStatus.verified));

      final clearedStatus = original.copyWith(clearStatus: true);
      expect(clearedStatus.kind, equals(ActivityKind.contribution));
      expect(clearedStatus.status, isNull);

      // Clearing via passing null
      final nullKind = original.copyWith(kind: null);
      expect(nullKind.kind, isNull);
      expect(nullKind.status, equals(PaymentStatus.verified));

      final nullStatus = original.copyWith(status: null);
      expect(nullStatus.kind, equals(ActivityKind.contribution));
      expect(nullStatus.status, isNull);
    });
  });
}
