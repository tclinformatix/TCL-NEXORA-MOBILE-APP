import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/repositories/attendanceRepositories/attendance_record_repository.dart';
import 'package:nexora/repositories/employeeRepositories/employee_reports_repository.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/services/download_manager.dart';

class _Api extends Fake implements ApiService {
  @override
  String absoluteUrl({
    required BackendSource backend,
    required String endpoint,
  }) => endpoint;
}

class _Downloads extends Fake implements DownloadManager {}

void main() {
  final date = DateTime(2026, 10, 1);

  group('attendance reports through the employee router', () {
    final employeeRouter = EmployeeReportsRepository(
      apiService: _Api(),
      downloadManager: _Downloads(),
    );
    final attendanceRouter = AttendanceRecordRepository(
      apiService: _Api(),
      downloadManager: _Downloads(),
    );

    test('every report is served under the employee router', () {
      for (final entry in {
        AttendanceRecordType.daily: 'employee-daily-report',
        AttendanceRecordType.weekly: 'employee-weekly-report',
        AttendanceRecordType.monthly: 'employee-monthly-report',
        AttendanceRecordType.dailyPdf: 'employee-daily-pdf',
        AttendanceRecordType.weeklyExcel: 'employee-weekly-excel',
        AttendanceRecordType.monthlyPdf: 'employee-monthly-pdf',
      }.entries) {
        final url = employeeRouter.buildAttendanceReportUrl(
          type: entry.key,
          companyId: 7,
          employeeId: 'EMP-001',
          attendanceReportDate: date,
        );

        expect(
          Uri.parse(url).path,
          '/employee/employee/${entry.value}/',
          reason: entry.key.name,
        );
      }
    });

    test('the query is the one the attendance router takes', () {
      final url = Uri.parse(
        employeeRouter.buildAttendanceReportUrl(
          type: AttendanceRecordType.dailyPdf,
          companyId: 7,
          employeeId: 'EMP-001',
          attendanceReportDate: date,
        ),
      );

      expect(url.queryParameters, {
        'company_id': '7',
        'employee_id': 'EMP-001',
        'date': '2026-10-01',
      });
    });

    test('a month is asked for as year and month', () {
      final url = Uri.parse(
        employeeRouter.buildAttendanceReportUrl(
          type: AttendanceRecordType.monthly,
          companyId: 7,
          employeeId: 'EMP-001',
          attendanceReportDate: date,
        ),
      );

      expect(url.queryParameters['month'], '2026-10');
    });

    test('a custom range is asked for by its two dates', () {
      final url = Uri.parse(
        employeeRouter.buildAttendanceReportUrl(
          type: AttendanceRecordType.customRangeExcel,
          companyId: 7,
          employeeId: 'EMP-001',
          attendanceReportDateFrom: DateTime(2026, 9, 1),
          attendanceReportDateTo: date,
        ),
      );

      expect(url.path, '/employee/employee/employee-custom-range-excel/');
      expect(url.queryParameters['start_date'], '2026-09-01');
      expect(url.queryParameters['end_date'], '2026-10-01');
    });

    test('Attendance Records keeps its own router', () {
      final url = Uri.parse(
        attendanceRouter.buildAttendanceReportUrl(
          type: AttendanceRecordType.dailyPdf,
          companyId: 7,
          employeeId: 'EMP-001',
          attendanceReportDate: date,
        ),
      );

      expect(url.path, endsWith('/employee-daily-pdf/'));
      expect(url.path, isNot(startsWith('/employee/employee/')));
    });
  });
}
