/// Returns the first day of [date]'s calendar month.
DateTime monthStart(DateTime date) => DateTime(date.year, date.month);

/// Returns the first day of the calendar month after [date]'s month.
DateTime nextMonthStart(DateTime date) => DateTime(date.year, date.month + 1);
