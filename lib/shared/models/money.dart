import 'package:intl/intl.dart';

import '../../core/constants/app_constants.dart';

/// Represents a monetary amount stored in integer paisa to eliminate
/// floating-point inaccuracies in financial calculations.
///
/// 1 Rupee = 100 Paisa.
class Money implements Comparable<Money> {
  /// The monetary amount denominated in paisa.
  final int paisa;

  /// The ISO 4217 currency code, fixed to 'NPR'.
  final String currencyCode;

  /// Canonical const constructor creating a [Money] value from integer [paisa].
  const Money.paisa(this.paisa)
    : currencyCode = AppConstants.defaultCurrencyCode;

  /// Const constructor creating a zero monetary amount.
  const Money.zero() : this.paisa(0);

  /// Factory creating a [Money] instance from a whole rupee value.
  factory Money.rupees(int rupees) => Money.paisa(rupees * 100);

  /// Returns whether this monetary value is negative.
  bool get isNegative => paisa < 0;

  /// Returns whether this monetary value equals zero.
  bool get isZero => paisa == 0;

  /// Addition operator.
  Money operator +(Money other) => Money.paisa(paisa + other.paisa);

  /// Subtraction operator.
  Money operator -(Money other) => Money.paisa(paisa - other.paisa);

  /// Negation operator.
  Money operator -() => Money.paisa(-paisa);

  /// Scalar multiplication by member count or unit factor.
  Money operator *(int factor) => Money.paisa(paisa * factor);

  /// Less-than comparison operator.
  bool operator <(Money other) => paisa < other.paisa;

  /// Less-than-or-equal comparison operator.
  bool operator <=(Money other) => paisa <= other.paisa;

  /// Greater-than comparison operator.
  bool operator >(Money other) => paisa > other.paisa;

  /// Greater-than-or-equal comparison operator.
  bool operator >=(Money other) => paisa >= other.paisa;

  @override
  int compareTo(Money other) => paisa.compareTo(other.paisa);

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is Money && other.paisa == paisa);

  @override
  int get hashCode => paisa.hashCode;

  /// Formatted monetary representation adhering to the Indian lakh grouping system.
  ///
  /// Examples:
  /// - `Money.rupees(0).formatted` -> `"NPR 0"`
  /// - `Money.rupees(700).formatted` -> `"NPR 700"`
  /// - `Money.rupees(7300).formatted` -> `"NPR 7,300"`
  /// - `Money.rupees(123456).formatted` -> `"NPR 1,23,456"`
  /// - `Money.rupees(10000000).formatted` -> `"NPR 1,00,00,000"`
  /// - `Money.paisa(730005).formatted` -> `"NPR 7,300.05"`
  /// - `Money.paisa(1250).formatted` -> `"NPR 12.50"`
  /// - `Money.rupees(-500).formatted` -> `"-NPR 500"`
  String get formatted {
    final absPaisa = paisa.abs();
    final rupees = absPaisa ~/ 100;
    final remPaisa = absPaisa % 100;
    final formattedRupees = NumberFormat.decimalPattern('en_IN').format(rupees);
    final sign = isNegative ? '-' : '';

    if (remPaisa == 0) {
      return '$sign$currencyCode $formattedRupees';
    } else {
      final paisaStr = remPaisa.toString().padLeft(2, '0');
      return '$sign$currencyCode $formattedRupees.$paisaStr';
    }
  }

  /// Formatted monetary representation with an explicit sign prefix.
  ///
  /// - Positive: `"+NPR 700"`, `"+NPR 1,23,456"`, `"+NPR 12.50"`
  /// - Negative: `"-NPR 500"`, `"-NPR 12.50"` (same as [formatted])
  /// - Zero:     `"NPR 0"` (no sign prefix)
  String get formattedSigned {
    if (paisa > 0) return '+$formatted';
    return formatted;
  }

  @override
  String toString() => '$currencyCode($paisa paisa)';
}
