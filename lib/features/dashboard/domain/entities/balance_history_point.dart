import '../../../../shared/models/money.dart';

/// A single data point representing the cumulative verified balance at the end
/// of a calendar month, used to build the savings growth chart.
///
/// [month] is normalised to the first day of the month (`day = 1, hour = 0`).
/// Only verified ledger entries contribute; pending entries are excluded.
class BalanceHistoryPoint {
  /// First day of the calendar month this point represents.
  final DateTime month;

  /// Cumulative signed sum of all verified ledger entries up to and including
  /// the last day of [month]. Pending entries never contribute.
  final Money verifiedBalanceAtMonthEnd;

  /// True when this point corresponds to the active contribution period month.
  ///
  /// A current-month point shows the balance *to date* (not month-end) because
  /// the month is not yet complete.
  final bool isCurrentMonth;

  /// Creates a const [BalanceHistoryPoint].
  const BalanceHistoryPoint({
    required this.month,
    required this.verifiedBalanceAtMonthEnd,
    required this.isCurrentMonth,
  });
}
