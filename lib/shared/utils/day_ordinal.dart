/// Utility for formatting calendar day numbers with their ordinal suffix.
library;

/// Returns [day] formatted with its ordinal suffix (e.g. 1 → "1st", 11 → "11th").
///
/// Correctly handles the teen exceptions (11th, 12th, 13th) and the standard
/// 1st/2nd/3rd pattern for all other values.
String formatDayOrdinal(int day) {
  // Teen exceptions: 11th, 12th, 13th always use "th".
  if (day >= 11 && day <= 13) return '${day}th';
  final mod10 = day % 10;
  return switch (mod10) {
    1 => '${day}st',
    2 => '${day}nd',
    3 => '${day}rd',
    _ => '${day}th',
  };
}
