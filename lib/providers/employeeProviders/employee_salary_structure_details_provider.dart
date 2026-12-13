
import '../../models/audit_history_models.dart';
import '../../models/employee/employee_common_models.dart';
import '../../models/employee/employee_salary_structure_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/employeeRepositories/employee_salary_structure_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import 'employee_provider_mixins.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// The Employee Salary Structure details page's state, separate from the list's
/// so opening an assignment never disturbs what the list is filtered to.
class EmployeeSalaryStructureDetailsProvider extends SafeChangeNotifier
    with EmployeePermissionsMixin, EmployeeHistoryMixin {
  final EmployeeSalaryStructureRepository _repository;

  EmployeeSalaryStructureDetailsProvider({
    required EmployeeSalaryStructureRepository repository,
  }) : _repository = repository;

  // ── Permissions ───────────────────────────────────────────────────────────

  @override
  List<PermissionCheckRequest> get permissionRequests => [
    for (final action in const [
      PermissionAction.view,
      PermissionAction.update,
      PermissionAction.delete,
      PermissionAction.auditView,
    ])
      PermissionCheckRequest(
        PermissionFeature.employeeSalaryStructures,
        action,
      ),
  ];

  /// The feature is its own permission key, not the `employee` one the shared
  /// mixin's [hasPermission] reads.
  @override
  bool hasPermission(String action) =>
      isGranted(PermissionFeature.employeeSalaryStructures, action);

  bool get hasViewPermission => hasPermission(PermissionAction.view);
  bool get hasUpdatePermission => hasPermission(PermissionAction.update);
  bool get hasDeletePermission => hasPermission(PermissionAction.delete);
  bool get hasAuditViewPermission => hasPermission(PermissionAction.auditView);

  // ── Details ───────────────────────────────────────────────────────────────

  DataUiStatus _detailsStatus = DataUiStatus.initial;
  String? _detailsError;
  EmployeeSalaryStructureDetailModel? _details;

  DataUiStatus get detailsStatus => _detailsStatus;
  String? get detailsError => _detailsError;
  EmployeeSalaryStructureDetailModel? get details => _details;

  Future<void> fetchDetails(int id, {bool force = false}) async {
    if (!force && _detailsStatus == DataUiStatus.loading) return;

    _detailsStatus = DataUiStatus.loading;
    _detailsError = null;
    notifyListeners();

    try {
      _details = await _repository.fetchDetails(id);
      _detailsStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      _detailsStatus = DataUiStatus.error;
      _detailsError = e.message ?? 'Failed to load the assignment';
    } catch (_) {
      _detailsStatus = DataUiStatus.error;
      _detailsError = employeeNetworkError;
    }
    notifyListeners();
  }

  // ── Edit / delete ─────────────────────────────────────────────────────────

  /// True when saved, after which the record is read again so the page (and its
  /// salary breakdown) shows what the server now holds.
  Future<bool> updateAssignment(int id, Map<String, dynamic> data) async {
    bool success = false;
    try {
      await _repository.updateAssignment(id, data);
      CustomToast.showToast(
        'Salary structure assignment updated successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to update the salary structure assignment',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(employeeNetworkError, type: ToastType.error);
    }
    if (success) await fetchDetails(id, force: true);
    return success;
  }

  Future<bool> deleteAssignment(int id) async {
    try {
      await _repository.deleteAssignment(id);
      CustomToast.showToast(
        'Salary structure assignment deleted successfully',
        type: ToastType.success,
      );
      return true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to delete the salary structure assignment',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(employeeNetworkError, type: ToastType.error);
    }
    return false;
  }

  // ── History ───────────────────────────────────────────────────────────────

  @override
  Future<AuditHistoryByIdResponse<EmployeeHistoryByIdData>> requestHistoryById(
    String id,
  ) => _repository.fetchHistoryById(id);

  // ── Reset ─────────────────────────────────────────────────────────────────

  void resetState() {
    resetPermissions();
    resetHistory();

    _detailsStatus = DataUiStatus.initial;
    _detailsError = null;
    _details = null;

    notifyListeners();
  }
}
