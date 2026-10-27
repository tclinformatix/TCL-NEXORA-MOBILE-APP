import '../../utils/api_endpoints.dart';
import '../attendanceRepositories/attendance_record_repository.dart';

/// The attendance report routes as the employee router mounts them
/// (`/employee/employee/employee-daily-report/` and its siblings), which the
/// `employee` permission guards. Same requests and files as Attendance Records'
/// own, so the Employee Details page can reuse its report sheets.
class EmployeeReportsRepository extends AttendanceRecordRepository {
  EmployeeReportsRepository({
    required super.apiService,
    required super.downloadManager,
    super.backend,
  }) : super(employeeReportsBaseUrl: ApiEndpoints.employeesBaseUrl);
}
