import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../theme/app_theme.dart';
import '../../../utils/color_resolver.dart';
import '../../../utils/string_transformations.dart';
import '../../../utils/date_formats.dart';
import '../../../theme/app_status_colors.dart';

final NumberFormat _money = NumberFormat('#,##0.00');
final NumberFormat _compact = NumberFormat.compact();

String formatMoney(num value) => _money.format(value);

/// "45.2K" for the places a full figure doesn't fit.
String formatCompact(num value) => _compact.format(value);

/// "2" or "2.5": days and counts without a trailing ".0".
String formatCount(num value) => value == value.roundToDouble()
    ? value.round().toString()
    : value.toStringAsFixed(1);

String plural(num count, String word) =>
    '${formatCount(count)} $word${count == 1 ? '' : 's'}';

/// 8.25 → "8h 15m".
String formatHours(num? hours) {
  if (hours == null) return '—';
  final minutes = (hours * 60).round();
  final h = minutes ~/ 60;
  final m = minutes % 60;
  if (h == 0) return '${m}m';
  if (m == 0) return '${h}h';
  return '${h}h ${m}m';
}

String formatDay(DateTime? date) =>
    date == null ? '—' : dateFormat('d MMM yyyy').format(date);

String formatShortDay(DateTime? date) =>
    date == null ? '—' : dateFormat('d MMM').format(date);

String dayKey(DateTime date) => dateFormat('yyyy-MM-dd').format(date);

String greetingFor(DateTime now) => now.hour < 12
    ? 'Good morning'
    : now.hour < 17
    ? 'Good afternoon'
    : 'Good evening';

String? tenureLabel(int? months) {
  if (months == null) return null;
  if (months < 1) return 'Less than a month';
  final years = months ~/ 12;
  final rest = months % 12;
  return [
    if (years > 0) plural(years, 'year'),
    if (rest > 0) plural(rest, 'month'),
  ].join(' ');
}

/// `"10:00"` → minutes since midnight.
int? minutesOfClock(String? clock) {
  if (clock == null) return null;
  final parts = clock.split(':');
  if (parts.length < 2) return null;
  final hours = int.tryParse(parts[0]);
  final minutes = int.tryParse(parts[1]);
  return hours == null || minutes == null ? null : hours * 60 + minutes;
}

class StatusStyle {
  final String label;
  final Color color;
  final IconData icon;

  const StatusStyle(this.label, this.color, this.icon);
}

/// The order attendance statuses are listed in everywhere, so two months can be
/// compared: best to worst, then the ones that judge nobody.
const List<String> attendanceStatusOrder = [
  'present',
  'late',
  'half_day',
  'on_leave',
  'exchanged_leave',
  'absent',
  'no_record',
  'holiday',
  'off',
];

/// `off` and `no_record` are not statuses of a record but states the series
/// derives. Both are grey on purpose: neither says anything about the employee.
StatusStyle attendanceStyle(String status) {
  final color = ColorResolver.attendanceStatusColor(status);
  return switch (status) {
    'present' => StatusStyle('Present', color, Icons.check_circle_rounded),
    'late' => StatusStyle('Late', color, Icons.watch_later_rounded),
    'half_day' => StatusStyle('Half day', color, Icons.timelapse_rounded),
    'on_leave' => StatusStyle('On leave', color, Icons.luggage_rounded),
    'exchanged_leave' => StatusStyle(
      'Exchanged leave',
      color,
      Icons.swap_horiz_rounded,
    ),
    'absent' => StatusStyle('Absent', color, Icons.cancel_rounded),
    'holiday' => StatusStyle('Holiday', color, Icons.celebration_rounded),
    'off' => StatusStyle(
      'Day off',
      AppStatusColors.base(StatusTone.neutral),
      Icons.bedtime_off,
    ),
    'no_record' => StatusStyle(
      'No record',
      AppStatusColors.base(StatusTone.neutral),
      Icons.help_outline_rounded,
    ),
    _ => StatusStyle(
      status.replaceAll('_', ' ').capitalize(),
      color,
      Icons.circle,
    ),
  };
}

/// Where a pay period's payroll is.
StatusStyle payStateStyle(String state) => switch (state) {
  'PAID' => StatusStyle(
    'Paid',
    AppStatusColors.base(StatusTone.success),
    Icons.check_circle_rounded,
  ),
  'APPROVED' => StatusStyle(
    'Approved',
    AppStatusColors.base(StatusTone.warning),
    Icons.schedule_rounded,
  ),
  'ON_HOLD' => const StatusStyle(
    'On hold',
    AppTheme.dangerColor,
    Icons.lock_rounded,
  ),
  'CALCULATED' => StatusStyle(
    'Calculated',
    AppStatusColors.hue(AccentHue.cyan),
    Icons.calculate_rounded,
  ),
  _ => const StatusStyle(
    'Forecast',
    AppTheme.primaryColor,
    Icons.trending_up_rounded,
  ),
};

/// The status of a request or a leave, whichever module words it.
Color requestStateColor(String state) => switch (state.toLowerCase()) {
  'approved' => AppStatusColors.base(StatusTone.success),
  'pending' => AppStatusColors.base(StatusTone.warning),
  'rejected' => AppTheme.dangerColor,
  'cancelled' => AppStatusColors.base(StatusTone.neutral),
  _ => AppStatusColors.base(StatusTone.neutral),
};

/// How long something has been waiting.
Color ageColor(int days) => days >= 15
    ? AppTheme.dangerColor
    : days >= 8
    ? AppStatusColors.base(StatusTone.warning)
    : days >= 4
    ? AppStatusColors.hue(AccentHue.cyan)
    : AppStatusColors.base(StatusTone.neutral);

({IconData icon, Color color}) requestKindStyle(String kind) => switch (kind) {
  'leave_request' => (
    icon: Icons.luggage_rounded,
    color: AppStatusColors.hue(AccentHue.teal),
  ),
  'attendance_regularization' => (
    icon: Icons.edit_calendar_rounded,
    color: AppStatusColors.base(StatusTone.warning),
  ),
  'employee_loan' => (
    icon: Icons.account_balance_rounded,
    color: AppTheme.primaryColor,
  ),
  'loan_settlement' => (
    icon: Icons.price_check_rounded,
    color: AppStatusColors.hue(AccentHue.teal),
  ),
  'salary_advance' => (
    icon: Icons.payments_rounded,
    color: AppStatusColors.base(StatusTone.neutral),
  ),
  _ => (
    icon: Icons.description_rounded,
    color: AppStatusColors.base(StatusTone.neutral),
  ),
};
