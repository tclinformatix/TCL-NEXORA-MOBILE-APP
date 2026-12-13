import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/businessCompany/company_designation_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/businessCompanyRepositories/company_designation_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import '../selection_mode_mixin.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// One company designation's details page: the record, update, delete, history,
/// and the employees holding it (give it to more, take it from some).
///
/// Separate from the list provider so opening a page never changes what the
/// list is filtered to. The employees arrive **whole** with the record — there
/// is no pagination — so the Assigned Employees tab searches them on the
/// device, and removal is a selection mode over that list (ids are employee
/// codes).
class CompanyDesignationDetailsProvider extends SafeChangeNotifier
    with SelectionModeMixin<String> {
  final CompanyDesignationRepository _repository;

  CompanyDesignationDetailsProvider({
    required CompanyDesignationRepository repository,
  }) : _repository = repository;

  static const String _networkError =
      'Network error. Please check your connection and try again.';

  // ── Permissions ───────────────────────────────────────────────────────────

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  bool _hasViewPermission = false;
  bool _hasUpdatePermission = false;
  bool _hasDeletePermission = false;
  bool _hasAssignPermission = false;
  bool _hasAuditViewPermission = false;

  /// `loading` until the (forced) permission check has answered, so the screen
  /// shows a spinner instead of flashing the no-permission view.
  DataUiStatus get permissionStatus => _permissionStatus;
  bool get hasViewPermission => _hasViewPermission;
  bool get hasUpdatePermission => _hasUpdatePermission;
  bool get hasDeletePermission => _hasDeletePermission;

  /// Assigning employees to the designation and removing them from it.
  bool get hasAssignPermission => _hasAssignPermission;
  bool get hasAuditViewPermission => _hasAuditViewPermission;

  Future<void> checkPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    notifyListeners();

    final permissions = context.read<PermissionsProvider>();
    final results = await permissions.bulkCheckPermissions(
      requests: [
        for (final action in [
          PermissionAction.view,
          PermissionAction.update,
          PermissionAction.delete,
          PermissionAction.assign,
          PermissionAction.auditView,
        ])
          PermissionCheckRequest(PermissionFeature.designation, action),
      ],
      userId:
          permissions.loadedUserId ??
          context.read<AuthProvider>().currentUser!.username,
      forceRefresh: forceRefresh,
    );

    for (final result in results) {
      switch (result.action) {
        case PermissionAction.view:
          _hasViewPermission = result.allowed;
          break;
        case PermissionAction.update:
          _hasUpdatePermission = result.allowed;
          break;
        case PermissionAction.delete:
          _hasDeletePermission = result.allowed;
          break;
        case PermissionAction.assign:
          _hasAssignPermission = result.allowed;
          break;
        case PermissionAction.auditView:
          _hasAuditViewPermission = result.allowed;
          break;
      }
    }
    _permissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  // ── Details ───────────────────────────────────────────────────────────────

  DataUiStatus _detailsStatus = DataUiStatus.initial;
  String? _detailsError;
  CompanyDesignationDetailModel? _details;

  DataUiStatus get detailsStatus => _detailsStatus;
  String? get detailsError => _detailsError;
  CompanyDesignationDetailModel? get details => _details;

  /// [silent] refreshes the record in place without flipping the page to its
  /// skeleton (after the employees changed).
  Future<void> fetchDetails(
    int id, {
    bool force = false,
    bool silent = false,
  }) async {
    if (!force && _detailsStatus == DataUiStatus.loading) return;

    if (!silent) {
      _detailsStatus = DataUiStatus.loading;
      _detailsError = null;
      notifyListeners();
    }

    try {
      _details = await _repository.fetchDetails(id);
      _detailsStatus = DataUiStatus.loaded;
      _detailsError = null;
      _dropVanishedSelection();
    } on ApiException catch (e) {
      if (silent && _details != null) return;
      _detailsStatus = DataUiStatus.error;
      _detailsError = e.message ?? 'Failed to load company designation';
    } catch (_) {
      if (silent && _details != null) return;
      _detailsStatus = DataUiStatus.error;
      _detailsError = _networkError;
    } finally {
      notifyListeners();
    }
  }

  // ── Update / delete ───────────────────────────────────────────────────────

  Future<bool> updateDesignation(
    int id,
    CompanyDesignationFormData data,
  ) async {
    bool success = false;
    try {
      await _repository.updateDesignation(id, data);
      CustomToast.showToast(
        'Company designation updated successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to update company designation',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    if (success) await fetchDetails(id, force: true, silent: true);
    return success;
  }

  /// A designation that employees still hold is refused with a 400 whose reason
  /// is toasted; the page stays.
  Future<bool> deleteDesignation(int id) async {
    try {
      await _repository.deleteDesignation(id);
      CustomToast.showToast(
        'Company designation deleted successfully',
        type: ToastType.success,
      );
      return true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to delete company designation',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    return false;
  }

  // ── Assigned employees ────────────────────────────────────────────────────

  String _employeeSearch = '';

  /// What the employee list is filtered by (empty when it isn't).
  String get employeeSearch => _employeeSearch;

  /// Every active employee holding the designation.
  List<DesignationEmployee> get allEmployees => _details?.employees ?? const [];

  /// The employees matching the search, in the backend's order (by code).
  List<DesignationEmployee> get employees {
    final all = allEmployees;
    if (_employeeSearch.isEmpty) return all;
    return all.where((e) => e.matches(_employeeSearch)).toList(growable: false);
  }

  bool get employeesFiltered => _employeeSearch.isNotEmpty;

  void setEmployeeSearch(String query) {
    final next = query.trim();
    if (next == _employeeSearch) return;
    _employeeSearch = next;
    notifyListeners();
  }

  /// Gives [employeeIds] this designation through `bulk-assign/`. The call can
  /// succeed while skipping some, so the result is handed back; null when it
  /// failed (the reason was toasted).
  Future<DesignationEmployeeActionResult?> assignEmployees(
    int designationId, {
    required List<String> employeeIds,
  }) async {
    try {
      final result = await _repository.assignEmployees(
        designationId: designationId,
        employeeIds: employeeIds,
      );
      CustomToast.showToast(
        result.message.isNotEmpty
            ? result.message
            : 'Employees assigned to the designation successfully',
        type: result.succeeded > 0 ? ToastType.success : ToastType.warning,
      );
      await fetchDetails(designationId, force: true, silent: true);
      return result;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to assign the employees',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    return null;
  }

  /// Leaves [employees] without a designation, one request each (the backend
  /// has no bulk removal). Always ends selection mode: what was done is told in
  /// the result, whose skipped employees are the ones that could not be
  /// removed, and the page is refreshed to show who is left.
  Future<DesignationEmployeeActionResult> removeEmployees(
    int designationId, {
    required List<DesignationEmployee> employees,
  }) async {
    final result = await _repository.removeEmployees(
      designationId: designationId,
      employees: employees,
    );
    CustomToast.showToast(
      _removalMessage(result),
      type: result.succeeded == 0
          ? ToastType.error
          : result.hasSkipped
          ? ToastType.warning
          : ToastType.success,
    );
    if (isSelectionMode) exitSelectionMode();
    if (result.succeeded > 0) {
      await fetchDetails(designationId, force: true, silent: true);
    }
    return result;
  }

  static String _removalMessage(DesignationEmployeeActionResult result) {
    final noun = result.totalRequested == 1 ? 'employee' : 'employees';
    if (result.succeeded == 0) return 'Could not remove the $noun';
    if (result.hasSkipped) {
      return 'Removed ${result.succeeded} of ${result.totalRequested} $noun '
          'from the designation';
    }
    return 'Removed ${result.succeeded} $noun from the designation';
  }

  // ── Removal selection ─────────────────────────────────────────────────────

  /// Whether every assigned employee (not just the ones the search shows) is
  /// selected.
  bool get allEmployeesSelected =>
      allEmployees.isNotEmpty && selectedCount >= allEmployees.length;

  /// The selected employees, in list order.
  List<DesignationEmployee> get selectedEmployees => [
    for (final e in allEmployees)
      if (isSelected(e.employeeId)) e,
  ];

  /// Enters selection mode for removing employees, optionally with
  /// [employeeId] already ticked (the long-press on a card). Needs the
  /// `assign` permission and someone to remove.
  void startRemovalSelection([String? employeeId]) {
    if (isSelectionMode || !_hasAssignPermission || allEmployees.isEmpty) {
      return;
    }
    enterSelectionMode(employeeId);
  }

  void toggleSelectAllEmployees() {
    if (allEmployeesSelected) {
      deselectAll();
    } else {
      selectAll(allEmployees.map((e) => e.employeeId));
    }
  }

  void cancelRemovalSelection() => exitSelectionMode();

  /// A refresh can take someone out of the designation (another session changed
  /// them); they can no longer be selected, and the mode ends with nobody left
  /// to remove.
  void _dropVanishedSelection() {
    if (!isSelectionMode) return;
    final present = {for (final e in allEmployees) e.employeeId};
    selectedIds.removeWhere((id) => !present.contains(id));
    if (present.isEmpty) exitSelectionMode();
  }

  // ── History ───────────────────────────────────────────────────────────────

  DataUiStatus _historyStatus = DataUiStatus.initial;
  String? _historyError;
  AuditHistoryByIdResponse<CompanyDesignationHistoryByIdData>? _historyById;

  DataUiStatus get historyStatus => _historyStatus;
  String? get historyError => _historyError;
  AuditHistoryByIdResponse<CompanyDesignationHistoryByIdData>?
  get historyById => _historyById;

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
      _historyError = _networkError;
    } finally {
      notifyListeners();
    }
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  /// Called when the page opens, so a previous record never shows while the new
  /// one loads.
  void resetState() {
    _permissionStatus = DataUiStatus.initial;
    _detailsStatus = DataUiStatus.initial;
    _historyStatus = DataUiStatus.initial;
    _detailsError = null;
    _historyError = null;
    _details = null;
    _historyById = null;
    _employeeSearch = '';
    _hasViewPermission = false;
    _hasUpdatePermission = false;
    _hasDeletePermission = false;
    _hasAssignPermission = false;
    _hasAuditViewPermission = false;
    resetSelectionMode();
    notifyListeners();
  }
}
