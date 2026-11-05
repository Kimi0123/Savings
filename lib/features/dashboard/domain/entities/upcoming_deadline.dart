/// A contribution deadline approaching for the group.
class UpcomingDeadline {
  /// Human-readable title for this deadline (e.g. "November contributions").
  final String title;

  /// The calendar date by which contributions are due.
  final DateTime dueDate;

  /// Number of members whose contribution is not yet verified for this period.
  final int outstandingMemberCount;

  /// Creates a const [UpcomingDeadline].
  const UpcomingDeadline({
    required this.title,
    required this.dueDate,
    required this.outstandingMemberCount,
  });
}
