import 'package:flutter/foundation.dart' show Listenable;

import '../../models/attendance/attendance_records_models.dart';
import '../../models/attendance/attendance_report_edit_models.dart';
import '../../repositories/attendanceRepositories/attendance_record_repository.dart';

/// Whose attendance is reported on: the employee, as the report sheets name
/// them.
class EmployeeReportSubject {
  final String employeeId;
  final String name;
  final String? designation;
  final String? department;

  const EmployeeReportSubject({
    required this.employeeId,
    required this.name,
    this.designation,
    this.department,
  });

  factory EmployeeReportSubject.fromRecord(AttendanceRecordListItemModel item) {
    return EmployeeReportSubject(
      employeeId: item.employee,
      name: item.employeeName,
      designation: item.designation,
      department: item.employeeDepartment,
    );
  }
}

/// A report source whose weekly and monthly days can also be edited. Only
/// Attendance Records is one: the Employee Details reports are read-only. The
/// rights are `manual-attendance`'s, not the report page's own.
abstract interface class EmployeeReportAttendanceEditor {
  bool get canUpdateAttendance;
  bool get canCreateAttendance;

  /// Saves the [rows] all or nothing, throwing an `ApiException` on refusal.
  Future<ReportAttendanceSaveResult> saveAttendanceDays({
    required int companyId,
    required String employeeId,
    required String remarks,
    required List<Map<String, dynamic>> rows,
  });
}

/// Where the employee attendance reports (daily, weekly, monthly and the custom
/// range export) come from. The Attendance Records screen and the Employee
/// Details page show the same sheets over the same report answers; they differ
/// in the permission feature and the router they go through, which is what a
/// source stands for.
abstract interface class EmployeeReportSource implements Listenable {
  /// The date the report sheets open on.
  DateTime get reportDate;

  int? get reportCompanyId;
  String? get reportCompanyName;

  bool get canExportPdf;
  bool get canExportExcel;

  /// A report file is being built and saved.
  bool get isDownloadingReport;

  Future<EmployeeDailyReportModel> fetchDailyReport({
    required int companyId,
    required String employeeId,
    required DateTime date,
  });

  Future<EmployeePeriodReportModel> fetchPeriodReport({
    required int companyId,
    required String employeeId,
    required DateTime date,
    required bool monthly,
  });

  /// Saves the report of [type] to Downloads. A day report takes [date]; the
  /// custom range takes [from] and [to].
  Future<void> downloadReport({
    required AttendanceRecordType type,
    required int companyId,
    required String employeeId,
    DateTime? date,
    DateTime? from,
    DateTime? to,
  });
}
