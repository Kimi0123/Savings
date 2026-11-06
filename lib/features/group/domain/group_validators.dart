import '../../../shared/models/money.dart';

String? validateGroupName(String? value) {
  final name = value?.trim() ?? '';
  if (name.isEmpty) return 'Enter a group name';
  if (name.length < 2 || name.length > 50) {
    return 'Group name must be 2 to 50 characters';
  }
  return null;
}

String? validateMonthlyContribution(String? value) {
  final amount = value?.trim() ?? '';
  if (amount.isEmpty) return 'Enter the monthly contribution';
  if (!RegExp(r'^\d+$').hasMatch(amount)) {
    return 'Use whole rupees, numbers only';
  }
  final rupees = int.tryParse(amount);
  if (rupees == null || rupees < 1 || rupees > 1000000) {
    return 'Enter an amount from 1 to 10,00,000';
  }
  return null;
}

Money? parseMonthlyContribution(String value) {
  if (validateMonthlyContribution(value) != null) return null;
  return Money.rupees(int.parse(value.trim()));
}

String? validateDueDay(int? value) {
  if (value == null || value < 1 || value > 28) {
    return 'Choose a day from 1 to 28';
  }
  return null;
}
