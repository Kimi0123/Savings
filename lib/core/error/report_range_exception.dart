/// Thrown when a report asks for a period outside the group's supported range.
class ReportRangeException implements Exception {
  const ReportRangeException();

  @override
  String toString() => 'ReportRangeException';
}
