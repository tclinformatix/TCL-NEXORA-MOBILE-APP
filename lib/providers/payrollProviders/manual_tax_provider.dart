import 'package:dio/dio.dart' show CancelToken;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/payroll/manual_tax_models.dart';
import '../../models/payroll/tax_common_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/payrollRepositories/manual_tax_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import '../permissions_provider.dart';
import '../common/paged_list.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

class ManualTaxProvider extends SafeChangeNotifier {
  final ManualTaxRepository _repository;

  ManualTaxProvider({required ManualTaxRepository repository})
    : _repository = repository;

  static const String _networkError =
      'Network error. Please check your connection and try again.';

  // ── Permissions ───────────────────────────────────────────────────────────

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  bool _hasViewPermission = false;
  bool _hasCreatePermission = false;
  bool _hasUpdatePermission = false;
  bool _hasDeletePermission = false;
  bool _hasAuditViewPermission = false;
  bool _hasAuditViewModelPermission = false;

  /// `loading` until the (forced) permission check has answered, so the screen
  /// shows a spinner instead of flashing the no-permission view.
  DataUiStatus get permissionStatus => _permissionStatus;
  bool get hasViewPermission => _hasViewPermission;
  bool get hasCreatePermission => _hasCreatePermission;
  bool get hasUpdatePermission => _hasUpdatePermission;
  bool get hasDeletePermission => _hasDeletePermission;
  bool get hasAuditViewPermission => _hasAuditViewPermission;
  bool get hasAuditViewModelPermission => _hasAuditViewModelPermission;

  Future<void> checkActionPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    notifyListeners();

    final permissionProvider = context.read<PermissionsProvider>();

