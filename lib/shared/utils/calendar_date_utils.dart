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
}
