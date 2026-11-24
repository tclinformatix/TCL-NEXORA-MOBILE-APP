import '../../models/salaryAppraisal/salary_appraisal_record_models.dart';
import '../../models/salary/salary_type_common_models.dart';
import '../../repositories/salaryAppraisalRepositories/salary_appraisal_record_repository.dart';
import '../../services/download_manager.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import 'salary_appraisal_records_provider_base.dart';

const String _networkError =
    'Network error. Please check your connection and try again.';

/// The Employee Promotion and Appraisals list (HR): the shared list state
/// plus creating an appraisal for an employee and the PDF / Excel report.
///
/// Update and delete belong to the details screen
/// (`HrSalaryAppraisalDetailsProvider`).
class HrSalaryAppraisalProvider extends SalaryAppraisalRecordsProviderBase {
  final HrSalaryAppraisalRepository _hrRepository;

  HrSalaryAppraisalProvider({required HrSalaryAppraisalRepository repository})
    : _hrRepository = repository,
      super(
        repository: repository,
        permissionFeature: PermissionFeature.hrSalaryAppraisal,
        defaultStatuses: salaryAppraisalAppliedStatuses,
        extraPermissionActions: const [
          PermissionAction.create,
          PermissionAction.export,
          PermissionAction.excelExport,
        ],
      );

  bool get hasCreatePermission => hasPermission(PermissionAction.create);
  bool get hasExportPermission => hasPermission(PermissionAction.export);
  bool get hasExcelExportPermission =>
      hasPermission(PermissionAction.excelExport);

  DataUiStatus _createStatus = DataUiStatus.initial;
  DataUiStatus _exportStatus = DataUiStatus.initial;

  DataUiStatus get createStatus => _createStatus;
  DataUiStatus get exportStatus => _exportStatus;

  /// Creates an appraisal for the employee named in [data] and returns its id
  /// (null on failure) so the screen can open it. It is saved and scheduled at
  /// once: HR's appraisals have no draft or approval step.
  Future<int?> createRecord(Map<String, dynamic> data) async {
    _createStatus = DataUiStatus.loading;
    notifyListeners();
    try {
      final created = await _hrRepository.createRecord(data);
      _createStatus = DataUiStatus.loaded;
      CustomToast.showToast(
        'Promotion/Appraisal created successfully',
        type: ToastType.success,
      );
      notifyListeners();
      await fetchRecords(page: 1);
      return created.id;
    } on ApiException catch (e) {
      _createStatus = DataUiStatus.error;
      CustomToast.showToast(
        e.message ?? 'Failed to create Promotion/Appraisal',
        type: ToastType.error,
      );
    } catch (_) {
      _createStatus = DataUiStatus.error;
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    notifyListeners();
    return null;
  }

  /// Downloads the salary change history report of the selected company, for
  /// the selected employee when one is. Null on failure (already toasted).
  Future<DownloadResult?> downloadReport({required bool excel}) async {
    final companyId = selectedCompanyId;
    if (companyId == null) {
      CustomToast.showToast(
        'Please select a company to export reports',
        type: ToastType.warning,
      );
      return null;
    }
    _exportStatus = DataUiStatus.loading;
    notifyListeners();
    try {
      final result = await _hrRepository.downloadReport(
        companyId: companyId,
        excel: excel,
        employeeId: selectedEmployeeId,
      );
      _exportStatus = DataUiStatus.loaded;
      CustomToast.showToast(
        'Exported ${excel ? 'Excel' : 'PDF'} report successfully',
        type: ToastType.success,
      );
      notifyListeners();
      return result;
    } on ApiException catch (e) {
      _exportStatus = DataUiStatus.error;
      CustomToast.showToast(
        e.message ?? 'Failed to export the report',
        type: ToastType.error,
      );
    } catch (_) {
      _exportStatus = DataUiStatus.error;
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    notifyListeners();
    return null;
  }

  @override
  void resetDataAndState() {
    _createStatus = DataUiStatus.initial;
    _exportStatus = DataUiStatus.initial;
    super.resetDataAndState();
  }
}

/// The Automated Salary Appraisals list: the shared list state, filtered by the
/// approval status. Approving, rejecting and deleting belong to the details
/// screen (`AutoSalaryAppraisalDetailsProvider`); nothing is created by hand.
class AutoSalaryAppraisalProvider extends SalaryAppraisalRecordsProviderBase {
  AutoSalaryAppraisalProvider({
    required AutoSalaryAppraisalRepository repository,
  }) : super(
         repository: repository,
         permissionFeature: PermissionFeature.automatedSalaryAppraisals,
         defaultStatuses: defaultSalaryAppraisalApprovalStatuses,
       );

  @override
  List<SalaryTypeChoice>? statusesFromUtils(SalaryAppraisalStaticUtils utils) =>
      utils.approvalStatuses;
}
