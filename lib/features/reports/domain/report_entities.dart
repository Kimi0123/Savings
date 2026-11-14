import '../../../shared/enums/activity_kind.dart';
import '../../../shared/enums/payment_status.dart';
import '../../../shared/models/money.dart';

/// Monthly ledger and contribution-obligation report.
class MonthlyReport {
  final DateTime month;
  final Money opening;
  final Money contributions;
  final Money interest;
  final Money expenses;
  final Money withdrawals;
  final Money closing;
  final Money pending;
  final int obligatedCount;
  final int verifiedCount;
  final Money expectedTotal;
  final Money outstanding;

  const MonthlyReport({
    required this.month,
    required this.opening,
    required this.contributions,
    required this.interest,
    required this.expenses,
    required this.withdrawals,
    required this.closing,
    required this.pending,
    required this.obligatedCount,
    required this.verifiedCount,
    required this.expectedTotal,
    required this.outstanding,
  });
}

/// Per-member contribution obligation report.
class MemberReportRow {
  final String memberId;
  final String name;
  final Money expected;
  final Money verified;
  final Money pending;
  final Money outstanding;
  final PaymentStatus status;

  const MemberReportRow({
    required this.memberId,
    required this.name,
    required this.expected,
    required this.verified,
    required this.pending,
    required this.outstanding,
    required this.status,
  });
}

/// Member contribution report for one month.
class MemberReport {
  final DateTime month;
  final List<MemberReportRow> rows;
  final Money expectedTotal;
  final Money verifiedTotal;
  final Money pendingTotal;
  final Money outstandingTotal;

  const MemberReport({
    required this.month,
    required this.rows,
    required this.expectedTotal,
    required this.verifiedTotal,
    required this.pendingTotal,
    required this.outstandingTotal,
  });
}

/// One month in an annual ledger report.
class AnnualMonthRow {
  final DateTime month;
  final Money contributions;
  final Money interest;
  final Money expenses;
  final Money withdrawals;
  final Money net;
  final Money closing;

  const AnnualMonthRow({
    required this.month,
    required this.contributions,
    required this.interest,
    required this.expenses,
    required this.withdrawals,
    required this.net,
    required this.closing,
  });
}

/// Annual ledger report.
class AnnualReport {
  final int year;
  final List<AnnualMonthRow> months;
  final Money contributions;
  final Money interest;
  final Money expenses;
  final Money withdrawals;
  final Money net;
  final Money closing;

  const AnnualReport({
    required this.year,
    required this.months,
    required this.contributions,
    required this.interest,
    required this.expenses,
    required this.withdrawals,
    required this.net,
    required this.closing,
  });
}

/// One outflow ledger line in a report.
class OutflowRow {
  final String id;
  final String title;
  final DateTime date;
  final Money amount;
  final bool isReversed;
  final bool isReversal;

  const OutflowRow({
    required this.id,
    required this.title,
    required this.date,
    required this.amount,
    required this.isReversed,
    required this.isReversal,
  });
}

/// Net outflow total for one calendar month.
class OutflowMonthTotal {
  final DateTime month;
  final Money total;

  const OutflowMonthTotal({required this.month, required this.total});
}

/// Annual report for one outflow kind.
class OutflowReport {
  final int year;
  final ActivityKind kind;
  final List<OutflowRow> rows;
  final Money total;
  final List<OutflowMonthTotal> monthTotals;

  const OutflowReport({
    required this.year,
    required this.kind,
    required this.rows,
    required this.total,
    required this.monthTotals,
  });
}
