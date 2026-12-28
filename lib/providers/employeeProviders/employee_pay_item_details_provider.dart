
import '../../models/audit_history_models.dart';
import '../../models/employee/employee_common_models.dart';
import '../../models/employee/employee_pay_item_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/employeeRepositories/employee_pay_item_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import 'employee_provider_mixins.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// The details page's state of Employee Benefits / Employee Deductions, separate
/// from the list's so opening a record never disturbs what the list is filtered
/// to. One class for both ([EmployeeBenefitDetailsProvider] /
/// [EmployeeDeductionDetailsProvider] only name the feature and repository).
class EmployeePayItemDetailsProvider extends SafeChangeNotifier
    with EmployeePermissionsMixin, EmployeeHistoryMixin {
  final EmployeePayItemRepository repository;

  /// The permission feature key (`employee-allowances` / `employee-deductions`).
  final String feature;

  EmployeePayItemDetailsProvider({
    required this.repository,
    required this.feature,
  });

  String get _noun => repository.kind.isDeduction ? 'deduction' : 'benefit';

  // ── Permissions ───────────────────────────────────────────────────────────

  @override
  List<PermissionCheckRequest> get permissionRequests => [
    for (final action in const [
      PermissionAction.view,
      PermissionAction.update,
      PermissionAction.delete,
      PermissionAction.auditView,
    ])
      PermissionCheckRequest(feature, action),
  ];

  @override
  bool hasPermission(String action) => isGranted(feature, action);

  bool get hasViewPermission => hasPermission(PermissionAction.view);
  bool get hasUpdatePermission => hasPermission(PermissionAction.update);
  bool get hasDeletePermission => hasPermission(PermissionAction.delete);
  bool get hasAuditViewPermission => hasPermission(PermissionAction.auditView);

  // ── Details ───────────────────────────────────────────────────────────────

  DataUiStatus _detailsStatus = DataUiStatus.initial;
  String? _detailsError;
  EmployeePayItemDetail? _details;

  DataUiStatus get detailsStatus => _detailsStatus;
  String? get detailsError => _detailsError;
  EmployeePayItemDetail? get details => _details;

  Future<void> fetchDetails(int id, {bool force = false}) async {
    if (!force && _detailsStatus == DataUiStatus.loading) return;

    _detailsStatus = DataUiStatus.loading;
    _detailsError = null;
    notifyListeners();

    try {
      _details = await repository.fetchDetails(id);
      _detailsStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      _detailsStatus = DataUiStatus.error;
      _detailsError = e.message ?? 'Failed to load the employee $_noun';
    } catch (_) {
      _detailsStatus = DataUiStatus.error;
      _detailsError = employeeNetworkError;
    }
    notifyListeners();
  }

  // ── Edit / delete ─────────────────────────────────────────────────────────

  /// True when saved, after which the record is read again so the page shows
  /// what the server now holds.
  Future<bool> updateItem(int id, Map<String, dynamic> data) async {
    bool success = false;
    try {
      await repository.update(id, data);
      CustomToast.showToast(
        'Employee $_noun updated successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to update the employee $_noun',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(employeeNetworkError, type: ToastType.error);
    }
    if (success) await fetchDetails(id, force: true);
    return success;
  }

  Future<bool> deleteItem(int id) async {
    try {
      await repository.delete(id);
      CustomToast.showToast(
        'Employee $_noun deleted successfully',
        type: ToastType.success,
      );
      return true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to delete the employee $_noun',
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
  ) => repository.fetchHistoryById(id);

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

/// Employee Benefits' details state.
class EmployeeBenefitDetailsProvider extends EmployeePayItemDetailsProvider {
  EmployeeBenefitDetailsProvider({
    required EmployeeBenefitRepository repository,
  }) : super(
         repository: repository,
         feature: PermissionFeature.employeeAllowances,
       );
}

/// Employee Deductions' details state.
class EmployeeDeductionDetailsProvider extends EmployeePayItemDetailsProvider {
  EmployeeDeductionDetailsProvider({
    required EmployeeDeductionRepository repository,
  }) : super(
         repository: repository,
         feature: PermissionFeature.employeeDeductions,
       );
}
