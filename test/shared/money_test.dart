import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/shared/models/money.dart';

void main() {
  group('Money', () {
    test('construction and zero representations', () {
      const m1 = Money.paisa(0);
      const m2 = Money.zero();
      final m3 = Money.rupees(0);

      expect(m1.paisa, equals(0));
      expect(m2.paisa, equals(0));
      expect(m3.paisa, equals(0));
      expect(m1.isZero, isTrue);
      expect(m1.isNegative, isFalse);
      expect(m1, equals(m2));
      expect(m2, equals(m3));
    });

    test('rupees factory converts accurately to 100 paisa', () {
      final m = Money.rupees(700);
      expect(m.paisa, equals(70000));
      expect(m.currencyCode, equals('NPR'));
    });

    test('addition, subtraction, and negation', () {
      final m1 = Money.rupees(700);
      final m2 = Money.rupees(300);

      expect((m1 + m2).paisa, equals(100000));
      expect((m1 - m2).paisa, equals(40000));
      expect((-m1).paisa, equals(-70000));
      expect((-m1).isNegative, isTrue);
    });

    test('multiplication by integer', () {
      final m = Money.rupees(700);
      expect((m * 4).paisa, equals(280000));
      expect((m * 0).isZero, isTrue);
    });

    test('comparison operators', () {
      final m100 = Money.rupees(100);
      final m200 = Money.rupees(200);
      final m200Dup = Money.rupees(200);

      expect(m100 < m200, isTrue);
      expect(m100 <= m200, isTrue);
      expect(m200 > m100, isTrue);
      expect(m200 >= m100, isTrue);
      expect(m200 <= m200Dup, isTrue);
      expect(m200 >= m200Dup, isTrue);
      expect(m100.compareTo(m200), isNegative);
      expect(m200.compareTo(m100), isPositive);
      expect(m200.compareTo(m200Dup), equals(0));
    });

    test('exact integer arithmetic prevents floating point drift', () {
      // 10 paisa is NPR 0.10. In floating-point, 0.10 * 100 often drifts (9.999999999999998).
      // In integer paisa: 10 * 100 == 1000 paisa == NPR 10.
      var total = const Money.zero();
      const tenPaisa = Money.paisa(10);
      for (var i = 0; i < 100; i++) {
        total += tenPaisa;
      }
      expect(total, equals(Money.rupees(10)));
      expect(total.formatted, equals('NPR 10'));
    });

    group('formatted output with Indian/lakh grouping', () {
      test('formats NPR 0', () {
        expect(const Money.zero().formatted, equals('NPR 0'));
      });

      test('formats NPR 700', () {
        expect(Money.rupees(700).formatted, equals('NPR 700'));
      });

      test('formats NPR 7,300', () {
        expect(Money.rupees(7300).formatted, equals('NPR 7,300'));
      });

      test('formats NPR 1,23,456 (lakh scale)', () {
        expect(Money.rupees(123456).formatted, equals('NPR 1,23,456'));
      });

      test('formats NPR 1,00,00,000 (crore scale)', () {
        expect(Money.rupees(10000000).formatted, equals('NPR 1,00,00,000'));
      });

      test('formats with paisa: NPR 7,300.05', () {
        expect(const Money.paisa(730005).formatted, equals('NPR 7,300.05'));
      });

      test('formats with paisa: NPR 12.50', () {
        expect(const Money.paisa(1250).formatted, equals('NPR 12.50'));
      });

      test('formats negative amount: -NPR 500', () {
        expect(Money.rupees(-500).formatted, equals('-NPR 500'));
      });

      test('formats negative amount with paisa: -NPR 12.50', () {
        expect(const Money.paisa(-1250).formatted, equals('-NPR 12.50'));
      });
    });

    group('formattedSigned with explicit sign prefix', () {
      test('formats zero with no sign: NPR 0', () {
        expect(const Money.zero().formattedSigned, equals('NPR 0'));
        expect(const Money.paisa(0).formattedSigned, equals('NPR 0'));
        expect(Money.rupees(0).formattedSigned, equals('NPR 0'));
      });

      test('formats positive whole rupees: +NPR 700', () {
        expect(Money.rupees(700).formattedSigned, equals('+NPR 700'));
      });

      test('formats negative whole rupees: -NPR 500', () {
        expect(Money.rupees(-500).formattedSigned, equals('-NPR 500'));
      });

      test('formats positive with sub-rupee paisa: +NPR 12.50', () {
        expect(const Money.paisa(1250).formattedSigned, equals('+NPR 12.50'));
      });

      test('formats negative with sub-rupee paisa: -NPR 12.50', () {
        expect(const Money.paisa(-1250).formattedSigned, equals('-NPR 12.50'));
      });

      test('formats positive lakh scale: +NPR 1,23,456', () {
        expect(Money.rupees(123456).formattedSigned, equals('+NPR 1,23,456'));
      });

      test('formats positive with single paisa digit: +NPR 7,300.05', () {
        expect(
          const Money.paisa(730005).formattedSigned,
          equals('+NPR 7,300.05'),
        );
      });
    });

    test('toString provides clear debug output', () {
      expect(const Money.paisa(730000).toString(), equals('NPR(730000 paisa)'));
    });
  });
}
