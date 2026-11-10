import '../../../shared/enums/activity_kind.dart';
import '../../../shared/enums/payment_status.dart';
import '../../../shared/models/money.dart';
import 'ledger_line.dart';
import 'member_line.dart';
import 'report_entities.dart';

DateTime _month(DateTime value) => DateTime(value.year, value.month);
DateTime _next(DateTime value) => DateTime(value.year, value.month + 1);
DateTime _end(DateTime value) =>
    DateTime(value.year, value.month + 1, 0, 23, 59, 59, 999, 999);

Money _money(int paisa) => Money.paisa(paisa);
int _sum(Iterable<LedgerLine> lines) =>
    lines.fold(0, (total, line) => total + line.signed.paisa);

/// Returns the verified balance at the inclusive end of a date.
Money balanceAsOf({
  required List<LedgerLine> lines,
  required DateTime endOfDayInclusive,
}) => _money(
  lines
      .where(
        (line) =>
            line.isVerified && !line.occurredAt.isAfter(endOfDayInclusive),
      )
      .fold(0, (total, line) => total + line.signed.paisa),
);

List<LedgerLine> _verifiedInMonth(List<LedgerLine> lines, DateTime month) {
  final start = _month(month);
  final end = _next(start);
  return lines.where((line) {
    final date = line.occurredAt;
    return line.isVerified && !date.isBefore(start) && date.isBefore(end);
  }).toList();
}

List<LedgerLine> _contributionsForPeriod(
  List<LedgerLine> lines,
  DateTime month,
) => lines.where((line) {
  final period = _month(line.periodMonth ?? line.occurredAt);
  return line.kind == ActivityKind.contribution &&
      line.isVerified &&
      period == _month(month);
}).toList();

PaymentStatus _statusFor({
  required List<LedgerLine> lines,
  required ReportMember member,
  required DateTime month,
  required DateTime anchorMonth,
}) {
  final matching = lines.where(
    (line) =>
        line.kind == ActivityKind.contribution &&
        line.memberId == member.id &&
        _month(line.periodMonth ?? line.occurredAt) == _month(month),
  );
  if (matching.any((line) => line.status == PaymentStatus.verified)) {
    return PaymentStatus.verified;
  }
  if (matching.any(
    (line) => line.status == PaymentStatus.pendingVerification,
  )) {
    return PaymentStatus.pendingVerification;
  }
  if (matching.any((line) => line.status == PaymentStatus.rejected)) {
    return PaymentStatus.rejected;
  }
  return _month(month).isBefore(_month(anchorMonth))
      ? PaymentStatus.overdue
      : PaymentStatus.notSubmitted;
}

bool _obligated(ReportMember member, DateTime month) {
  final end = _end(month);
  return member.joinedAt.isBefore(_next(month)) &&
      (member.leftAt == null || !member.leftAt!.isBefore(end));
}

/// Builds a monthly report. Contributions use effective period month, while
/// opening and closing use the ledger occurred-at timeline.
MonthlyReport buildMonthlyReport({
  required List<LedgerLine> lines,
  required List<ReportMember> members,
  required Money expectedPerMember,
  required DateTime month,
  DateTime? anchorMonth,
}) {
  final normalized = _month(month);
  final verified = _verifiedInMonth(lines, normalized);
  final contributions = _contributionsForPeriod(lines, normalized);
  final pending = lines.where((line) {
    final period = _month(line.periodMonth ?? line.occurredAt);
    return line.kind == ActivityKind.contribution &&
        line.status == PaymentStatus.pendingVerification &&
        period == normalized;
  });
  final obligated = members
      .where((member) => _obligated(member, normalized))
      .toList();
  final verifiedMembers = obligated.where(
    (member) =>
        _statusFor(
          lines: lines,
          member: member,
          month: normalized,
          anchorMonth: anchorMonth ?? normalized,
        ) ==
        PaymentStatus.verified,
  );
  final opening = balanceAsOf(
    lines: lines,
    endOfDayInclusive: DateTime(
      normalized.year,
      normalized.month,
      0,
      23,
      59,
      59,
      999,
      999,
    ),
  );
  final closing = balanceAsOf(
    lines: lines,
    endOfDayInclusive: _end(normalized),
  );
  final interest = verified.where((line) => line.kind == ActivityKind.interest);
  final expenses = verified.where((line) => line.kind == ActivityKind.expense);
  final withdrawals = verified.where(
    (line) => line.kind == ActivityKind.withdrawal,
  );
  final expected = expectedPerMember * obligated.length;
  final verifiedContributionPaisa = contributions
      .where((line) => line.memberId != null)
      .fold(0, (total, line) => total + line.signed.paisa);
  return MonthlyReport(
    month: normalized,
    opening: opening,
    contributions: _money(_sum(contributions)),
    interest: _money(_sum(interest)),
    expenses: _money(-_sum(expenses)),
    withdrawals: _money(-_sum(withdrawals)),
    closing: closing,
    pending: _money(
      pending.fold(0, (total, line) => total + line.amount.paisa),
    ),
    obligatedCount: obligated.length,
    verifiedCount: verifiedMembers.length,
    expectedTotal: expected,
    outstanding: _money(
      (expected.paisa - verifiedContributionPaisa).clamp(0, expected.paisa),
    ),
  );
}

