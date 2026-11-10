import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/core/error/group_access_exception.dart';
import 'package:broke_travelers/core/error/report_range_exception.dart';
import 'package:broke_travelers/core/mock/mock_group_store.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_user.dart';
import 'package:broke_travelers/features/reports/data/repositories/mock_reports_repository.dart';
import 'package:broke_travelers/shared/enums/activity_kind.dart';
import 'package:broke_travelers/shared/models/money.dart';

void main() {
  const owner = AuthUser(
    id: 'u-demo',
    name: 'Nirvan',
    email: 'nirvan@example.com',
    groupId: 'g1',
  );

  test('uses the shared store and returns seeded monthly figures', () async {
    final store = MockGroupStore();
    final repository = MockReportsRepository(
      store: store,
      latency: Duration.zero,
      currentUser: () => owner,
      now: () => DateTime(2026, 11, 30),
    );

    final report = await repository.getMonthlyReport(
      groupId: 'g1',
      month: DateTime(2026, 11),
    );

    expect(report.contributions, Money.rupees(2_100));
    expect(report.pending, Money.rupees(700));
    expect(report.closing, Money.rupees(7_300));
  });

  test(
    'rejects unknown groups and ranges without leaking identifiers',
    () async {
      final repository = MockReportsRepository(
        store: MockGroupStore(),
        latency: Duration.zero,
        currentUser: () => owner,
        now: () => DateTime(2026, 11, 30),
      );

      await expectLater(
        repository.getMonthlyReport(
          groupId: 'missing',
          month: DateTime(2026, 11),
        ),
        throwsA(isA<GroupAccessException>()),
      );
      await expectLater(
        repository.getMonthlyReport(groupId: 'g1', month: DateTime(2027, 1)),
        throwsA(isA<ReportRangeException>()),
      );
      expect(
        const GroupAccessException().toString(),
        isNot(contains('missing')),
      );
    },
  );

  test('outflow reports reject contribution kinds', () async {
    final repository = MockReportsRepository(
      store: MockGroupStore(),
      latency: Duration.zero,
      currentUser: () => owner,
      now: () => DateTime(2026, 11, 30),
    );

    await expectLater(
      repository.getOutflowReport(
        groupId: 'g1',
        year: 2026,
        kind: ActivityKind.contribution,
      ),
      throwsA(isA<ReportRangeException>()),
    );
  });
}
