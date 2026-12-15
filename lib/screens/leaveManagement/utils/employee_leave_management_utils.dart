import 'package:material_ui/material_ui.dart';

import '../../../theme/app_theme.dart';
import '../../../utils/date_formats.dart';

String formatEmployeeLeaveDate(DateTime? date) =>
    date == null ? '—' : dateFormat('dd MMM yyyy').format(date.toLocal());

String formatEmployeeLeaveDateTime(DateTime? date) => date == null
    ? '—'
    : dateFormat('dd MMM yyyy, hh:mm a').format(date.toLocal());

String employeeLeavePeriod(DateTime? start, DateTime? end) {
  if (start == null && end == null) return '—';
  if (start == null) return formatEmployeeLeaveDate(end);
  if (end == null || DateUtils.isSameDay(start, end)) {
    return formatEmployeeLeaveDate(start);
  }
  return '${formatEmployeeLeaveDate(start)} – ${formatEmployeeLeaveDate(end)}';
}

Color employeeLeaveStatusColor(String status) {
  return switch (status.toLowerCase()) {
    'pending' => Colors.orange.shade700,
    'approved' => Colors.green.shade700,
    'rejected' => AppTheme.dangerColor,
    'cancelled' => Colors.blueGrey,
    _ => Colors.grey.shade700,
  };
}
