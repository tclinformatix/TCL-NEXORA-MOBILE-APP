import 'package:flutter/material.dart';

import '../../../models/attendance/attendance_records_models.dart';
import '../../../theme/app_theme.dart';

// ── Status color/icon lookup, shared by the list cards, the analytics modal and
//    the employee report modals ────────────────────────────────────────────────

const Map<String, Color> _attendanceStatusColors = {
  'present': Colors.green,
  'late': Colors.amber,
  'half_day': Colors.cyan,
  'on_leave': Colors.blue,
  'holiday': AppTheme.secondaryColor,
  'exchanged_leave': Colors.deepOrange,
  'absent': AppTheme.dangerColor,
};

const Map<String, IconData> _attendanceStatusIcons = {
  'present': Icons.check_circle_outline_rounded,
  'late': Icons.access_time_rounded,
  'half_day': Icons.timelapse_rounded,
  'on_leave': Icons.event_busy_rounded,
  'holiday': Icons.beach_access_rounded,
  'exchanged_leave': Icons.swap_horiz_rounded,
  'absent': Icons.cancel_outlined,
};

const List<String> attendanceStatusOrder = [
  'present',
  'late',
  'half_day',
  'on_leave',
  'holiday',
  'exchanged_leave',
  'absent',
];

Color statusColor(String status) =>
    _attendanceStatusColors[status] ?? Colors.grey;

IconData statusIcon(String status) =>
    _attendanceStatusIcons[status] ?? Icons.circle_outlined;

String nameWithCode(String name, String? code) {
  if (code == null || code.isEmpty) return name;
  return '$name ($code)';
}

Map<String, int> statusCounts(AttendanceRecordsSummaryModel summary) => {
  'present': summary.presentCount,
  'late': summary.lateCount,
  'half_day': summary.halfDayCount,
  'on_leave': summary.onLeaveCount,
  'holiday': summary.holidayCount,
  'exchanged_leave': summary.exchangedLeaveCount,
  'absent': summary.absentCount,
};
