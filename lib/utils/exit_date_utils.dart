/// An exit date (resigned / terminated / retired / inactive) is the first day
/// the employee is gone, so the last working day is the day before. Mirrors the
/// backend's `_exit_date_after` in `employee/tasks.py` and the web's
/// `lastWorkingDayFor` / `exitDateFor`.
///
/// Calendar arithmetic on the date parts, so a daylight-saving change can never
/// move the result by an hour and so by a day.
DateTime _shiftDays(DateTime date, int days) =>
    DateTime(date.year, date.month, date.day + days);

/// The exit date stored for an exit whose last working day is
/// [lastWorkingDay]: the day after.
DateTime exitDateForLastWorkingDay(DateTime lastWorkingDay) =>
    _shiftDays(lastWorkingDay, 1);

/// The last working day of an employee whose exit date is [exitDate]: the day
/// before.
DateTime lastWorkingDayForExitDate(DateTime exitDate) =>
    _shiftDays(exitDate, -1);
