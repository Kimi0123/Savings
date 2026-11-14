import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/features/payments/domain/payment_reference.dart';
import 'package:broke_travelers/features/payments/domain/payment_validators.dart';
import 'package:broke_travelers/shared/enums/payment_method.dart';

void main() {
  group('payment reference', () {
    test('normalizes by trimming, uppercasing, and removing whitespace', () {
      expect(normalizePaymentReference('  esw 123 /ab  '), 'ESW123/AB');
    });

    test('treats hyphens and whitespace as equivalent separators', () {
      expect(normalizePaymentReference('KH-778899'), 'KH778899');
      expect(normalizePaymentReference('kh 778899'), 'KH778899');
    });

    test('validates required, allowed, and disallowed references', () {
      expect(
        validatePaymentReference(PaymentMethod.esewa, null),
        'Enter the payment reference',
      );
      expect(
        validatePaymentReference(PaymentMethod.bankTransfer, 'AB12_-/'),
        isNull,
      );
      expect(
        validatePaymentReference(PaymentMethod.khalti, 'abc!123'),
        'Use 4 to 40 letters, numbers, - _ or /',
      );
      expect(validatePaymentReference(PaymentMethod.cash, null), isNull);
    });

    test('limits payment notes to 200 characters', () {
      expect(validatePaymentNote('n' * 200), isNull);
      expect(
        validatePaymentNote('n' * 201),
        'Keep the note under 200 characters',
      );
    });
  });
}
