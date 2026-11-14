import 'package:broke_travelers/core/mock/ledger_math.dart';
import 'package:broke_travelers/core/mock/mock_ledger_data.dart';
import 'package:broke_travelers/features/reports/domain/ledger_line.dart';
import 'package:broke_travelers/features/reports/domain/member_line.dart';
import 'package:broke_travelers/features/reports/domain/report_builders.dart';
import 'package:broke_travelers/features/reports/domain/report_entities.dart';
import 'package:broke_travelers/shared/enums/activity_kind.dart';
import 'package:broke_travelers/shared/enums/payment_method.dart';
import 'package:broke_travelers/shared/enums/payment_status.dart';
import 'package:broke_travelers/shared/models/money.dart';

import 'date_serialization.dart';

Map<String, dynamic> buildReportsVectors() {
  // 1. Build the fixed 4-member roster fixture
  final members = [
    ReportMember(
      id: 'm1',
      name: 'Nirvan',
      joinedAt: DateTime(2026, 9, 1),
      leftAt: null,
    ),
    ReportMember(
      id: 'm2',
      name: 'Sita',
      joinedAt: DateTime(2026, 9, 1),
      leftAt: null,
    ),
    ReportMember(
      id: 'm3',
      name: 'Ram',
      joinedAt: DateTime(2026, 9, 1),
      leftAt: null,
    ),
    ReportMember(
      id: 'm4',
      name: 'Hari',
      joinedAt: DateTime(2026, 9, 1),
      leftAt: null,
    ),
  ];

  // 2. Build the entries fixture across Sep-Nov 2026:
  // Includes contributions, interest, expense, reversal, pending, and rejected
  final rawEntries = [
    // September 2026 (4 verified contributions = 2,800 NPR)
    MockLedgerEntry(
      id: 'e01',
      kind: ActivityKind.contribution,
      title: "Nirvan's contribution",
      occurredAt: DateTime(2026, 9, 1),
      magnitudePaisa: 70000,
      status: PaymentStatus.verified,
      memberId: 'm1',
      paymentMethod: PaymentMethod.esewa,
    ),
    MockLedgerEntry(
      id: 'e02',
      kind: ActivityKind.contribution,
      title: "Sita's contribution",
      occurredAt: DateTime(2026, 9, 2),
      magnitudePaisa: 70000,
      status: PaymentStatus.verified,
      memberId: 'm2',
      paymentMethod: PaymentMethod.khalti,
    ),
    MockLedgerEntry(
      id: 'e03',
      kind: ActivityKind.contribution,
      title: "Ram's contribution",
      occurredAt: DateTime(2026, 9, 3),
      magnitudePaisa: 70000,
      status: PaymentStatus.verified,
      memberId: 'm3',
      paymentMethod: PaymentMethod.bankTransfer,
    ),
    MockLedgerEntry(
      id: 'e04',
      kind: ActivityKind.contribution,
      title: "Hari's contribution",
      occurredAt: DateTime(2026, 9, 4),
      magnitudePaisa: 70000,
      status: PaymentStatus.verified,
      memberId: 'm4',
      paymentMethod: PaymentMethod.cash,
    ),

    // October 2026 (4 verified contributions = 2,800, interest = +100, expense = -500)
    MockLedgerEntry(
      id: 'e05',
      kind: ActivityKind.contribution,
      title: "Nirvan's contribution",
      occurredAt: DateTime(2026, 10, 1),
      magnitudePaisa: 70000,
      status: PaymentStatus.verified,
      memberId: 'm1',
      paymentMethod: PaymentMethod.esewa,
    ),
    MockLedgerEntry(
      id: 'e06',
      kind: ActivityKind.contribution,
      title: "Sita's contribution",
      occurredAt: DateTime(2026, 10, 2),
      magnitudePaisa: 70000,
      status: PaymentStatus.verified,
      memberId: 'm2',
      paymentMethod: PaymentMethod.khalti,
    ),
    MockLedgerEntry(
      id: 'e07',
      kind: ActivityKind.contribution,
      title: "Ram's contribution",
      occurredAt: DateTime(2026, 10, 3),
      magnitudePaisa: 70000,
      status: PaymentStatus.verified,
      memberId: 'm3',
      paymentMethod: PaymentMethod.bankTransfer,
    ),
    MockLedgerEntry(
      id: 'e08',
      kind: ActivityKind.contribution,
      title: "Hari's contribution",
      occurredAt: DateTime(2026, 10, 4),
      magnitudePaisa: 70000,
      status: PaymentStatus.verified,
      memberId: 'm4',
      paymentMethod: PaymentMethod.cash,
    ),
    MockLedgerEntry(
      id: 'e09',
      kind: ActivityKind.interest,
      title: 'Bank interest',
      occurredAt: DateTime(2026, 10, 28),
      magnitudePaisa: 10000,
      status: PaymentStatus.verified,
    ),
    MockLedgerEntry(
      id: 'e10',
      kind: ActivityKind.expense,
      title: 'Group dinner',
      occurredAt: DateTime(2026, 10, 30),
      magnitudePaisa: 50000,
      status: PaymentStatus.verified,
    ),

    // November 2026 (Opening 5,200 NPR)
    // 3 verified contributions = 2,100 NPR -> Closing 7,300 NPR
    MockLedgerEntry(
      id: 'e11',
      kind: ActivityKind.contribution,
      title: "Nirvan's contribution",
      occurredAt: DateTime(2026, 11, 1),
      magnitudePaisa: 70000,
      status: PaymentStatus.verified,
      memberId: 'm1',
      paymentMethod: PaymentMethod.esewa,
    ),
    MockLedgerEntry(
      id: 'e12',
      kind: ActivityKind.contribution,
      title: "Sita's contribution",
      occurredAt: DateTime(2026, 11, 2),
      magnitudePaisa: 70000,
      status: PaymentStatus.verified,
      memberId: 'm2',
      paymentMethod: PaymentMethod.khalti,
    ),
    MockLedgerEntry(
      id: 'e13',
      kind: ActivityKind.contribution,
      title: "Ram's contribution",
      occurredAt: DateTime(2026, 11, 3),
      magnitudePaisa: 70000,
      status: PaymentStatus.verified,
      memberId: 'm3',
      paymentMethod: PaymentMethod.bankTransfer,
    ),
    // 1 pending contribution = 700 NPR
    MockLedgerEntry(
      id: 'e14',
      kind: ActivityKind.contribution,
      title: "Hari's contribution",
      occurredAt: DateTime(2026, 11, 4),
      magnitudePaisa: 70000,
      status: PaymentStatus.pendingVerification,
      memberId: 'm4',
      paymentMethod: PaymentMethod.cash,
    ),
    // 1 rejected submission
    MockLedgerEntry(
      id: 'e15',
      kind: ActivityKind.contribution,
      title: "Hari's rejected draft",
      occurredAt: DateTime(2026, 11, 5),
      magnitudePaisa: 70000,
      status: PaymentStatus.rejected,
      memberId: 'm4',
    ),
    // 1 expense and 1 reversal that net to zero
    MockLedgerEntry(
      id: 'e16',
      kind: ActivityKind.expense,
      title: 'Erroneous fee',
      occurredAt: DateTime(2026, 11, 6),
      magnitudePaisa: 20000,
      status: PaymentStatus.verified,
    ),
    MockLedgerEntry(
      id: 'e17',
      kind: ActivityKind.expense,
      title: 'Fee refund reversal',
      occurredAt: DateTime(2026, 11, 7),
      magnitudePaisa: 20000,
      status: PaymentStatus.verified,
      reversesEntryId: 'e16',
    ),
  ];

  // Convert to LedgerLines as repository does
  final lines = rawEntries
      .map(
        (entry) => LedgerLine(
          id: entry.id,
          kind: entry.kind,
          status: entry.status,
          amount: Money.paisa(entry.magnitudePaisa),
          signed: Money.paisa(signedPaisa(entry)),
          occurredAt: entry.occurredAt,
          periodMonth: entry.effectivePeriodMonth,
          memberId: entry.memberId,
          title: entry.title,
          reversesId: entry.reversesEntryId,
        ),
      )
      .toList();

  const expectedPerMember = Money.paisa(70000);
  final cases = <Map<String, dynamic>>[];

  // Helper serializers
  Map<String, dynamic> serializeMonthlyReport(MonthlyReport r) => {
    'closingPaisa': r.closing.paisa,
    'contributionsPaisa': r.contributions.paisa,
    'expectedTotalPaisa': r.expectedTotal.paisa,
    'expensesPaisa': r.expenses.paisa,
    'interestPaisa': r.interest.paisa,
    'month': dateTimeToMap(r.month),
    'obligatedCount': r.obligatedCount,
    'openingPaisa': r.opening.paisa,
    'outstandingPaisa': r.outstanding.paisa,
    'pendingPaisa': r.pending.paisa,
    'verifiedCount': r.verifiedCount,
    'withdrawalsPaisa': r.withdrawals.paisa,
  };

  Map<String, dynamic> serializeMemberReport(MemberReport r) => {
    'expectedTotalPaisa': r.expectedTotal.paisa,
    'month': dateTimeToMap(r.month),
    'outstandingTotalPaisa': r.outstandingTotal.paisa,
    'pendingTotalPaisa': r.pendingTotal.paisa,
    'rows': r.rows
        .map(
          (row) => {
            'expectedPaisa': row.expected.paisa,
            'memberId': row.memberId,
            'name': row.name,
            'outstandingPaisa': row.outstanding.paisa,
            'pendingPaisa': row.pending.paisa,
            'status': row.status.name,
            'verifiedPaisa': row.verified.paisa,
          },
        )
        .toList(),
    'verifiedTotalPaisa': r.verifiedTotal.paisa,
  };

  Map<String, dynamic> serializeAnnualReport(AnnualReport r) => {
    'closingPaisa': r.closing.paisa,
    'contributionsPaisa': r.contributions.paisa,
    'expensesPaisa': r.expenses.paisa,
    'interestPaisa': r.interest.paisa,
    'months': r.months
        .map(
          (m) => {
            'closingPaisa': m.closing.paisa,
            'contributionsPaisa': m.contributions.paisa,
            'expensesPaisa': m.expenses.paisa,
            'interestPaisa': m.interest.paisa,
            'month': dateTimeToMap(m.month),
            'netPaisa': m.net.paisa,
            'withdrawalsPaisa': m.withdrawals.paisa,
          },
        )
        .toList(),
    'netPaisa': r.net.paisa,
    'withdrawalsPaisa': r.withdrawals.paisa,
    'year': r.year,
  };

  Map<String, dynamic> serializeOutflowReport(OutflowReport r) => {
    'kind': r.kind.name,
    'monthTotals': r.monthTotals
        .map(
          (mt) => {
            'month': dateTimeToMap(mt.month),
            'totalPaisa': mt.total.paisa,
          },
        )
        .toList(),
    'rows': r.rows
        .map(
          (row) => {
            'amountPaisa': row.amount.paisa,
            'date': dateTimeToMap(row.date),
            'id': row.id,
            'isReversal': row.isReversal,
            'isReversed': row.isReversed,
            'title': row.title,
          },
        )
        .toList(),
    'totalPaisa': r.total.paisa,
    'year': r.year,
  };

  // Monthly report cases for Sep, Oct, Nov 2026
  for (final m in [9, 10, 11]) {
    final monthDate = DateTime(2026, m, 1);
    final report = buildMonthlyReport(
      lines: lines,
      members: members,
      expectedPerMember: expectedPerMember,
      month: monthDate,
    );
    cases.add({
      'name': 'monthly_report_2026_${m.toString().padLeft(2, '0')}',
      'input': {
        'expectedPerMemberPaisa': expectedPerMember.paisa,
        'month': dateTimeToMap(monthDate),
      },
      'expected': {'report': serializeMonthlyReport(report)},
    });
  }

  // Member report case for Nov 2026
  final novDate = DateTime(2026, 11, 1);
  final memberReport = buildMemberReport(
    lines: lines,
    members: members,
    expectedPerMember: expectedPerMember,
    month: novDate,
  );
  cases.add({
    'name': 'member_report_2026_11',
    'input': {
      'expectedPerMemberPaisa': expectedPerMember.paisa,
      'month': dateTimeToMap(novDate),
    },
    'expected': {'report': serializeMemberReport(memberReport)},
  });

  // Annual report case for 2026
  final annualReport = buildAnnualReport(
    lines: lines,
    year: 2026,
    lastMonth: novDate,
  );
  cases.add({
    'name': 'annual_report_2026',
    'input': {'lastMonth': dateTimeToMap(novDate), 'year': 2026},
    'expected': {'report': serializeAnnualReport(annualReport)},
  });

  // Outflow report cases for expense and withdrawal
  final expenseReport = buildOutflowReport(
    lines: lines,
    year: 2026,
    kind: ActivityKind.expense,
  );
  cases.add({
    'name': 'outflow_report_2026_expense',
    'input': {'kind': ActivityKind.expense.name, 'year': 2026},
    'expected': {'report': serializeOutflowReport(expenseReport)},
  });

  final withdrawalReport = buildOutflowReport(
    lines: lines,
    year: 2026,
    kind: ActivityKind.withdrawal,
  );
  cases.add({
    'name': 'outflow_report_2026_withdrawal',
    'input': {'kind': ActivityKind.withdrawal.name, 'year': 2026},
    'expected': {'report': serializeOutflowReport(withdrawalReport)},
  });

  return {
    'schemaVersion': 1,
    'domain': 'reports',
    'source':
        'lib/features/reports/domain/report_builders.dart:buildMonthlyReport,buildMemberReport,buildAnnualReport,buildOutflowReport',
    'cases': cases,
  };
}