    final results = await permissionProvider.bulkCheckPermissions(
      requests: [
        for (final action in const [
          PermissionAction.view,
          PermissionAction.create,
          PermissionAction.update,
          PermissionAction.delete,
          PermissionAction.auditView,
          PermissionAction.auditViewModel,
        ])
          PermissionCheckRequest(PermissionFeature.manualTax, action),
      ],
      userId:
          permissionProvider.loadedUserId ??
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
        case PermissionAction.auditView:
          _hasAuditViewPermission = result.allowed;
          break;
        case PermissionAction.auditViewModel:
          _hasAuditViewModelPermission = result.allowed;
          break;
      }
    }
    _permissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  // ── Statuses / errors ─────────────────────────────────────────────────────

  DataUiStatus _utilsStatus = DataUiStatus.initial;
  DataUiStatus _historyByIdStatus = DataUiStatus.initial;

  String? _utilsError;
  String? _historyByIdError;

  DataUiStatus get utilsStatus => _utilsStatus;
  DataUiStatus get listStatus => list.status;
  DataUiStatus get historyByIdStatus => _historyByIdStatus;

  String? get utilsError => _utilsError;
  String? get listError => list.error;
  String? get historyByIdError => _historyByIdError;

  // ── Filters ───────────────────────────────────────────────────────────────

  List<TaxCompanyModel> _companies = const [];
  int? _selectedCompanyId;
  int? _selectedLocationId;
  int? _selectedDepartmentId;
  int? _selectedDesignationId;
  String? _selectedEmployeeId;
  String? _searchQuery;

  List<TaxCompanyModel> get filterCompanies => _companies;
  int? get selectedCompanyId => _selectedCompanyId;
  int? get selectedLocationId => _selectedLocationId;
  int? get selectedDepartmentId => _selectedDepartmentId;
  int? get selectedDesignationId => _selectedDesignationId;
  String? get selectedEmployeeId => _selectedEmployeeId;

  TaxCompanyModel? get selectedCompany {
    final id = _selectedCompanyId;
    if (id == null) return null;
    for (final c in _companies) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// Whether the list is narrowed by anything but the company.
  bool get hasActiveFilters =>
      _selectedLocationId != null ||
      _selectedDepartmentId != null ||
      _selectedDesignationId != null ||
      _selectedEmployeeId != null ||
      _searchQuery != null;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount =>
      (_selectedLocationId != null ? 1 : 0) +
      (_selectedDepartmentId != null ? 1 : 0) +
      (_selectedDesignationId != null ? 1 : 0) +
      (_selectedEmployeeId != null ? 1 : 0);

  // ── Pickers ───────────────────────────────────────────────────────────────
  //
  // All four are searched on the server, 20 a page. A location narrows the
  // department and employee lists and a department narrows the employee list
  // (the backend's own rule); the designation list is never narrowed.

  final PagedOptionList<TaxScopeOption> locationOptions =
      PagedOptionList<TaxScopeOption>();
  final PagedOptionList<TaxScopeOption> departmentOptions =
      PagedOptionList<TaxScopeOption>();
  final PagedOptionList<TaxScopeOption> designationOptions =
      PagedOptionList<TaxScopeOption>();
  final PagedOptionList<ManualTaxEmployeeOption> employeeOptions =
      PagedOptionList<ManualTaxEmployeeOption>();

  /// The create form's own employee picker: the company's employees, not
  /// narrowed by the filters.
  final PagedOptionList<ManualTaxEmployeeOption> formEmployeeOptions =
      PagedOptionList<ManualTaxEmployeeOption>();

  PagedOptionFetcher<TaxScopeOption> _scopeFetcher(
    ManualTaxOptionKind kind,
    int companyId,
  ) {
    return (search, pageParams) async {
      try {
        final response = await _repository.fetchOptions(
          companyId: companyId,
          kinds: {kind},
          locationId: _selectedLocationId,
          departmentId: _selectedDepartmentId,
          search: search,
          pageParams: pageParams,
        );
        return switch (kind) {
          ManualTaxOptionKind.location => response.locations,
          ManualTaxOptionKind.department => response.departments,
          _ => response.designations,
        };
      } catch (_) {
        return null;
      }
    };
  }

  PagedOptionFetcher<ManualTaxEmployeeOption> _employeeFetcher(
    int companyId, {
    required bool scoped,
  }) {
    return (search, pageParams) async {
      try {
        final response = await _repository.fetchOptions(
          companyId: companyId,
          kinds: {ManualTaxOptionKind.employee},
          locationId: scoped ? _selectedLocationId : null,
          departmentId: scoped ? _selectedDepartmentId : null,
          search: search,
          pageParams: pageParams,
        );
        return response.employees;
      } catch (_) {
        return null;
      }
    };
  }

  /// Page one of all four filter pickers for the selected company, in one
  /// utils call.
  Future<void> loadFilterOptions() async {
    final companyId = _selectedCompanyId;
    locationOptions.reset();
    departmentOptions.reset();
    designationOptions.reset();
    employeeOptions.reset();
    notifyListeners();
    if (companyId == null) return;

    try {
      final response = await _repository.fetchOptions(
        companyId: companyId,
        kinds: ManualTaxOptionKind.values.toSet(),
      );
      if (companyId != _selectedCompanyId) return;
      locationOptions.setPage(response.locations);
      departmentOptions.setPage(response.departments);
      designationOptions.setPage(response.designations);
      employeeOptions.setPage(response.employees);
    } catch (_) {
      // The pickers stay empty; searching one retries it.
    }
    notifyListeners();
  }

  /// Reloads the department and employee pickers after the location changed,
  /// or just the employee picker after the department did.
  Future<void> _reloadDependentOptions({required bool departments}) async {
    final companyId = _selectedCompanyId;
    if (departments) departmentOptions.reset();
    employeeOptions.reset();
    notifyListeners();
    if (companyId == null) return;

    try {
      final response = await _repository.fetchOptions(
        companyId: companyId,
        kinds: {
          if (departments) ManualTaxOptionKind.department,
          ManualTaxOptionKind.employee,
        },
        locationId: _selectedLocationId,
        departmentId: _selectedDepartmentId,
      );
      if (companyId != _selectedCompanyId) return;
      if (departments) departmentOptions.setPage(response.departments);
      employeeOptions.setPage(response.employees);
    } catch (_) {
      // Left empty; searching retries.
    }
    notifyListeners();
  }

  Future<void> searchLocations(String query) {
    final companyId = _selectedCompanyId;
    if (companyId == null) return Future.value();
    return locationOptions.search(
      query,
      _scopeFetcher(ManualTaxOptionKind.location, companyId),
      notifyListeners,
    );
  }

  Future<void> loadMoreLocations() {
    final companyId = _selectedCompanyId;
    if (companyId == null) return Future.value();
    return locationOptions.loadMore(
      _scopeFetcher(ManualTaxOptionKind.location, companyId),
      notifyListeners,
    );
  }

  Future<void> searchDepartments(String query) {
    final companyId = _selectedCompanyId;
    if (companyId == null) return Future.value();
    return departmentOptions.search(
      query,
      _scopeFetcher(ManualTaxOptionKind.department, companyId),
      notifyListeners,
    );
  }

  Future<void> loadMoreDepartments() {
    final companyId = _selectedCompanyId;
    if (companyId == null) return Future.value();
    return departmentOptions.loadMore(
      _scopeFetcher(ManualTaxOptionKind.department, companyId),
      notifyListeners,
    );
  }

  Future<void> searchDesignations(String query) {
    final companyId = _selectedCompanyId;
    if (companyId == null) return Future.value();
    return designationOptions.search(
      query,
      _scopeFetcher(ManualTaxOptionKind.designation, companyId),
      notifyListeners,
    );
  }

  Future<void> loadMoreDesignations() {
    final companyId = _selectedCompanyId;
    if (companyId == null) return Future.value();
    return designationOptions.loadMore(
      _scopeFetcher(ManualTaxOptionKind.designation, companyId),
      notifyListeners,
    );
  }

  Future<void> searchEmployees(String query) {
    final companyId = _selectedCompanyId;
    if (companyId == null) return Future.value();
    return employeeOptions.search(
      query,
      _employeeFetcher(companyId, scoped: true),
      notifyListeners,
    );
  }

  Future<void> loadMoreEmployees() {
    final companyId = _selectedCompanyId;
    if (companyId == null) return Future.value();
    return employeeOptions.loadMore(
      _employeeFetcher(companyId, scoped: true),
      notifyListeners,
    );
  }

  // The create form's employee picker.

  /// Loads page one of the company's employees as the form opens.
  Future<void> loadFormEmployees() async {
    final companyId = _selectedCompanyId;
    formEmployeeOptions.reset();
    notifyListeners();
    if (companyId == null) return;

    final page = await _employeeFetcher(companyId, scoped: false)(null, null);
    formEmployeeOptions.setPage(page);
    notifyListeners();
  }

  Future<void> searchFormEmployees(String query) {
    final companyId = _selectedCompanyId;
    if (companyId == null) return Future.value();
    return formEmployeeOptions.search(
      query,
      _employeeFetcher(companyId, scoped: false),
      notifyListeners,
    );
  }

  Future<void> loadMoreFormEmployees() {
    final companyId = _selectedCompanyId;
    if (companyId == null) return Future.value();
    return formEmployeeOptions.loadMore(
      _employeeFetcher(companyId, scoped: false),
      notifyListeners,
    );
  }

  // ── List data ─────────────────────────────────────────────────────────────

  late final list = PagedList<ManualTaxModel>(
    fetch: _fetchPage,
    idOf: (item) => item.id,
    notify: notifyListeners,
    failure: 'Failed to load manual taxes',
  );

  List<ManualTaxModel> get manualTaxes => list.items;

  // ── History ───────────────────────────────────────────────────────────────

  AuditHistoryByIdResponse<TaxHistoryByIdData>? _historyById;
  int? _lastHistoryByIdId;

  AuditHistoryByIdResponse<TaxHistoryByIdData>? get historyById => _historyById;

  // ── Utils / company selection ─────────────────────────────────────────────

  Future<void> fetchUtils({bool force = false}) async {
    if (!force &&
        (_utilsStatus == DataUiStatus.loading ||
            _utilsStatus == DataUiStatus.loaded)) {
      return;
    }

    _utilsStatus = DataUiStatus.loading;
    _utilsError = null;
    notifyListeners();

    try {
      final utils = await _repository.fetchUtils();
      _companies = utils.companies;

      if (_companies.isNotEmpty &&
          !_companies.any((c) => c.id == _selectedCompanyId)) {
        _selectedCompanyId = _companies.first.id;
      }

      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();

      if (_selectedCompanyId != null) {
        await Future.wait([fetchManualTaxes(), loadFilterOptions()]);
      }
    } on ApiException catch (e) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = e.message ?? 'Failed to load companies';
      notifyListeners();
    } catch (_) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = _networkError;
      notifyListeners();
    }
  }

  /// A new company empties every scope filter (they belong to the old company);
  /// the search carries over.
  Future<void> selectCompany(int? id) async {
    if (id == _selectedCompanyId) return;

    _selectedCompanyId = id;
    _selectedLocationId = null;
    _selectedDepartmentId = null;
    _selectedDesignationId = null;
    _selectedEmployeeId = null;
    clearHistoryById();
    notifyListeners();

    if (id != null) {
      await Future.wait([fetchManualTaxes(), loadFilterOptions()]);
    } else {
      list.reset();
      locationOptions.reset();
      departmentOptions.reset();
      designationOptions.reset();
      employeeOptions.reset();
      notifyListeners();
    }
  }

  /// A new location empties the department and employee filters (their lists
  /// are narrowed by it) and reloads those two lists.
  Future<void> selectLocation(int? id) async {
    if (id == _selectedLocationId) return;
    _selectedLocationId = id;
    _selectedDepartmentId = null;
    _selectedEmployeeId = null;
    notifyListeners();
    await Future.wait([
      fetchManualTaxes(),
      _reloadDependentOptions(departments: true),
    ]);
  }

  /// A new department empties the employee filter and reloads its list.
  Future<void> selectDepartment(int? id) async {
    if (id == _selectedDepartmentId) return;
    _selectedDepartmentId = id;
    _selectedEmployeeId = null;
    notifyListeners();
    await Future.wait([
      fetchManualTaxes(),
      _reloadDependentOptions(departments: false),
    ]);
  }

  Future<void> selectDesignation(int? id) async {
    if (id == _selectedDesignationId) return;
    _selectedDesignationId = id;
    notifyListeners();
    await fetchManualTaxes();
  }

  Future<void> selectEmployee(String? id) async {
    if (id == _selectedEmployeeId) return;
    _selectedEmployeeId = id;
    notifyListeners();
    await fetchManualTaxes();
  }

  /// Clears every filter and the search, back to the first company.
  Future<void> resetFilters() async {
    _selectedLocationId = null;
    _selectedDepartmentId = null;
    _selectedDesignationId = null;
    _selectedEmployeeId = null;
    _searchQuery = null;
    _selectedCompanyId = _companies.firstOrNull?.id;
    clearHistoryById();
    notifyListeners();

    if (_selectedCompanyId != null) {
      await Future.wait([fetchManualTaxes(), loadFilterOptions()]);
    }
  }

  // ── Search ────────────────────────────────────────────────────────────────

  Future<void> handleSearch(String query) async {
    final next = query.isEmpty ? null : query;
    if (next == _searchQuery) return;
    _searchQuery = next;
    await fetchManualTaxes();
  }

  Future<void> clearSearch() => handleSearch('');

  // ── List ──────────────────────────────────────────────────────────────────

  /// Reads the list from the start, with the filters in force. [silent] keeps
  /// the rows and the place on screen: for after a change to one of them.
  Future<void> fetchManualTaxes({bool silent = false}) async {
    if (_selectedCompanyId == null) return;
    await list.refresh(silent: silent);
  }

  Future<PageResult<ManualTaxModel>> _fetchPage(
    int page,
    int pageSize,
    CancelToken cancel,
  ) async {
    final response = await _repository.fetchManualTaxes(
      companyId: _selectedCompanyId!,
      locationId: _selectedLocationId,
      departmentId: _selectedDepartmentId,
      designationId: _selectedDesignationId,
      employeeId: _selectedEmployeeId,
      search: _searchQuery,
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

  // ── Create / update / delete ──────────────────────────────────────────────

  Future<bool> createManualTax(Map<String, dynamic> data) async {
    bool success = false;
    try {
      await _repository.createManualTax(data);
      CustomToast.showToast(
        'Manual tax added successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to add manual tax',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    // The list is ordered by newest, so the new record is on the first page.
    if (success) await fetchManualTaxes();
    return success;
  }

  Future<bool> updateManualTax(int id, Map<String, dynamic> data) async {
    bool success = false;
    try {
      await _repository.updateManualTax(id, data);
      CustomToast.showToast(
        'Manual tax updated successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to update manual tax',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    if (success) await fetchManualTaxes(silent: true);
    return success;
  }

  Future<bool> deleteManualTax(int id) async {
    bool success = false;
    try {
      await _repository.deleteManualTax(id);
      CustomToast.showToast(
        'Manual tax deleted successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to delete manual tax',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    if (success) {
      await fetchManualTaxes(silent: true);
    }
    return success;
  }

  // ── History ───────────────────────────────────────────────────────────────

  Future<void> fetchHistoryById({required int id, bool force = false}) async {
    if (!force &&
        (_historyByIdStatus == DataUiStatus.loading ||
            (_historyByIdStatus == DataUiStatus.loaded &&
                _lastHistoryByIdId == id))) {
      return;
    }

    _lastHistoryByIdId = id;
    _historyByIdStatus = DataUiStatus.loading;
    _historyByIdError = null;
    notifyListeners();

    try {
      final result = await _repository.fetchHistoryById(id);
      _historyById = result;
      _historyByIdStatus = result.history.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _historyById = null;
      _historyByIdStatus = DataUiStatus.error;
      _historyByIdError = e.message ?? 'Failed to load history';
      notifyListeners();
    } catch (_) {
      _historyById = null;
      _historyByIdStatus = DataUiStatus.error;
      _historyByIdError = _networkError;
      notifyListeners();
    }
  }

  void clearHistoryById() {
    _historyById = null;
    _historyByIdStatus = DataUiStatus.initial;
    _historyByIdError = null;
    _lastHistoryByIdId = null;
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  void resetDataAndState() {
    _permissionStatus = DataUiStatus.initial;
    _utilsStatus = DataUiStatus.initial;
    _historyByIdStatus = DataUiStatus.initial;
    _utilsError = null;
    _historyByIdError = null;

    _companies = const [];
    _selectedCompanyId = null;
    _selectedLocationId = null;
    _selectedDepartmentId = null;
    _selectedDesignationId = null;
    _selectedEmployeeId = null;
    _searchQuery = null;

    locationOptions.reset();
    departmentOptions.reset();
    designationOptions.reset();
    employeeOptions.reset();
    formEmployeeOptions.reset();

    list.reset();

    _historyById = null;
    _lastHistoryByIdId = null;

    _hasViewPermission = false;
    _hasCreatePermission = false;
    _hasUpdatePermission = false;
    _hasDeletePermission = false;
    _hasAuditViewPermission = false;
    _hasAuditViewModelPermission = false;

    notifyListeners();
  }
}
