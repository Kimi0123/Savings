import 'package:broke_travelers/shared/utils/calendar_date_utils.dart';

import 'date_serialization.dart';

Map<String, dynamic> buildDueDatesVectors() {
  final cases = <Map<String, dynamic>>[];

  void addCase({
    required String name,
    required int year,
    required int month,
    required int dueDay,
  }) {
    final result = dueDateFor(year, month, dueDay);
    cases.add({
      'name': name,
      'input': {'dueDay': dueDay, 'month': month, 'year': year},
      'expected': {'dueDate': dateTimeToMap(result)},
    });
  }

  // 1. All 12 months for 2027 (non-leap year) with dueDay 31
  for (var m = 1; m <= 12; m++) {
    final monthStr = m.toString().padLeft(2, '0');
    addCase(
      name: 'due_date_2027_${monthStr}_due_day_31',
      year: 2027,
      month: m,
      dueDay: 31,
    );
  }

  // 2. All 12 months for 2028 (leap year) with dueDay 31
  for (var m = 1; m <= 12; m++) {
    final monthStr = m.toString().padLeft(2, '0');
    addCase(
      name: 'due_date_2028_${monthStr}_due_day_31_leap',
      year: 2028,
      month: m,
      dueDay: 31,
    );
  }

  // 3. dueDay 1
  addCase(name: 'due_date_2026_11_due_day_1', year: 2026, month: 11, dueDay: 1);

  // 4. dueDay 28 in February non-leap
  addCase(
    name: 'due_date_2027_02_due_day_28',
    year: 2027,
    month: 2,
    dueDay: 28,
  );

  // 5. dueDay 29 in February non-leap (clamped to 28)
  addCase(
    name: 'due_date_2027_02_due_day_29_clamped_to_28',
    year: 2027,
    month: 2,
    dueDay: 29,
  );

  // 6. dueDay 29 in February leap (remains 29)
  addCase(
    name: 'due_date_2028_02_due_day_29_leap_valid',
    year: 2028,
    month: 2,
    dueDay: 29,
  );

  // 7. dueDay 30 in February non-leap (clamped to 28)
  addCase(
    name: 'due_date_2027_02_due_day_30_clamped_to_28',
    year: 2027,
    month: 2,
    dueDay: 30,
  );

  // 8. dueDay 30 in April (30-day month)
  addCase(
    name: 'due_date_2026_04_due_day_30_exact',
    year: 2026,
    month: 4,
    dueDay: 30,
  );

  // 9. Clamping to minimum day 1
  addCase(name: 'due_date_clamp_minimum_zero', year: 2026, month: 5, dueDay: 0);
  addCase(
    name: 'due_date_clamp_minimum_negative',
    year: 2026,
    month: 5,
    dueDay: -5,
  );

  return {
    'schemaVersion': 1,
    'domain': 'due_dates',
    'source': 'lib/shared/utils/calendar_date_utils.dart:dueDateFor',
    'cases': cases,
  };
}
