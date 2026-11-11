/// Helper for deterministic DateTime serialization in golden test vectors.
///
/// Dates and times are serialized as integer wall-clock components rather than
/// instants so they are unaffected by machine timezone.
Map<String, int> dateTimeToMap(DateTime dt) => {
  'y': dt.year,
  'm': dt.month,
  'd': dt.day,
  'h': dt.hour,
  'mi': dt.minute,
  's': dt.second,
  'ms': dt.millisecond,
};

Map<String, int>? dateTimeToMapOrNull(DateTime? dt) =>
    dt == null ? null : dateTimeToMap(dt);

DateTime mapToDateTime(Map<String, dynamic> map) => DateTime(
  map['y'] as int,
  map['m'] as int,
  map['d'] as int,
  (map['h'] as int?) ?? 0,
  (map['mi'] as int?) ?? 0,
  (map['s'] as int?) ?? 0,
  (map['ms'] as int?) ?? 0,
);

DateTime? mapToDateTimeOrNull(Map<String, dynamic>? map) =>
    map == null ? null : mapToDateTime(map);
