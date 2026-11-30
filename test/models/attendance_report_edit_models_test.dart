import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/attendance/attendance_records_models.dart';
import 'package:nexora/models/attendance/attendance_report_edit_models.dart';

WeeklyMonthlyAttendanceDataModel _day([
  Map<String, dynamic> extra = const {},
]) => WeeklyMonthlyAttendanceDataModel.fromJson({
  'date': '2026-11-10',
  'weekday': 'Tuesday',
  'has_record': true,
  'raw_status': 'present',
  'is_locked': false,
  'clock_in_hm': '09:15',
  'clock_out_hm': '18:05',
  ...extra,
});

void main() {
  group('report parsing', () {
    test('reads the editing fields and the eligible leave policies', () {
      final report = EmployeePeriodReportModel.fromJson({
        'daily_attendance': [
          {
            'date': '2026-11-10',
            'has_record': true,
            'raw_status': 'on_leave',
            'is_locked': true,
            'leave_id': 4,
            'leave_type_name': 'Casual',
          },
        ],
        'employee_eligible_leave_policies': [
          {'id': 4, 'leave_type': 'Casual'},
        ],
      });

      final day = report.attendance.single;
      expect(day.canBeEdited, isTrue);
      expect(day.rawStatus, 'on_leave');
      expect(day.isLocked, isTrue);
      expect(day.leaveId, 4);
      expect(report.leavePolicies.single.leaveType, 'Casual');
    });

    test('a server without the editing fields offers no editing', () {
      final day = WeeklyMonthlyAttendanceDataModel.fromJson({
        'date': '2026-11-10',
      });
      expect(day.canBeEdited, isFalse);
    });
  });

  group('lock reason', () {
    final today = DateTime(2026, 11, 30, 15);
    String? reason(
      WeeklyMonthlyAttendanceDataModel day, {
      bool canUpdate = true,
      bool canCreate = true,
    }) => reportDayLockReason(
      day,
      canUpdate: canUpdate,
      canCreate: canCreate,
      today: today,
    );

    test('locked days and missing rights', () {
      expect(reason(_day()), isNull);
      expect(reason(_day({'is_locked': true})), 'Attendance is locked');
      expect(
        reason(_day(), canUpdate: false),
        'You do not have permission to update attendance',
      );
      expect(
        reason(_day({'has_record': false}), canCreate: false),
        'You do not have permission to create attendance',
      );
    });

    test('a day without a record can be today but not later', () {
      Map<String, dynamic> missing(String date) => {
        'has_record': false,
        'date': date,
      };
      expect(reason(_day(missing('2026-11-30'))), isNull);
      expect(
        reason(_day(missing('2026-12-01'))),
        'Attendance cannot be entered for a future date',
      );
    });
  });

  group('draft', () {
    test('is unchanged until something differs', () {
      final day = _day();
      final draft = AttendanceDayDraft.of(day);
      expect(draft.differsFrom(day), isFalse);
      expect(draft.copyWith(remarks: '  ').differsFrom(day), isFalse);
      expect(draft.copyWith(remarks: 'Late bus').differsFrom(day), isTrue);
      expect(draft.copyWith(checkIn: '09:00').differsFrom(day), isTrue);
    });

    test('a status without times drops them, and back again restores', () {
      final day = _day();
      final absent = AttendanceDayDraft.of(day).withStatus('absent', day);
      expect(absent.checkIn, isEmpty);
      expect(absent.checkOut, isEmpty);

      final present = absent.withStatus('present', day);
      expect(present.checkIn, '09:15');
      expect(present.checkOut, '18:05');
    });

    test('a day with no punches starts from 09:00 to 18:00', () {
      final day = _day({
        'has_record': false,
        'raw_status': null,
        'clock_in_hm': null,
        'clock_out_hm': null,
      });
      final draft = AttendanceDayDraft.of(day).withStatus('late', day);
      expect(draft.checkIn, '09:00');
      expect(draft.checkOut, '18:00');
    });

    test('a single punch gets a check-out a minute later', () {
      expect(bumpCheckOutIfSameAsCheckIn('09:59', '09:59'), '10:00');
      expect(bumpCheckOutIfSameAsCheckIn('23:59', '23:59'), '23:59');
      expect(bumpCheckOutIfSameAsCheckIn('09:00', '18:00'), '18:00');
    });

    test('validates status, leave, times and remarks in that order', () {
      expect(const AttendanceDayDraft().validate('x'), 'Select a status');
      expect(
        const AttendanceDayDraft(status: 'on_leave').validate('x'),
        'Select a leave type',
      );
      expect(
        const AttendanceDayDraft(status: 'present').validate('x'),
        'Check-in and check-out are required',
      );
      expect(
        const AttendanceDayDraft(status: 'absent').validate(' '),
        'Remarks are required',
      );
      expect(
        const AttendanceDayDraft(
          status: 'absent',
          remarks: 'Sick',
        ).validate(''),
        isNull,
      );
    });

    test('builds the row the API reads', () {
      expect(
        const AttendanceDayDraft(
          status: 'present',
          checkIn: '09:00',
          checkOut: '18:00',
          leaveId: 3,
        ).toRow(DateTime(2026, 11, 5)),
        {
          'date': '2026-11-05',
          'status': 'present',
          'check_in_time': '09:00:00',
          'check_out_time': '18:00:00',
          'leave_id': null,
          'remarks': '',
        },
      );
      final leave = const AttendanceDayDraft(
        status: 'on_leave',
        checkIn: '09:00',
        leaveId: 3,
        remarks: ' Family ',
      ).toRow(DateTime(2026, 11, 5));
      expect(leave['check_in_time'], isNull);
      expect(leave['leave_id'], 3);
      expect(leave['remarks'], 'Family');
    });
  });

  test('reads the failing days of a refused save and the saved counts', () {
    expect(
      reportRowErrors({
        'errors': [
          {'date': '2026-11-05', 'error': 'Attendance is Locked.'},
        ],
      }),
      {'2026-11-05': 'Attendance is Locked.'},
    );
    expect(reportRowErrors({'error': 'Employee ID is required'}), isEmpty);

    final result = ReportAttendanceSaveResult.fromJson({
      'summary': {'created': 1, 'updated': 2},
    });
    expect(result.created, 1);
    expect(result.updated, 2);
  });
}
