/// UUIDv4 generator for idempotency keys.
library;

import 'dart:math';

export 'idempotency_tracker.dart';

/// Generates a UUIDv4 string using [Random.secure].
///
/// Format: `xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx`
/// where `y` is one of `8`, `9`, `a`, or `b`.
///
/// One key should be created per form submission instance and reused on
/// retries of the same operation. Never reuse a key across different
/// operations.
String generateIdempotencyKey() {
  final rng = Random.secure();
  final bytes = List<int>.generate(16, (_) => rng.nextInt(256));

  // Set version 4 bits: byte 6 is 0100xxxx
  bytes[6] = (bytes[6] & 0x0f) | 0x40;

  // Set variant bits: byte 8 is 10xxxxxx
  bytes[8] = (bytes[8] & 0x3f) | 0x80;

  String hexByte(int b) => b.toRadixString(16).padLeft(2, '0');

  final h = bytes.map(hexByte).toList();
  return '${h[0]}${h[1]}${h[2]}${h[3]}'
      '-${h[4]}${h[5]}'
      '-${h[6]}${h[7]}'
      '-${h[8]}${h[9]}'
      '-${h[10]}${h[11]}${h[12]}${h[13]}${h[14]}${h[15]}';
}
