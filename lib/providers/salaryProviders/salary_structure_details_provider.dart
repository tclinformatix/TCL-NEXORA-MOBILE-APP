import 'package:dio/dio.dart' show CancelToken;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/permission_models.dart';
import '../../models/salary/salary_structure_models.dart';
import '../../models/salary/salary_type_common_models.dart';
import '../../repositories/salaryRepositories/salary_structure_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import '../selection_mode_mixin.dart';
import '../common/paged_list.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// The Salary Structure details page's state: the structure itself, its
/// components (allowance and deduction types) and the employees assigned to it.
/// Separate from the list's so opening a record never disturbs what the list is
/// filtered to.
class SalaryStructureDetailsProvider extends SafeChangeNotifier
    with SelectionModeMixin<String> {
  final SalaryStructureRepository _repository;

  SalaryStructureDetailsProvider({
    required SalaryStructureRepository repository,
  }) : _repository = repository;

  static const String _networkError =
      'Network error. Please check your connection and try again.';

  // ── Permissions ───────────────────────────────────────────────────────────

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  bool _hasViewPermission = false;
  bool _hasCreatePermission = false;
  bool _hasUpdatePermission = false;
  bool _hasDeletePermission = false;
  bool _hasAnalysisPermission = false;
  bool _hasAssignPermission = false;
  bool _hasAuditViewPermission = false;

  /// `loading` until the (forced) permission check has answered, so the screen
  /// shows a spinner instead of flashing the no-permission view.
  DataUiStatus get permissionStatus => _permissionStatus;
  bool get hasViewPermission => _hasViewPermission;

  /// Cloning a structure creates one, which is what the backend guards it with.
  bool get hasCreatePermission => _hasCreatePermission;
  bool get hasUpdatePermission => _hasUpdatePermission;
  bool get hasDeletePermission => _hasDeletePermission;

  /// Validate, compare and the company summary; the breakdown also opens to
  /// `view`.
  bool get hasAnalysisPermission => _hasAnalysisPermission;
  bool get hasAssignPermission => _hasAssignPermission;
  bool get hasAuditViewPermission => _hasAuditViewPermission;

  /// Removing an employee from a structure is guarded by `delete`.
  bool get canRemoveEmployees => _hasDeletePermission;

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
          PermissionAction.create,
          PermissionAction.update,
          PermissionAction.delete,
          PermissionAction.analysis,
          PermissionAction.assign,
          PermissionAction.auditView,
        ])
          PermissionCheckRequest(PermissionFeature.salaryStructures, action),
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
        case PermissionAction.create:
          _hasCreatePermission = result.allowed;
          break;
        case PermissionAction.update:
          _hasUpdatePermission = result.allowed;
          break;
        case PermissionAction.delete:
          _hasDeletePermission = result.allowed;
          break;
        case PermissionAction.analysis:
          _hasAnalysisPermission = result.allowed;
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

  // ── Salary types (for the edit form) ──────────────────────────────────────

  List<SalaryTypeChoice> _salaryTypes = defaultSalaryStructureTypes;

  List<SalaryTypeChoice> get salaryTypes => _salaryTypes;

  // ── Details ───────────────────────────────────────────────────────────────

  DataUiStatus _detailsStatus = DataUiStatus.initial;
  String? _detailsError;
  SalaryStructureDetailModel? _details;

  DataUiStatus get detailsStatus => _detailsStatus;
  String? get detailsError => _detailsError;
  SalaryStructureDetailModel? get details => _details;

  /// [silent] refreshes the record in place without flipping the page to its
  /// skeleton (after a component or an assignment changed).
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
      _detailsError = e.message ?? 'Failed to load salary structure';
    } catch (_) {
      if (silent && _details != null) return;
      _detailsStatus = DataUiStatus.error;
      _detailsError = _networkError;
    } finally {
      notifyListeners();
    }
  }

  /// Best effort: the edit form is fully usable on the built-in list, so a
  /// failed request is not an error worth showing.
  Future<void> fetchSalaryTypes() async {
    try {
      final utils = await _repository.fetchUtils();
      if (utils.salaryTypes.isNotEmpty) {
        _salaryTypes = utils.salaryTypes;
        notifyListeners();
      }
    } catch (_) {
      // Keep the built-in list.
    }
  }

  // ── Update / delete / clone ───────────────────────────────────────────────

  Future<bool> updateStructure(int id, Map<String, dynamic> data) async {
    bool success = false;
    try {
      await _repository.updateStructure(id, data);
      CustomToast.showToast(
        'Salary structure updated successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to update salary structure',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    if (success) await fetchDetails(id, force: true, silent: true);
    return success;
  }

  Future<bool> deleteStructure(int id) async {
    try {
      await _repository.deleteStructure(id);
      CustomToast.showToast(
        'Salary structure deleted successfully',
        type: ToastType.success,
      );
      return true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to delete salary structure',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    return false;
  }

  /// Copies the structure under [name]; returns the copy's id (`null` when it
  /// failed, after saying why).
  Future<int?> cloneStructure(int id, String name) async {
    try {
      final copy = await _repository.cloneStructure(id, {
        'structure_name': name,
      });
      CustomToast.showToast(
        'Salary structure cloned successfully',
        type: ToastType.success,
      );
      return copy.id;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to clone salary structure',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    return null;
  }

  // ── Components ────────────────────────────────────────────────────────────

  /// `allowance-<id>` / `deduction-<id>` of the component being removed, for the
  /// row's spinner; `adding` while an "Add" is in flight.
  String? _busyComponent;
  bool _addingComponents = false;

  String? get busyComponent => _busyComponent;
  bool get addingComponents => _addingComponents;
  bool get componentsBusy => _busyComponent != null || _addingComponents;

  Set<int> get allowanceIds =>
      (_details?.allowances ?? const []).map((a) => a.id).toSet();
  Set<int> get deductionIds =>
      (_details?.deductions ?? const []).map((d) => d.id).toSet();

  /// Adds [typeIds] to the structure's allowances.
  Future<bool> addAllowances(int id, Iterable<int> typeIds) => _setComponents(
    id,
    key: 'allowances',
    ids: {...allowanceIds, ...typeIds},
    success: 'Allowances added successfully',
    adding: true,
  );

  Future<bool> addDeductions(int id, Iterable<int> typeIds) => _setComponents(
    id,
    key: 'deductions',
    ids: {...deductionIds, ...typeIds},
    success: 'Deductions added successfully',
    adding: true,
  );

  Future<bool> removeAllowance(int id, int typeId) => _setComponents(
    id,
    key: 'allowances',
    ids: allowanceIds.where((e) => e != typeId).toSet(),
    success: 'Allowance removed from the structure',
    busyKey: 'allowance-$typeId',
  );

  Future<bool> removeDeduction(int id, int typeId) => _setComponents(
    id,
    key: 'deductions',
    ids: deductionIds.where((e) => e != typeId).toSet(),
    success: 'Deduction removed from the structure',
    busyKey: 'deduction-$typeId',
  );

  /// The update endpoint replaces a whole list, so the new one is sent on its
  /// own (a partial update leaves every other field alone).
  Future<bool> _setComponents(
    int id, {
    required String key,
    required Set<int> ids,
    required String success,
    bool adding = false,
    String? busyKey,
  }) async {
    if (componentsBusy) return false;
    _addingComponents = adding;
    _busyComponent = busyKey;
    notifyListeners();

    bool ok = false;
    try {
      await _repository.updateStructure(id, {key: ids.toList()..sort()});
      CustomToast.showToast(success, type: ToastType.success);
      ok = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to update the structure',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    if (ok) await fetchDetails(id, force: true, silent: true);

    _addingComponents = false;
    _busyComponent = null;
    notifyListeners();
    return ok;
  }

  // ── Assigned employees ────────────────────────────────────────────────────

  late final employeesList = PagedList<SalaryStructureEmployeeModel>(
    fetch: _fetchEmployeesPage,
    idOf: (item) => item.id,
    notify: notifyListeners,
    failure: 'Failed to load assigned employees',
  );
  int? _employeesStructureId;
  String? _employeesSearch;
  bool? _employeesStatusFilter;

  DataUiStatus get employeesStatus => employeesList.status;
  String? get employeesError => employeesList.error;
  List<SalaryStructureEmployeeModel> get employees => employeesList.items;

  /// How many employees match the current search and status filter.
  int get employeesCount => employeesList.count;
  String? get employeesSearch => _employeesSearch;
  bool? get employeesStatusFilter => _employeesStatusFilter;

  bool get employeesFiltered =>
      _employeesSearch != null || _employeesStatusFilter != null;

  List<SalaryTypeFlagOption> get employeeStatusOptions => const [
    SalaryTypeFlagOption(true, 'Active'),
    SalaryTypeFlagOption(false, 'Inactive'),
  ];

  /// Reads the employees assigned to structure [id] from the start, with the
  /// search and status filter in force. [silent] keeps the rows on screen.
  Future<void> fetchEmployees(int id, {bool silent = false}) {
    _employeesStructureId = id;
    return employeesList.refresh(silent: silent);
  }

  Future<PageResult<SalaryStructureEmployeeModel>> _fetchEmployeesPage(
    int page,
    int pageSize,
    CancelToken cancel,
  ) async {
    final response = await _repository.fetchEmployees(
      _employeesStructureId!,
      search: _employeesSearch,
      isActive: _employeesStatusFilter,
      page: page,
      pageSize: pageSize,
      cancelToken: cancel,
    );
    return (
      items: response.results,
      count: response.count,
      totalPages: response.totalPages,
    );
  }

  Future<void> searchEmployees(int id, String query) async {
    final next = query.trim().isEmpty ? null : query.trim();
    if (next == _employeesSearch) return;
    _employeesSearch = next;
    await fetchEmployees(id);
  }

  Future<void> selectEmployeeStatus(int id, bool? value) async {
    if (value == _employeesStatusFilter) return;
    _employeesStatusFilter = value;
    notifyListeners();
    await fetchEmployees(id);
  }

  Future<void> clearEmployeeFilters(int id) async {
    if (!employeesFiltered) return;
    _employeesSearch = null;
    _employeesStatusFilter = null;
    await fetchEmployees(id);
  }

  /// Every employee assigned to the structure, regardless of the tab's search
  /// and filter — what "Remove All" acts on. Pages through the list 100 at a
  /// time; `null` when a page failed (after saying why).
  Future<List<SalaryStructureEmployeeModel>?> fetchAllAssignedEmployees(
    int id,
  ) async {
    final all = <SalaryStructureEmployeeModel>[];
    try {
      var page = 1;
      while (true) {
        final response = await _repository.fetchEmployees(
          id,
          page: page,
          pageSize: 100,
        );
        all.addAll(response.results);
        if (page >= response.totalPages || response.results.isEmpty) break;
        page++;
      }
      return all;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to load the assigned employees',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    return null;
  }

  // ── Removal selection mode ────────────────────────────────────────────────

  List<SalaryStructureEmployeeModel> _allAssigned = const [];
  bool _selectionLoading = false;

  /// Every employee on the structure, loaded when selection mode starts (the
  /// tab only ever holds one page). Selection ids are their employee codes.
  List<SalaryStructureEmployeeModel> get allAssignedEmployees => _allAssigned;
  bool get selectionLoading => _selectionLoading;

  bool get allAssignedSelected =>
      _allAssigned.isNotEmpty && selectedCount >= _allAssigned.length;

  /// The selected employees, in the structure's order.
  List<SalaryStructureEmployeeModel> get selectedEmployees => _allAssigned
      .where((e) => isSelected(e.employeeCode))
      .toList(growable: false);

  /// Enters selection mode with **every** employee of the structure selected —
  /// the entry of both "Remove All" and a long press on a card. The employees
  /// are fetched first (100 at a time); returns false when that failed (after
  /// saying why) or the structure has none.
  Future<bool> startRemovalSelection(int id) async {
    if (_selectionLoading) return false;
    _selectionLoading = true;
    notifyListeners();

    final all = await fetchAllAssignedEmployees(id);
    _selectionLoading = false;
    if (all == null || all.isEmpty) {
      notifyListeners();
      if (all != null) await fetchEmployees(id);
      return false;
    }
    _allAssigned = all;
    enterSelectionMode();
    selectAll(all.map((e) => e.employeeCode));
    return true;
  }

  void toggleSelectAllAssigned() {
    if (allAssignedSelected) {
      deselectAll();
    } else {
      selectAll(_allAssigned.map((e) => e.employeeCode));
    }
  }

  void cancelRemovalSelection() {
    _allAssigned = const [];
    exitSelectionMode();
  }

  /// Assigns [employeeCodes]; all or nothing. An employee who already has an
  /// assignment is moved onto this structure.
  Future<bool> assignEmployees(
    int id, {
    required List<String> employeeCodes,
    required String effectiveFrom,
    String? effectiveTo,
    String? customBaseSalary,
    String? customHourlyRate,
    String? remarks,
  }) async {
    bool success = false;
    try {
      final result = await _repository.assignEmployees(id, {
        'employees': employeeCodes,
        'effective_from': effectiveFrom,
        'effective_to': effectiveTo,
        'custom_base_salary': customBaseSalary,
        'custom_hourly_rate': customHourlyRate,
        'remarks': remarks ?? '',
      });
      CustomToast.showToast(
        result.message ??
            'Assigned ${result.total} employee${result.total == 1 ? '' : 's'}',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to assign the employees',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    if (success) {
      await Future.wait([
        fetchDetails(id, force: true, silent: true),
        fetchEmployees(id),
      ]);
    }
    return success;
  }

  /// Removes [employeeCodes]; all or nothing. With [effectiveTo] each
  /// assignment ends on that date and stays as inactive history, otherwise it
  /// is deleted.
  Future<bool> removeEmployees(
    int id, {
    required List<String> employeeCodes,
    String? effectiveTo,
  }) async {
    bool success = false;
    try {
      final result = await _repository.removeEmployees(id, {
        'employees': employeeCodes,
        'effective_to': effectiveTo,
      });
      CustomToast.showToast(
        result.message ??
            'Removed ${result.removedCount} '
                'employee${result.removedCount == 1 ? '' : 's'}',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to remove the employees',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    if (success) {
      if (isSelectionMode) cancelRemovalSelection();
      await Future.wait([
        fetchDetails(id, force: true, silent: true),
        fetchEmployees(id, silent: true),
      ]);
    }
    return success;
  }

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
    } finally {
      notifyListeners();
    }
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  void resetState() {
    _permissionStatus = DataUiStatus.initial;
    _hasViewPermission = false;
    _hasCreatePermission = false;
    _hasUpdatePermission = false;
    _hasDeletePermission = false;
    _hasAnalysisPermission = false;
    _hasAssignPermission = false;
    _hasAuditViewPermission = false;

    _salaryTypes = defaultSalaryStructureTypes;

    _detailsStatus = DataUiStatus.initial;
    _detailsError = null;
    _details = null;
    _busyComponent = null;
    _addingComponents = false;

    employeesList.reset();
    _employeesStructureId = null;
    _employeesSearch = null;
    _employeesStatusFilter = null;
    _allAssigned = const [];
    _selectionLoading = false;
    resetSelectionMode();

    _historyStatus = DataUiStatus.initial;
    _historyError = null;
    _historyById = null;

    notifyListeners();
  }
}
