import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/permission_models.dart';
import '../../models/salaryAppraisal/salary_appraisal_models.dart';
import '../../models/salary/salary_type_common_models.dart';
import '../../repositories/salaryAppraisalRepositories/salary_appraisal_setting_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import '../selection_mode_mixin.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// The Company Salary Appraisal Setting details page's state: the setting and
/// its exempted employees. Separate from the list's so opening a record never
/// disturbs what the list is filtered to.
///
/// The exempted employees come whole with the details (no pagination), so the
/// search over them is local. The backend only knows them as a list on the
/// setting: adding or removing rewrites it through the update route, so both
/// need the `update` permission. Removing is a selection mode over that list;
/// it is keyed by employee code.
class SalaryAppraisalSettingDetailsProvider extends SafeChangeNotifier
    with SelectionModeMixin<String> {
  final SalaryAppraisalSettingRepository _repository;

  SalaryAppraisalSettingDetailsProvider({
    required SalaryAppraisalSettingRepository repository,
  }) : _repository = repository;

  static const String _networkError =
      'Network error. Please check your connection and try again.';

  // ── Permissions ───────────────────────────────────────────────────────────

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  bool _hasViewPermission = false;
  bool _hasUpdatePermission = false;
  bool _hasDeletePermission = false;
  bool _hasAuditViewPermission = false;

  /// `loading` until the (forced) permission check has answered, so the screen
  /// shows a spinner instead of flashing the no-permission view.
  DataUiStatus get permissionStatus => _permissionStatus;
  bool get hasViewPermission => _hasViewPermission;
  bool get hasUpdatePermission => _hasUpdatePermission;
  bool get hasDeletePermission => _hasDeletePermission;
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
          PermissionAction.auditView,
        ])
          PermissionCheckRequest(
            PermissionFeature.companySalaryAppraisalSettings,
            action,
          ),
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
  SalaryAppraisalSettingDetailModel? _details;

  DataUiStatus get detailsStatus => _detailsStatus;
  String? get detailsError => _detailsError;
  SalaryAppraisalSettingDetailModel? get details => _details;

  /// [silent] refreshes the record in place without flipping the page to its
  /// skeleton (after the exempted list changed).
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
    } on ApiException catch (e) {
      if (silent && _details != null) return;
      _detailsStatus = DataUiStatus.error;
      _detailsError = e.message ?? 'Failed to load salary appraisal setting';
    } catch (_) {
      if (silent && _details != null) return;
      _detailsStatus = DataUiStatus.error;
      _detailsError = _networkError;
    } finally {
      notifyListeners();
    }
  }

  // ── Update / delete ───────────────────────────────────────────────────────

  Future<bool> updateSetting(int id, Map<String, dynamic> data) {
    return _saveSetting(
      id,
      data,
      successMessage: 'Salary appraisal setting updated successfully',
      failureMessage: 'Failed to update salary appraisal setting',
    );
  }

  Future<bool> deleteSetting(int id) async {
    try {
      await _repository.deleteSetting(id);
      CustomToast.showToast(
        'Salary appraisal setting deleted successfully',
        type: ToastType.success,
      );
      return true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to delete salary appraisal setting',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    return false;
  }

  Future<bool> _saveSetting(
    int id,
    Map<String, dynamic> data, {
    required String successMessage,
    required String failureMessage,
  }) async {
    bool success = false;
    try {
      await _repository.updateSetting(id, data);
      CustomToast.showToast(successMessage, type: ToastType.success);
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(e.message ?? failureMessage, type: ToastType.error);
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    if (success) await fetchDetails(id, force: true, silent: true);
    return success;
  }

  // ── Exempted employees ────────────────────────────────────────────────────

  String _exemptSearch = '';

  /// What the exempted list is filtered by (empty when it isn't).
  String get exemptSearch => _exemptSearch;

  List<SalaryAppraisalExemptedEmployee> get allExempted =>
      _details?.skipEmployees ?? const [];

  /// The exempted employees matching the search, in the backend's order.
  List<SalaryAppraisalExemptedEmployee> get exemptedEmployees {
    final all = allExempted;
    if (_exemptSearch.isEmpty) return all;
    return all.where((e) => e.matches(_exemptSearch)).toList(growable: false);
  }

  bool get exemptFiltered => _exemptSearch.isNotEmpty;

  /// Adding and removing rewrite the setting's list through its update route.
  bool get canChangeExempted => _hasUpdatePermission;

  void setExemptSearch(String query) {
    final next = query.trim();
    if (next == _exemptSearch) return;
    _exemptSearch = next;
    notifyListeners();
  }

  /// Exempts [employeeCodes] on top of the ones already exempted. The backend
  /// replaces the list, so the whole new list is sent.
  Future<bool> addExemptedEmployees(
    int id, {
    required List<String> employeeCodes,
  }) {
    final merged = <String>{...?_details?.skipEmployeeCodes, ...employeeCodes};
    return _saveSetting(
      id,
      {'skip_employees': merged.toList(growable: false)},
      successMessage: employeeCodes.length == 1
          ? 'Employee exempted successfully'
          : '${employeeCodes.length} employees exempted successfully',
      failureMessage: 'Failed to exempt the employees',
    );
  }

  /// Takes [employeeCodes] off the exempted list; they become eligible for the
  /// next yearly run. Ends selection mode on success.
  Future<bool> removeExemptedEmployees(
    int id, {
    required List<String> employeeCodes,
  }) async {
    final removing = employeeCodes.toSet();
    final remaining = [
      for (final code in _details?.skipEmployeeCodes ?? const <String>[])
        if (!removing.contains(code)) code,
    ];
    final success = await _saveSetting(
      id,
      {'skip_employees': remaining},
      successMessage: employeeCodes.length == 1
          ? 'Exemption removed successfully'
          : '${employeeCodes.length} exemptions removed successfully',
      failureMessage: 'Failed to remove the exemptions',
    );
    if (success && isSelectionMode) cancelRemovalSelection();
    return success;
  }

  // ── Removal selection ─────────────────────────────────────────────────────

  /// Whether every exempted employee (not just the ones the search shows) is
  /// selected.
  bool get allExemptedSelected =>
      allExempted.isNotEmpty && selectedCount >= allExempted.length;

  /// The selected employees, in list order.
  List<SalaryAppraisalExemptedEmployee> get selectedEmployees => [
    for (final e in allExempted)
      if (isSelected(e.employeeId)) e,
  ];

  /// Enters selection mode with **every** exempted employee selected. Both the
  /// "Remove Exempted Employees" action and a long press on a card come here;
  /// the user then unselects any they want to keep.
  void startRemovalSelection() {
    if (isSelectionMode || allExempted.isEmpty) return;
    enterSelectionMode();
    selectAll(allExempted.map((e) => e.employeeId));
  }

  void toggleSelectAllExempted() {
    if (allExemptedSelected) {
      deselectAll();
    } else {
      selectAll(allExempted.map((e) => e.employeeId));
    }
  }

  void cancelRemovalSelection() => exitSelectionMode();

  // ── History ───────────────────────────────────────────────────────────────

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
      _historyError = _networkError;
    }
    notifyListeners();
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  void resetState() {
    _permissionStatus = DataUiStatus.initial;
    _hasViewPermission = false;
    _hasUpdatePermission = false;
    _hasDeletePermission = false;
    _hasAuditViewPermission = false;

    _detailsStatus = DataUiStatus.initial;
    _detailsError = null;
    _details = null;

    _exemptSearch = '';
    resetSelectionMode();

    _historyStatus = DataUiStatus.initial;
    _historyError = null;
    _historyById = null;

    notifyListeners();
  }
}
