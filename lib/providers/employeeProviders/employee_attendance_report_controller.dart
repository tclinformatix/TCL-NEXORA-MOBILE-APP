
import '../../models/attendance/attendance_records_models.dart';
import '../../repositories/attendanceRepositories/attendance_record_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../widgets/general/show_toast_message.dart';
import '../attendanceProviders/employee_report_source.dart';
import 'employee_provider_mixins.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// The attendance reports of one employee, reached through the employee router
/// (`/employee/employee/employee-daily-report/` and its siblings) and so
/// guarded by the `employee` feature: the Employee Details page's source for
/// the same report sheets Attendance Records shows. The company the reports are
/// scoped on is the employee's own.
class EmployeeAttendanceReportController extends SafeChangeNotifier
    implements EmployeeReportSource {
  final AttendanceRecordRepository _repository;

  @override
  final int? reportCompanyId;
  @override
  final String? reportCompanyName;
  @override
  final bool canExportPdf;
  @override
  final bool canExportExcel;

  EmployeeAttendanceReportController({
    required AttendanceRecordRepository repository,
    required this.reportCompanyId,
    required this.reportCompanyName,
    required this.canExportPdf,
    required this.canExportExcel,
  }) : _repository = repository;

  DataUiStatus _status = DataUiStatus.initial;

  @override
  DateTime get reportDate => DateTime.now();

  @override
  bool get isDownloadingReport => _status == DataUiStatus.loading;

  @override
  Future<EmployeeDailyReportModel> fetchDailyReport({
    required int companyId,
    required String employeeId,
    required DateTime date,
  }) => _repository.fetchAttendanceReport(
    type: AttendanceRecordType.daily,
    companyId: companyId,
    employeeId: employeeId,
    date: date,
    parser: EmployeeDailyReportModel.fromJson,
  );

  @override
  Future<EmployeePeriodReportModel> fetchPeriodReport({
    required int companyId,
    required String employeeId,
    required DateTime date,
    required bool monthly,
  }) => _repository.fetchAttendanceReport(
    type: monthly ? AttendanceRecordType.monthly : AttendanceRecordType.weekly,
    companyId: companyId,
    employeeId: employeeId,
    date: date,
    parser: EmployeePeriodReportModel.fromJson,
  );

  @override
  Future<void> downloadReport({
    required AttendanceRecordType type,
    required int companyId,
    required String employeeId,
    DateTime? date,
    DateTime? from,
    DateTime? to,
  }) async {
    _status = DataUiStatus.loading;
    notifyListeners();
    try {
      final result = await _repository.downloadAttendanceReport(
        type: type,
        companyId: companyId,
        employeeId: employeeId,
        attendanceReportDate: date,
        attendanceReportDateFrom: from,
        attendanceReportDateTo: to,
      );
      _status = DataUiStatus.loaded;
      CustomToast.showToast('Download Successful:\n${result?.fileName}');
    } on ApiException catch (e) {
      _status = DataUiStatus.error;
      CustomToast.showToast(
        e.message ?? 'Download failed',
        type: ToastType.error,
      );
    } catch (_) {
      _status = DataUiStatus.error;
      CustomToast.showToast(employeeNetworkError, type: ToastType.error);
    }
    notifyListeners();
  }
}
