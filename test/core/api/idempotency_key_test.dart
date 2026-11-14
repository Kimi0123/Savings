import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/core/api/idempotency_key.dart';

void main() {
  group('generateIdempotencyKey', () {
    test('produces a string in UUID v4 format', () {
      final key = generateIdempotencyKey();
      // Format: 8-4-4-4-12 hex chars separated by hyphens
      final uuidRegex = RegExp(
        r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
        caseSensitive: false,
      );
      expect(
        uuidRegex.hasMatch(key),
        isTrue,
        reason: 'Got: $key — should match UUIDv4 pattern',
      );
    });

    test('version nibble is always 4', () {
      for (var i = 0; i < 20; i++) {
        final key = generateIdempotencyKey();
        final parts = key.split('-');
        expect(
          parts[2][0],
          equals('4'),
          reason: 'version nibble must be "4", got: ${parts[2]}',
        );
      }
    });

    test('variant bits: 9th group starts with 8, 9, a, or b', () {
      const validVariants = {'8', '9', 'a', 'b'};
      for (var i = 0; i < 20; i++) {
        final key = generateIdempotencyKey();
        final parts = key.split('-');
        expect(
          validVariants.contains(parts[3][0].toLowerCase()),
          isTrue,
          reason: 'variant nibble must be 8/9/a/b, got: ${parts[3]}',
        );
      }
    });

    test('two successive keys are distinct', () {
      final a = generateIdempotencyKey();
      final b = generateIdempotencyKey();
      expect(a, isNot(equals(b)));
    });

    test('key length is exactly 36 characters', () {
      for (var i = 0; i < 10; i++) {
        expect(generateIdempotencyKey().length, equals(36));
      }
    });

    test('key contains only hex chars and hyphens', () {
      final validChars = RegExp(r'^[0-9a-f-]+$', caseSensitive: false);
      for (var i = 0; i < 20; i++) {
        final key = generateIdempotencyKey();
        expect(
          validChars.hasMatch(key),
          isTrue,
          reason: 'key must only contain hex digits and hyphens: $key',
        );
      }
    });
  });
}