/// Builds member contribution rows for one month.
MemberReport buildMemberReport({
  required List<LedgerLine> lines,
  required List<ReportMember> members,
  required Money expectedPerMember,
  required DateTime month,
  DateTime? anchorMonth,
}) {
  final normalized = _month(month);
  final rows = <MemberReportRow>[];
  for (final member in members.where(
    (member) => _obligated(member, normalized),
  )) {
    final matching = lines.where(
      (line) =>
          line.kind == ActivityKind.contribution &&
          line.memberId == member.id &&
          _month(line.periodMonth ?? line.occurredAt) == normalized,
    );
    final verified = matching
        .where((line) => line.status == PaymentStatus.verified)
        .fold(0, (total, line) => total + line.amount.paisa);
    final pending = matching
        .where((line) => line.status == PaymentStatus.pendingVerification)
        .fold(0, (total, line) => total + line.amount.paisa);
    rows.add(
      MemberReportRow(
        memberId: member.id,
        name: member.name,
        expected: expectedPerMember,
        verified: _money(verified),
        pending: _money(pending),
        outstanding: _money(
          (expectedPerMember.paisa - verified).clamp(
            0,
            expectedPerMember.paisa,
          ),
        ),
        status: _statusFor(
          lines: lines,
          member: member,
          month: normalized,
          anchorMonth: anchorMonth ?? normalized,
        ),
      ),
    );
  }
  int sum(Money Function(MemberReportRow row) value) =>
      rows.fold(0, (total, row) => total + value(row).paisa);
  return MemberReport(
    month: normalized,
    rows: rows,
    expectedTotal: _money(sum((row) => row.expected)),
    verifiedTotal: _money(sum((row) => row.verified)),
    pendingTotal: _money(sum((row) => row.pending)),
    outstandingTotal: _money(sum((row) => row.outstanding)),
  );
}

/// Builds monthly ledger totals for a calendar year.
AnnualReport buildAnnualReport({
  required List<LedgerLine> lines,
  required int year,
  required DateTime lastMonth,
}) {
  final verifiedInYear = lines.where(
    (line) => line.isVerified && line.occurredAt.year == year,
  );
  final first = verifiedInYear.isEmpty
      ? DateTime(year, 1)
      : _month(
          verifiedInYear
              .map((line) => line.occurredAt)
              .reduce((a, b) => a.isBefore(b) ? a : b),
        );
  final end = DateTime(year, lastMonth.month);
  final months = <AnnualMonthRow>[];
  for (var month = first; !month.isAfter(end); month = _next(month)) {
    final report = buildMonthlyReport(
      lines: lines,
      members: const [],
      expectedPerMember: const Money.zero(),
      month: month,
    );
    final net =
        report.contributions +
        report.interest -
        report.expenses -
        report.withdrawals;
    months.add(
      AnnualMonthRow(
        month: month,
        contributions: report.contributions,
        interest: report.interest,
        expenses: report.expenses,
        withdrawals: report.withdrawals,
        net: net,
        closing: report.closing,
      ),
    );
  }
  Money total(Money Function(AnnualMonthRow) pick) =>
      _money(months.fold(0, (sum, row) => sum + pick(row).paisa));
  final contributions = total((row) => row.contributions);
  final interest = total((row) => row.interest);
  final expenses = total((row) => row.expenses);
  final withdrawals = total((row) => row.withdrawals);
  return AnnualReport(
    year: year,
    months: months,
    contributions: contributions,
    interest: interest,
    expenses: expenses,
    withdrawals: withdrawals,
    net: contributions + interest - expenses - withdrawals,
    closing: months.isEmpty ? const Money.zero() : months.last.closing,
  );
}

/// Builds an annual report for one outflow kind with reversal-adjusted totals.
OutflowReport buildOutflowReport({
  required List<LedgerLine> lines,
  required int year,
  required ActivityKind kind,
}) {
  if (!kind.isOutflow) {
    throw ArgumentError('Outflow reports require an outflow kind');
  }
  final relevant = lines.where(
    (line) =>
        line.kind == kind && line.occurredAt.year == year && line.isVerified,
  );
  final rows = relevant
      .map(
        (line) => OutflowRow(
          id: line.id,
          title: line.title,
          date: line.occurredAt,
          amount: line.amount,
          isReversed: lines.any((other) => other.reversesId == line.id),
          isReversal: line.reversesId != null,
        ),
      )
      .toList();
  final total = _money(
    relevant.fold<int>(0, (sum, line) => sum + line.signed.paisa).abs(),
  );
  final monthTotals = <OutflowMonthTotal>[];
  for (
    var month = DateTime(year, 1);
    month.year == year;
    month = _next(month)
  ) {
    final monthly = relevant.where((line) => _month(line.occurredAt) == month);
    monthTotals.add(
      OutflowMonthTotal(
        month: month,
        total: _money(
          monthly.fold(0, (sum, line) => sum + line.signed.paisa).abs(),
        ),
      ),
    );
  }
  return OutflowReport(
    year: year,
    kind: kind,
    rows: rows,
    total: total,
    monthTotals: monthTotals,
  );
}
