import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/shared/models/money.dart';
import 'package:broke_travelers/shared/models/money_parser.dart';

String _formatPaisa(int paisa) {
  final rupees = paisa ~/ 100;
  final fraction = (paisa % 100).toString().padLeft(2, '0');
  return '$rupees.$fraction';
}

void main() {
  group('parseRupeesInput', () {
    test('parses valid whole and fractional rupee values', () {
      expect(parseRupeesInput('100'), Money.rupees(100));
      expect(parseRupeesInput('100.5')?.formatted, 'NPR 100.50');
      expect(parseRupeesInput('0.05')?.paisa, 5);
      expect(parseRupeesInput(' 7 '), Money.rupees(7));
      expect(parseRupeesInput('10000000')?.formatted, 'NPR 1,00,00,000');
    });

    test('rejects invalid formats and out-of-range values', () {
      for (final input in [
        '1,000',
        '-5',
        '+5',
        '1e3',
        '.5',
        '5.',
        '1.234',
        '٣',
        '10000000.01',
        '0',
        '0.00',
      ]) {
        expect(parseRupeesInput(input), isNull, reason: input);
      }
    });

    test('round trips a range of paisa values through integer formatting', () {
      for (var paisa = 1; paisa <= 1000000000; paisa += 7919) {
        expect(
          parseRupeesInput(_formatPaisa(paisa))?.paisa,
          paisa,
          reason: 'Failed to round trip $paisa paisa',
        );
      }
      expect(parseRupeesInput(_formatPaisa(1000000000))?.paisa, 1000000000);
    });
  });

  group('validateAmountInput', () {
    test('returns distinct friendly validation messages', () {
      expect(validateAmountInput(null), 'Enter an amount');
      expect(validateAmountInput('  '), 'Enter an amount');
      expect(validateAmountInput('1,000'), 'Use numbers with up to 2 decimals');
      expect(validateAmountInput('0'), 'Enter an amount above 0');
      expect(
        validateAmountInput('10000000.01'),
        'Enter an amount up to 1,00,00,000',
      );
      expect(validateAmountInput('10000000'), isNull);
      expect(validateAmountInput(' 7 '), isNull);
    });
  });
}
