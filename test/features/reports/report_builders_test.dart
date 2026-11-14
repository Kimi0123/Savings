import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/core/mock/mock_ledger_data.dart';
import 'package:broke_travelers/core/mock/obligation_status.dart';
import 'package:broke_travelers/features/reports/domain/ledger_line.dart';
import 'package:broke_travelers/features/reports/domain/member_line.dart';
import 'package:broke_travelers/features/reports/domain/report_builders.dart';
import 'package:broke_travelers/shared/enums/activity_kind.dart';
import 'package:broke_travelers/shared/enums/payment_status.dart';
import 'package:broke_travelers/shared/models/money.dart';

LedgerLine line({
  required String id,
  required ActivityKind kind,
  required int rupees,
  required DateTime occurredAt,
  PaymentStatus status = PaymentStatus.verified,
  DateTime? periodMonth,
  String? memberId,
  String? reversesId,
  String title = 'Entry',
  int? signedPaisa,
}) => LedgerLine(
  id: id,
  kind: kind,
  status: status,
  amount: Money.rupees(rupees),
  signed: Money.paisa(signedPaisa ?? rupees * 100),
  occurredAt: occurredAt,
  periodMonth: periodMonth,
  memberId: memberId,
  title: title,
  reversesId: reversesId,
);

void main() {
  final september = DateTime(2026, 9);
  final october = DateTime(2026, 10);

  test('monthly report uses effective period for contributions', () {
    final lines = [
      line(
        id: 'c1',
        kind: ActivityKind.contribution,
        rupees: 700,
        occurredAt: october,
        periodMonth: september,
        memberId: 'm1',
      ),
      line(
        id: 'i1',
        kind: ActivityKind.interest,
        rupees: 100,
        occurredAt: october,
        signedPaisa: 10000,
      ),
    ];
    final report = buildMonthlyReport(
      lines: lines,
      members: [
        // ignore: prefer_const_constructors
        ReportMember(
          id: 'm1',
          name: 'Sita',
          joinedAt: DateTime(2026, 8),
          leftAt: null,
        ),
      ],
      expectedPerMember: Money.rupees(700),
      month: september,
    );

    expect(report.contributions, Money.rupees(700));
    expect(report.interest, const Money.zero());
    expect(report.expectedTotal, Money.rupees(700));
    expect(report.verifiedCount, 1);
  });

  test('member report separates pending and outstanding amounts', () {
    final report = buildMemberReport(
      lines: [
        line(
          id: 'pending',
          kind: ActivityKind.contribution,
          rupees: 700,
          occurredAt: october,
          memberId: 'm1',
          status: PaymentStatus.pendingVerification,
        ),
      ],
      members: [
        // ignore: prefer_const_constructors
        ReportMember(
          id: 'm1',
          name: 'Sita',
          joinedAt: DateTime(2026, 8),
          leftAt: null,
        ),
      ],
      expectedPerMember: Money.rupees(700),
      month: october,
    );

    expect(report.pendingTotal, Money.rupees(700));
    expect(report.verifiedTotal, const Money.zero());
    expect(report.outstandingTotal, Money.rupees(700));
    expect(report.rows.single.status, PaymentStatus.pendingVerification);
  });

  test('member leaving before the month is not obligated', () {
    final report = buildMemberReport(
      lines: const [],
      members: [
        // ignore: prefer_const_constructors
        ReportMember(
          id: 'm1',
          name: 'Sita',
          joinedAt: DateTime(2026, 1),
          leftAt: DateTime(2026, 9, 30),
        ),
      ],
      expectedPerMember: Money.rupees(700),
      month: october,
    );

    expect(report.rows, isEmpty);
  });

  test('outflow report nets a reversal and preserves row metadata', () {
    final rows = [
      line(
        id: 'expense',
        kind: ActivityKind.expense,
        rupees: 500,
        occurredAt: october,
        signedPaisa: -50000,
        title: 'Supplies',
      ),
      line(
        id: 'reversal',
        kind: ActivityKind.expense,
        rupees: 500,
        occurredAt: DateTime(2026, 11),
        signedPaisa: 50000,
        reversesId: 'expense',
        title: 'Reversal',
      ),
    ];
    final report = buildOutflowReport(
      lines: rows,
      year: 2026,
      kind: ActivityKind.expense,
    );

    expect(report.total, const Money.zero());
    final original = report.rows.firstWhere((row) => row.id == 'expense');
    expect(original.isReversed, isTrue);
    expect(original.title, 'Supplies');
  });

  test('balance as of excludes later and pending entries', () {
    final balance = balanceAsOf(
      lines: [
        line(
          id: 'received',
          kind: ActivityKind.contribution,
          rupees: 700,
          occurredAt: september,
          memberId: 'm1',
        ),
        line(
          id: 'pending',
          kind: ActivityKind.contribution,
          rupees: 700,
          occurredAt: october,
          memberId: 'm1',
          status: PaymentStatus.pendingVerification,
        ),
        line(
          id: 'later',
          kind: ActivityKind.expense,
          rupees: 100,
          occurredAt: DateTime(2026, 11),
          signedPaisa: -10000,
        ),
      ],
      endOfDayInclusive: DateTime(2026, 10, 31, 23, 59, 59),
    );

    expect(balance, Money.rupees(700));
  });

  group('report builders and deriveObligationStatus consistency', () {
    final member = ReportMember(
      id: 'm1',
      name: 'Test Member',
      joinedAt: DateTime(2026, 1, 1),
      leftAt: null,
    );
    final targetMonth = DateTime(2026, 10);
    final anchor = DateTime(2026, 11);

    void verifyStatusAlignment({
      required List<LedgerLine> lines,
      required List<MockLedgerEntry> mockEntries,
      required PaymentStatus expectedStatus,
      DateTime? month,
    }) {
      final period = month ?? targetMonth;
      final derived = deriveObligationStatus(
        entries: mockEntries,
        memberId: member.id,
        periodStart: period,
        anchorPeriodStart: anchor,
      );
      final memberReport = buildMemberReport(
        lines: lines,
        members: [member],
        expectedPerMember: Money.rupees(700),
        month: period,
        anchorMonth: anchor,
      );
      final monthlyReport = buildMonthlyReport(
        lines: lines,
        members: [member],
        expectedPerMember: Money.rupees(700),
        month: period,
        anchorMonth: anchor,
      );

      expect(derived, expectedStatus);
      expect(memberReport.rows.single.status, expectedStatus);
      expect(
        monthlyReport.verifiedCount,
        expectedStatus == PaymentStatus.verified ? 1 : 0,
      );
    }

    test('pending only', () {
      final lines = [
        line(
          id: 'c1',
          kind: ActivityKind.contribution,
          rupees: 700,
          occurredAt: DateTime(2026, 10, 5),
          memberId: member.id,
          status: PaymentStatus.pendingVerification,
        ),
      ];
      final mockEntries = [
        MockLedgerEntry(
          id: 'c1',
          kind: ActivityKind.contribution,
          title: 'Entry',
          occurredAt: DateTime(2026, 10, 5),
          magnitudePaisa: 70000,
          status: PaymentStatus.pendingVerification,
          memberId: member.id,
        ),
      ];
      verifyStatusAlignment(
        lines: lines,
        mockEntries: mockEntries,
        expectedStatus: PaymentStatus.pendingVerification,
      );
    });

    test('verified only', () {
      final lines = [
        line(
          id: 'c1',
          kind: ActivityKind.contribution,
          rupees: 700,
          occurredAt: DateTime(2026, 10, 5),
          memberId: member.id,
          status: PaymentStatus.verified,
        ),
      ];
      final mockEntries = [
        MockLedgerEntry(
          id: 'c1',
          kind: ActivityKind.contribution,
          title: 'Entry',
          occurredAt: DateTime(2026, 10, 5),
          magnitudePaisa: 70000,
          status: PaymentStatus.verified,
          memberId: member.id,
        ),
      ];
      verifyStatusAlignment(
        lines: lines,
        mockEntries: mockEntries,
        expectedStatus: PaymentStatus.verified,
      );
    });

    test('pending then verified (latest submission wins)', () {
      final lines = [
        line(
          id: 'c1',
          kind: ActivityKind.contribution,
          rupees: 700,
          occurredAt: DateTime(2026, 10, 2),
          memberId: member.id,
          status: PaymentStatus.pendingVerification,
        ),
        line(
          id: 'c2',
          kind: ActivityKind.contribution,
          rupees: 700,
          occurredAt: DateTime(2026, 10, 6),
          memberId: member.id,
          status: PaymentStatus.verified,
        ),
      ];
      final mockEntries = [
        MockLedgerEntry(
          id: 'c1',
          kind: ActivityKind.contribution,
          title: 'Entry 1',
          occurredAt: DateTime(2026, 10, 2),
          magnitudePaisa: 70000,
          status: PaymentStatus.pendingVerification,
          memberId: member.id,
        ),
        MockLedgerEntry(
          id: 'c2',
          kind: ActivityKind.contribution,
          title: 'Entry 2',
          occurredAt: DateTime(2026, 10, 6),
          magnitudePaisa: 70000,
          status: PaymentStatus.verified,
          memberId: member.id,
        ),
      ];
      verifyStatusAlignment(
        lines: lines,
        mockEntries: mockEntries,
        expectedStatus: PaymentStatus.verified,
      );
    });

    test('rejected then pending (latest submission determines status)', () {
      final lines = [
        line(
          id: 'c1',
          kind: ActivityKind.contribution,
          rupees: 700,
          occurredAt: DateTime(2026, 10, 2),
          memberId: member.id,
          status: PaymentStatus.rejected,
        ),
        line(
          id: 'c2',
          kind: ActivityKind.contribution,
          rupees: 700,
          occurredAt: DateTime(2026, 10, 7),
          memberId: member.id,
          status: PaymentStatus.pendingVerification,
        ),
      ];
      final mockEntries = [
        MockLedgerEntry(
          id: 'c1',
          kind: ActivityKind.contribution,
          title: 'Rejected',
          occurredAt: DateTime(2026, 10, 2),
          magnitudePaisa: 70000,
          status: PaymentStatus.rejected,
          memberId: member.id,
        ),
        MockLedgerEntry(
          id: 'c2',
          kind: ActivityKind.contribution,
          title: 'Pending',
          occurredAt: DateTime(2026, 10, 7),
          magnitudePaisa: 70000,
          status: PaymentStatus.pendingVerification,
          memberId: member.id,
        ),
      ];
      verifyStatusAlignment(
        lines: lines,
        mockEntries: mockEntries,
        expectedStatus: PaymentStatus.pendingVerification,
      );
    });

    test(
      'multiple submissions in one period (rejected then pending then verified)',
      () {
        final lines = [
          line(
            id: 'c1',
            kind: ActivityKind.contribution,
            rupees: 700,
            occurredAt: DateTime(2026, 10, 1),
            memberId: member.id,
            status: PaymentStatus.rejected,
          ),
          line(
            id: 'c2',
            kind: ActivityKind.contribution,
            rupees: 700,
            occurredAt: DateTime(2026, 10, 5),
            memberId: member.id,
            status: PaymentStatus.pendingVerification,
          ),
          line(
            id: 'c3',
            kind: ActivityKind.contribution,
            rupees: 700,
            occurredAt: DateTime(2026, 10, 8),
            memberId: member.id,
            status: PaymentStatus.verified,
          ),
        ];
        final mockEntries = [
          MockLedgerEntry(
            id: 'c1',
            kind: ActivityKind.contribution,
            title: 'Rejected',
            occurredAt: DateTime(2026, 10, 1),
            magnitudePaisa: 70000,
            status: PaymentStatus.rejected,
            memberId: member.id,
          ),
          MockLedgerEntry(
            id: 'c2',
            kind: ActivityKind.contribution,
            title: 'Pending',
            occurredAt: DateTime(2026, 10, 5),
            magnitudePaisa: 70000,
            status: PaymentStatus.pendingVerification,
            memberId: member.id,
          ),
          MockLedgerEntry(
            id: 'c3',
            kind: ActivityKind.contribution,
            title: 'Verified',
            occurredAt: DateTime(2026, 10, 8),
            magnitudePaisa: 70000,
            status: PaymentStatus.verified,
            memberId: member.id,
          ),
        ];
        verifyStatusAlignment(
          lines: lines,
          mockEntries: mockEntries,
          expectedStatus: PaymentStatus.verified,
        );
      },
    );

    test('overdue (month before anchor, no entries)', () {
      verifyStatusAlignment(
        lines: const [],
        mockEntries: const [],
        expectedStatus: PaymentStatus.overdue,
        month: DateTime(2026, 10),
      );
    });

    test('future period (month after anchor, no entries)', () {
      verifyStatusAlignment(
        lines: const [],
        mockEntries: const [],
        expectedStatus: PaymentStatus.notSubmitted,
        month: DateTime(2026, 12),
      );
    });
  });
}
