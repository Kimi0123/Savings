import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/features/group/domain/group_validators.dart';
import 'package:broke_travelers/shared/models/money.dart';

void main() {
  test('group validators enforce documented messages and boundaries', () {
    expect(validateGroupName(null), 'Enter a group name');
    expect(validateGroupName('a'), 'Group name must be 2 to 50 characters');
    expect(validateGroupName('ab'), isNull);
    expect(validateGroupName('a' * 50), isNull);
    expect(
      validateGroupName('a' * 51),
      'Group name must be 2 to 50 characters',
    );
    expect(validateMonthlyContribution(''), 'Enter the monthly contribution');
    expect(
      validateMonthlyContribution('1,000'),
      'Use whole rupees, numbers only',
    );
    expect(
      validateMonthlyContribution('0'),
      'Enter an amount from 1 to 10,00,000',
    );
    expect(
      validateMonthlyContribution('1000001'),
      'Enter an amount from 1 to 10,00,000',
    );
    expect(validateMonthlyContribution(' 700 '), isNull);
    expect(validateDueDay(null), 'Choose a day from 1 to 28');
    expect(validateDueDay(0), 'Choose a day from 1 to 28');
    expect(validateDueDay(29), 'Choose a day from 1 to 28');
    expect(validateDueDay(1), isNull);
    expect(validateDueDay(28), isNull);
  });

  test('monthly contribution parsing uses integer paisa', () {
    expect(parseMonthlyContribution('700'), const Money.paisa(70000));
    expect(parseMonthlyContribution('1,000'), isNull);
  });
}
