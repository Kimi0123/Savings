// ignore_for_file: prefer_const_constructors

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

import 'package:broke_travelers/features/profile/domain/entities/user_profile.dart';
import 'package:broke_travelers/features/profile/presentation/providers/profile_providers.dart';
import 'package:broke_travelers/features/reports/domain/reconciliation.dart';
import 'package:broke_travelers/features/reports/domain/report_entities.dart';
import 'package:broke_travelers/features/reports/presentation/providers/reports_providers.dart';
import 'package:broke_travelers/features/reports/presentation/screens/annual_report_screen.dart';
import 'package:broke_travelers/features/reports/presentation/screens/member_report_screen.dart';
import 'package:broke_travelers/features/reports/presentation/screens/monthly_report_screen.dart';
import 'package:broke_travelers/features/reports/presentation/screens/outflow_report_screen.dart';
import 'package:broke_travelers/features/reports/presentation/screens/reconciliation_screen.dart';
import 'package:broke_travelers/features/reports/presentation/screens/reports_screen.dart';
import 'package:broke_travelers/shared/enums/activity_kind.dart';
import 'package:broke_travelers/shared/enums/group_role.dart';
import 'package:broke_travelers/shared/enums/payment_status.dart';
import 'package:broke_travelers/shared/models/money.dart';

Widget harness(Widget child, List<Override> overrides) => ProviderScope(
  overrides: overrides,
  child: MaterialApp(home: child),
);

