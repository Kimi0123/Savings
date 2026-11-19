import 'api_exception.dart';

/// Pure functions for parsing and serializing instants and dates between
/// the API (UTC ISO-8601) and the app (Nepal Standard Time, UTC+05:45, fixed, no DST).

/// Parses an API instant into Nepal Standard Time (UTC+05:45) and returns
/// the 1st of that calendar month in the local [DateTime] convention:
/// `DateTime(npt.year, npt.month, 1)`.
DateTime parseNptMonthInstant(String raw) {
  final parsed = DateTime.tryParse(raw);
  if (parsed == null) {
    throw const ApiException(
      code: 'invalid_response',
      message: 'Received an unexpected response from the server.',
    );
  }
  final utc = parsed.toUtc();
  final npt = utc.add(const Duration(hours: 5, minutes: 45));
  return DateTime(npt.year, npt.month, 1);
}

/// Parses an API instant into Nepal Standard Time (UTC+05:45) and returns
/// that calendar day in the local [DateTime] convention:
/// `DateTime(npt.year, npt.month, npt.day)`.
DateTime parseNptDateInstant(String raw) {
  final parsed = DateTime.tryParse(raw);
  if (parsed == null) {
    throw const ApiException(
      code: 'invalid_response',
      message: 'Received an unexpected response from the server.',
    );
  }
  final utc = parsed.toUtc();
  final npt = utc.add(const Duration(hours: 5, minutes: 45));
  return DateTime(npt.year, npt.month, npt.day);
}

/// Parses an ISO-8601 UTC instant into a UTC [DateTime].
DateTime parseUtcInstant(String raw) {
  final parsed = DateTime.tryParse(raw);
  if (parsed == null) {
    throw const ApiException(
      code: 'invalid_response',
      message: 'Received an unexpected response from the server.',
    );
  }
  return parsed.toUtc();
}

/// Serializes a local date from a date picker into the UTC instant that
/// corresponds to Nepal Standard Time (NPT, UTC+05:45) 00:00 on that
/// calendar date, independent of the host device's local timezone.
///
/// NPT midnight = UTC previous calendar day at 18:15.
/// For example, NPT 2026-11-15 00:00 = UTC 2026-11-14T18:15:00.000Z.
///
/// The server (src/domain/transaction-validators.ts) validates occurredAt
/// against the NPT wall clock. Sending the NPT start of day avoids a
/// mismatch where a date-picker value for "today" is rejected as a future
/// instant because UTC midnight of that date is 05:45 NPT, not 00:00 NPT.
String serializeOccurredAt(DateTime localDate) {
  // NPT 00:00 on (y,m,d) is UTC (y,m,d) 00:00 minus 5h45m.
  return DateTime.utc(
    localDate.year,
    localDate.month,
    localDate.day,
  ).subtract(const Duration(hours: 5, minutes: 45)).toIso8601String();
}

/// Serializes a calendar date into the `YYYY-MM-DD` string required by
/// reconciliation endpoints.
///
/// Uses the date's calendar components directly without timezone conversions,
/// so "today" on the host device is never shifted across midnight.
String serializeStatementDate(DateTime date) {
  final y = date.year.toString().padLeft(4, '0');
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

/// Serializes a calendar month into the `YYYY-MM` string required by report endpoints.
String serializeMonth(DateTime month) {
  final y = month.year.toString().padLeft(4, '0');
  final m = month.month.toString().padLeft(2, '0');
  return '$y-$m';
}
