/// Pure date calculation utilities immune to daylight saving time and time of day.
abstract final class CalendarDateUtils {
  /// Computes the difference in whole calendar days between two dates [from] and [to].
  ///
  /// Both dates are normalized to UTC midnight (`DateTime.utc(y, m, d)`) so that
  /// local time-of-day, daylight saving transitions, or timezone offsets cannot
  /// affect the integer count of calendar days.
  ///
  /// Returns:
  /// - `0` if both dates fall on the same calendar day
  /// - positive `n` if [to] is `n` days after [from]
  /// - negative `n` if [to] is `n` days before [from]
  static int daysBetween(DateTime from, DateTime to) {
    final fromUtc = DateTime.utc(from.year, from.month, from.day);
    final toUtc = DateTime.utc(to.year, to.month, to.day);
    return toUtc.difference(fromUtc).inDays;
  }

  /// Returns a human-readable relative due label for a deadline given the signed
  /// [days] value from [daysBetween] (positive = future, negative = past, 0 = today).
  ///
  /// Examples:
  /// - `0`  → `"Due today"`
  /// - `1`  → `"Due in 1 day"`
  /// - `3`  → `"Due in 3 days"`
  /// - `-1` → `"1 day overdue"`
  /// - `-2` → `"2 days overdue"`
  static String relativeDueLabel(int days) {
    if (days == 0) return 'Due today';
    if (days > 0) {
      return 'Due in $days ${days == 1 ? 'day' : 'days'}';
    }
    final overdue = -days;
    return '$overdue ${overdue == 1 ? 'day' : 'days'} overdue';
  }

  /// Returns the due date for [month] in [year], clamping [dueDay] to the last
  /// calendar day of that month.
  static DateTime dueDate(int year, int month, int dueDay) =>
      dueDateFor(year, month, dueDay);
}

/// Returns the due date for [month] in [year], clamping [dueDay] to the last
/// calendar day of that month (e.g. 28/29 for February, 30 for April) to
/// prevent month overflow.
DateTime dueDateFor(int year, int month, int dueDay) {
  final normalizedMonth = DateTime.utc(year, month);
  final lastDay = DateTime.utc(
    normalizedMonth.year,
    normalizedMonth.month + 1,
    0,
  ).day;
  final clampedDay = dueDay < 1 ? 1 : (dueDay > lastDay ? lastDay : dueDay);
  return DateTime(normalizedMonth.year, normalizedMonth.month, clampedDay);
}
