import '../../models/audit_history_models.dart';
import '../../models/salary/salary_type_common_models.dart';
import '../../repositories/salaryAppraisalRepositories/salary_increment_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import 'salary_increment_details_provider_base.dart';

/// The details page of Employee Salary Increment Management (HR): the shared
/// actions plus the record's audit history (`audit-view`).
class SalaryIncrementManagementDetailsProvider
    extends SalaryIncrementDetailsProviderBase {
  final SalaryIncrementManagementRepository _repository;

  SalaryIncrementManagementDetailsProvider({
    required SalaryIncrementManagementRepository repository,
  }) : _repository = repository,
       super(
         repository: repository,
         permissionFeature: PermissionFeature.employeeSalaryIncrementManagement,
         extraPermissionActions: const [PermissionAction.auditView],
       );

  bool get hasAuditViewPermission => hasPermission(PermissionAction.auditView);

  DataUiStatus _historyStatus = DataUiStatus.initial;
  String? _historyError;
  AuditHistoryByIdResponse<SalaryTypeHistoryByIdData>? _historyById;

  DataUiStatus get historyStatus => _historyStatus;
  String? get historyError => _historyError;
  AuditHistoryByIdResponse<SalaryTypeHistoryByIdData>? get historyById =>
      _historyById;

  Future<void> fetchHistoryById(int id, {bool force = false}) async {
    if (!force && _historyStatus == DataUiStatus.loading) return;

    _historyStatus = DataUiStatus.loading;
    _historyError = null;
    notifyListeners();

    try {
      final result = await _repository.fetchHistoryById(id);
      _historyById = result;
      _historyStatus = result.history.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (e) {
      _historyById = null;
      _historyStatus = DataUiStatus.error;
      _historyError = e.message ?? 'Failed to load history';
    } catch (_) {
      _historyById = null;
      _historyStatus = DataUiStatus.error;
      _historyError =
          'Network error. Please check your connection and try again.';
    }
    notifyListeners();
  }

  @override
  void resetState() {
    _historyStatus = DataUiStatus.initial;
    _historyError = null;
    _historyById = null;
    super.resetState();
  }
}

/// The details page of My Salary Increment Requests: the shared actions and
/// nothing else (the backend has no audit routes for the employee's side).
class MySalaryIncrementDetailsProvider
    extends SalaryIncrementDetailsProviderBase {
  MySalaryIncrementDetailsProvider({
    required MySalaryIncrementRepository repository,
  }) : super(
         repository: repository,
         permissionFeature: PermissionFeature.employeeSalaryIncrementRequest,
       );
}
