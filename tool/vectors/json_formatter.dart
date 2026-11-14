import 'dart:convert';

/// Recursively canonicalizes an object by sorting all map keys alphabetically
/// and strictly forbidding any `double` values (money and numeric data in
/// golden vectors must strictly be integer paisa / integers).
dynamic canonicalize(dynamic value) {
  if (value is Map) {
    final sortedKeys = value.keys.map((k) => k.toString()).toList()..sort();
    final result = <String, dynamic>{};
    for (final key in sortedKeys) {
      result[key] = canonicalize(value[key]);
    }
    return result;
  } else if (value is List) {
    return value.map(canonicalize).toList();
  } else if (value is double) {
    throw ArgumentError(
      'Double values are forbidden in test vectors per financial integrity rules: $value',
    );
  }
  return value;
}

/// Formats an object as deterministic JSON with 2-space indent, alphabetically
/// sorted keys, and a single trailing newline.
String formatDeterministicJson(dynamic object) {
  final canonical = canonicalize(object);
  const encoder = JsonEncoder.withIndent('  ');
  return '${encoder.convert(canonical)}\n';
}
