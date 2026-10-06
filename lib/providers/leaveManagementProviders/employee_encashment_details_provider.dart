import '../../models/audit_history_models.dart';
import '../../models/leaveManagement/employee_encashment_management_models.dart';
import '../../models/leaveManagement/my_encashment_request_models.dart';
import '../../repositories/leaveManagementRepositories/employee_encashment_management_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import 'encashment_request_details_provider_base.dart';

/// State for a single Employee Encashment Management details page. Permissions
/// (`view` / `update` / `cancel` / `submit`), the record and the update /
/// submit / cancel actions come from [EncashmentRequestDetailsProviderBase];
/// this adds the `audit-view` permission, the per-record audit history and the
/// selected employee's encashment summary for the edit form.
class EmployeeEncashmentDetailsProvider
    extends EncashmentRequestDetailsProviderBase {
  final EmployeeEncashmentManagementRepository _managementRepository;

  EmployeeEncashmentDetailsProvider({
    required EmployeeEncashmentManagementRepository repository,
  }) : _managementRepository = repository,
       super(
         repository: repository,
         permissionFeature: PermissionFeature.hrEncashment,
         extraPermissionActions: const [PermissionAction.auditView],
       );

  bool get hasAuditViewPermission => hasPermission(PermissionAction.auditView);

  @override
  Future<MyEncashableModel> fetchEncashableForEdit(
    MyEncashmentDetailModel details,
  ) {
    return _managementRepository.fetchEncashable(
      employeeId: details.employee.employeeId,
      year: details.year,
      encashmentId: details.id,
    );
  }

  // ── Audit history ─────────────────────────────────────────────────────────

  DataUiStatus _historyStatus = DataUiStatus.initial;
  String? _historyError;
  AuditHistoryByIdResponse<EmployeeEncashmentHistoryByIdData>? _historyById;

  DataUiStatus get historyStatus => _historyStatus;
  String? get historyError => _historyError;
  AuditHistoryByIdResponse<EmployeeEncashmentHistoryByIdData>?
  get historyById => _historyById;

  Future<void> fetchHistoryById(int id, {bool force = false}) async {
    if (!force && _historyStatus == DataUiStatus.loading) return;
    _historyStatus = DataUiStatus.loading;
    _historyError = null;
    notifyListeners();
    try {
      final result = await _managementRepository.fetchHistoryById(id);
      _historyById = result;
      _historyStatus = result.history.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (error) {
      _historyById = null;
      _historyStatus = DataUiStatus.error;
      _historyError =
          error.message ?? 'Failed to load encashment request history';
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
