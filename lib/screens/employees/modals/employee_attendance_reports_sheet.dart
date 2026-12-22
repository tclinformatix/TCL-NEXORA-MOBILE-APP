import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';

import '../../../providers/attendanceProviders/employee_report_source.dart';
import '../../../providers/employeeProviders/employee_attendance_report_controller.dart';
import '../../../repositories/employeeRepositories/employee_reports_repository.dart';
import '../../attendance/modals/employee_report_modals.dart';

/// Opens the attendance report sheets of Attendance Records (daily, weekly,
/// monthly, custom range) for one employee, reading and downloading through the
/// employee router. [companyId] scopes the reports; the date can be changed on
/// the first sheet, as there is no attendance day to start from.
Future<void> showEmployeeAttendanceReports(
  BuildContext context, {
  required EmployeeReportSubject subject,
  required int companyId,
  required String? companyName,
  required bool canExportPdf,
  required bool canExportExcel,
}) async {
  final controller = EmployeeAttendanceReportController(
    repository: context.read<EmployeeReportsRepository>(),
    reportCompanyId: companyId,
    reportCompanyName: companyName,
    canExportPdf: canExportPdf,
    canExportExcel: canExportExcel,
  );
  await showAppSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    requestFocus: false,
    builder: (_) => EmployeeReportTypeModal(
      subject: subject,
      source: controller,
      allowDateChange: true,
    ),
  );
  controller.dispose();
}
