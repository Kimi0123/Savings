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

/// Serializes a local date from a date picker into a UTC midnight ISO-8601 instant
/// (e.g. `'2026-11-15T00:00:00.000Z'`), independent of the host device's local timezone.
String serializeOccurredAt(DateTime localDate) {
  return DateTime.utc(
    localDate.year,
    localDate.month,
    localDate.day,
  ).toIso8601String();
}