void main() {
  final months = [DateTime(2026, 9), DateTime(2026, 10), DateTime(2026, 11)];

  testWidgets('reports hub shows six report cards', (tester) async {
    await tester.pumpWidget(
      harness(const ReportsScreen(), [
        reconciliationsProvider.overrideWith((ref) async => const []),
      ]),
    );
    await tester.pump();
    expect(find.text('Monthly report'), findsOneWidget);
    expect(find.text('Member-wise report'), findsOneWidget);
    expect(find.text('Annual savings'), findsOneWidget);
    expect(find.text('Expense report'), findsOneWidget);
    expect(find.text('Withdrawal report'), findsOneWidget);
    expect(find.text('Bank reconciliation'), findsOneWidget);
  });

  testWidgets('monthly report shows seeded-style balance and pending note', (
    tester,
  ) async {
    final report = MonthlyReport(
      month: months.last,
      opening: Money.rupees(5200),
      contributions: Money.rupees(2100),
      interest: Money.zero(),
      expenses: Money.zero(),
      withdrawals: Money.zero(),
      closing: Money.rupees(7300),
      pending: Money.rupees(700),
      obligatedCount: 4,
      verifiedCount: 3,
      expectedTotal: Money.rupees(2800),
      outstanding: Money.rupees(700),
    );
    await tester.pumpWidget(
      harness(const MonthlyReportScreen(), [
        reportMonthsProvider.overrideWith((ref) async => months),
        monthlyReportProvider.overrideWith((ref, _) async => report),
      ]),
    );
    await tester.pumpAndSettle();
    expect(find.text('Opening balance'), findsOneWidget);
    expect(find.text('NPR 5,200'), findsOneWidget);
    expect(find.text('NPR 7,300'), findsOneWidget);
    expect(find.text('Not included in verified balance'), findsOneWidget);
    expect(find.text('3 of 4'), findsOneWidget);
  });

  testWidgets('member report renders rows and totals', (tester) async {
    final report = MemberReport(
      month: months.last,
      rows: [
        MemberReportRow(
          memberId: 'm1',
          name: 'Hari',
          expected: Money.rupees(700),
          verified: Money.zero(),
          pending: Money.rupees(700),
          outstanding: Money.rupees(700),
          status: PaymentStatus.pendingVerification,
        ),
      ],
      expectedTotal: Money.rupees(700),
      verifiedTotal: Money.zero(),
      pendingTotal: Money.rupees(700),
      outstandingTotal: Money.rupees(700),
    );
    await tester.pumpWidget(
      harness(const MemberReportScreen(), [
        reportMonthsProvider.overrideWith((ref) async => months),
        memberReportProvider.overrideWith((ref, _) async => report),
      ]),
    );
    await tester.pumpAndSettle();
    expect(find.text('Hari'), findsOneWidget);
    expect(find.textContaining('Totals:'), findsOneWidget);
    expect(find.text('Pending verification'), findsOneWidget);
  });

  testWidgets('annual report renders summary and chart semantics', (
    tester,
  ) async {
    final report = AnnualReport(
      year: 2026,
      months: [
        AnnualMonthRow(
          month: DateTime(2026, 9),
          contributions: Money.rupees(2800),
          interest: Money.zero(),
          expenses: Money.zero(),
          withdrawals: Money.zero(),
          net: Money.rupees(2800),
          closing: Money.rupees(2800),
        ),
        AnnualMonthRow(
          month: DateTime(2026, 10),
          contributions: Money.rupees(2800),
          interest: Money.rupees(100),
          expenses: Money.rupees(500),
          withdrawals: Money.zero(),
          net: Money.rupees(2400),
          closing: Money.rupees(5200),
        ),
        AnnualMonthRow(
          month: DateTime(2026, 11),
          contributions: Money.rupees(2100),
          interest: Money.zero(),
          expenses: Money.zero(),
          withdrawals: Money.zero(),
          net: Money.rupees(2100),
          closing: Money.rupees(7300),
        ),
      ],
      contributions: Money.rupees(7700),
      interest: Money.rupees(100),
      expenses: Money.rupees(500),
      withdrawals: Money.zero(),
      net: Money.rupees(7300),
      closing: Money.rupees(7300),
    );
    await tester.pumpWidget(
      harness(const AnnualReportScreen(), [
        reportYearsProvider.overrideWith((ref) async => [DateTime(2026)]),
        annualReportProvider.overrideWith((ref, _) async => report),
      ]),
    );
    await tester.pumpAndSettle();
    expect(find.text('2026 summary'), findsOneWidget);
    expect(find.text('Closing balance by month'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('September')), findsOneWidget);
    expect(
      annualChartTooltipText(report.months.first),
      'September 2026\nNPR 2,800',
    );
  });

  testWidgets('outflow report shows rows and reversal labels', (tester) async {
    final report = OutflowReport(
      year: 2026,
      kind: ActivityKind.expense,
      rows: [
        OutflowRow(
          id: 'expense-1',
          title: 'Group dinner',
          date: DateTime(2026, 10, 4),
          amount: Money.rupees(500),
          isReversed: false,
          isReversal: false,
        ),
      ],
      total: Money.rupees(500),
      monthTotals: const [],
    );
    await tester.pumpWidget(
      harness(const OutflowReportScreen(kind: ActivityKind.expense), [
        reportYearsProvider.overrideWith((ref) async => [DateTime(2026)]),
        outflowReportProvider.overrideWith((ref, _) async => report),
      ]),
    );
    await tester.pumpAndSettle();
    expect(find.text('Group dinner'), findsOneWidget);
    expect(find.text('-NPR 500'), findsOneWidget);
  });

  testWidgets(
    'reconciliation history shows matched status and treasurer action',
    (tester) async {
      final profile = UserProfile(
        name: 'Nirvan',
        roles: const {GroupRole.owner, GroupRole.treasurer},
        groupName: 'Himalayan Crew',
        monthlyContribution: Money.rupees(700),
        dueDay: 5,
        memberCount: 4,
        memberSince: DateTime(2026, 9),
      );
      final item = Reconciliation(
        id: 'r1',
        statementDate: DateTime(2026, 10, 31),
        bankBalance: Money.rupees(5200),
        recordedBalance: Money.rupees(5200),
        difference: Money.zero(),
        note: null,
        recordedByName: 'Nirvan',
        recordedAt: DateTime(2026, 11, 1),
      );
      await tester.pumpWidget(
        harness(const ReconciliationScreen(), [
          profileProvider.overrideWith((ref) async => profile),
          reconciliationsProvider.overrideWith((ref) async => [item]),
        ]),
      );
      await tester.pumpAndSettle();
      expect(find.text('Matched'), findsOneWidget);
      expect(find.text('Record reconciliation'), findsOneWidget);
      expect(find.text('Bank balance: NPR 5,200'), findsOneWidget);
    },
  );
}
