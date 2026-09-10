import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/attendance/attendance_records_models.dart';

void main() {
  test('AttendanceAnalyticsModel parses every analytics section', () {
    final analytics = AttendanceAnalyticsModel.fromJson({
      'day': {
        'date': '2026-07-31',
        'weekday': 'Friday',
        'is_locked': false,
        'is_holiday': false,
      },
      'headcount': {
        'total': 352,
        'scheduled': 293,
        'attended': 194,
        'present': 142,
        'absent': 99,
        'late': 52,
        'half_day': 0,
        'on_leave': 1,
        'exchanged_leave': 0,
        'holiday': 58,
      },
      'rates': {
        'attendance_rate': 66.2,
        'absence_rate': 33.8,
        'punctuality_rate': 73.2,
        'half_day_rate': 0,
      },
      'status_breakdown': [
        {'status': 'present', 'label': 'Present', 'count': 142},
      ],
      'punctuality': {
        'late_count': 52,
        'total_late_minutes': 20,
        'avg_late_minutes': 0.4,
        'worst_late': [
          {
            'pk': 'TCL60010',
            'employee_id': 'TCL60010',
            'name': 'Md. Al Imran',
            'late_minutes': 5,
          },
        ],
      },
      'hours': {
        'standard_work_hours': 8,
        'short_day_threshold': 6,
        'total_workhours': 1294.81,
        'avg_workhours': 6.67,
        'total_overtime_hours': 308.06,
        'overtime_employee_count': 104,
        'short_day_count': 91,
        'shortest_days': [
          {
            'pk': 'TCL40072',
            'employee_id': 'TCL40072',
            'name': 'Md. Jahangir Alam',
            'workhours': 0,
          },
        ],
      },
      'coverage': {
        'missing_checkout': 2,
        'provisional': 3,
        'unverified': 352,
        'manual_entries': 4,
        'regularized': 5,
        'locked': 0,
        'coverage_tracked_from': null,
        'day_covered': false,
      },
      'department_breakdown': [
        {
          'id': 28,
          'name': 'Driver & Operator',
          'total': 46,
          'scheduled': 46,
          'attended': 35,
          'absent': 11,
          'late': 11,
          'on_leave': 0,
          'attendance_rate': 76.1,
          'absence_rate': 23.9,
        },
      ],
      'location_breakdown': [
        {
          'id': 7,
          'name': 'Jashore Airport Runway Project',
          'total': 124,
          'scheduled': 124,
          'attended': 93,
          'absent': 31,
          'late': 31,
          'on_leave': 0,
          'attendance_rate': 75,
          'absence_rate': 25,
        },
      ],
      'trend': [
        {
          'date': '2026-07-02',
          'scheduled': 347,
          'attended': 240,
          'absent': 107,
          'late': 71,
          'attendance_rate': 69.2,
        },
      ],
    });

    expect(analytics.day.weekday, 'Friday');
    expect(analytics.headcount.attended, 194);
    expect(analytics.rates.attendanceRate, 66.2);
    expect(analytics.statusBreakdown.single.status, 'present');
    expect(analytics.punctuality.worstLate.single.lateMinutes, 5);
    expect(analytics.hours.shortestDays.single.employeeId, 'TCL40072');
    expect(analytics.coverage.unverified, 352);
    expect(analytics.departmentBreakdown.single.absent, 11);
    expect(analytics.locationBreakdown.single.attendanceRate, 75);
    expect(analytics.trend.single.attendanceRate, 69.2);
  });
}
