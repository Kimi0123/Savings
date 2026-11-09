import 'money.dart';

const _maximumRupees = 10000000;
const _maximumPaisa = _maximumRupees * 100;
final _amountPattern = RegExp(r'^[0-9]+(?:\.[0-9]{1,2})?$');

/// Parses a positive rupee amount with at most two fractional digits.
///
/// Surrounding whitespace is ignored. Commas, signs, exponents, non-ASCII
/// digits, zero, and amounts above NPR 10,000,000 are rejected.
Money? parseRupeesInput(String raw) {
  final value = raw.trim();
  if (!_amountPattern.hasMatch(value)) return null;

  final decimalIndex = value.indexOf('.');
  final wholePart = decimalIndex < 0 ? value : value.substring(0, decimalIndex);
  if (wholePart.length > _maximumRupees.toString().length) return null;

  final whole = int.parse(wholePart);
  final fraction = decimalIndex < 0 ? '' : value.substring(decimalIndex + 1);
  final fractionalPaisa = switch (fraction.length) {
    0 => 0,
    1 => int.parse(fraction) * 10,
    _ => int.parse(fraction),
  };
  final paisa = whole * 100 + fractionalPaisa;
  if (paisa == 0 || paisa > _maximumPaisa) return null;
  return Money.paisa(paisa);
}

/// Validates user-entered rupee amounts with fixed, friendly messages.
String? validateAmountInput(String? raw) {
  if (raw == null || raw.trim().isEmpty) return 'Enter an amount';
  final value = raw.trim();
  if (!_amountPattern.hasMatch(value)) {
    return 'Use numbers with up to 2 decimals';
  }

  final decimalIndex = value.indexOf('.');
  final wholePart = decimalIndex < 0 ? value : value.substring(0, decimalIndex);
  if (wholePart.length > _maximumRupees.toString().length) {
    return 'Enter an amount up to 1,00,00,000';
  }
  final whole = int.parse(wholePart);
  final fraction = decimalIndex < 0 ? '' : value.substring(decimalIndex + 1);
  final fractionalPaisa = switch (fraction.length) {
    0 => 0,
    1 => int.parse(fraction) * 10,
    _ => int.parse(fraction),
  };
  final paisa = whole * 100 + fractionalPaisa;
  if (paisa == 0) return 'Enter an amount above 0';
  if (paisa > _maximumPaisa) return 'Enter an amount up to 1,00,00,000';
  return null;
}
