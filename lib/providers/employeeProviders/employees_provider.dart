import 'package:material_ui/material_ui.dart';

import '../../models/audit_history_models.dart';
import '../../models/employee/employee_common_models.dart';
import '../../models/employee/employee_list_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/employeeRepositories/employee_repository.dart';
import '../../routes/navigation_restorable.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import 'employee_provider_mixins.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// State for the Employee List screen: permissions, the static utils (companies,
/// statuses), the Company → Location → Department / Designation filters (every
/// lookup scoped on the company, departments also on the location), the status
/// filter (Active until changed, as the web's), search, the paginated list, delete
/// and the audit history. The list is per company, so an account with none has
/// nothing to show.
class EmployeesProvider extends SafeChangeNotifier
    with EmployeePermissionsMixin, EmployeePaginationMixin, EmployeeHistoryMixin
    implements NavigationRestorable {
  final EmployeeRepository _repository;

  EmployeesProvider({required EmployeeRepository repository})
    : _repository = repository;

  // ── Permissions ───────────────────────────────────────────────────────────

  @override
  List<PermissionCheckRequest> get permissionRequests => [
    for (final action in const [
      PermissionAction.view,
      PermissionAction.create,
      PermissionAction.delete,
      PermissionAction.auditView,
      PermissionAction.auditViewModel,
      PermissionAction.export,
      PermissionAction.excelExport,
      PermissionAction.bulkUploadExcel,
    ])
      PermissionCheckRequest(PermissionFeature.employee, action),
    // The attendance reports are still guarded by the sidebar's own key.
    PermissionCheckRequest(
      PermissionFeature.employeeList,
      PermissionAction.view,
    ),
  ];

  bool get hasViewPermission => hasPermission(PermissionAction.view);
  bool get hasCreatePermission => hasPermission(PermissionAction.create);
  bool get hasDeletePermission => hasPermission(PermissionAction.delete);
  bool get hasAuditViewPermission => hasPermission(PermissionAction.auditView);
  bool get hasAuditViewModelPermission =>
      hasPermission(PermissionAction.auditViewModel);

  /// The report can be built as PDF, Excel or both.
  bool get hasPdfExportPermission => hasPermission(PermissionAction.export);
  bool get hasExcelExportPermission =>
      hasPermission(PermissionAction.excelExport);
  bool get hasExportPermission =>
      hasPdfExportPermission || hasExcelExportPermission;
  bool get hasBulkUploadPermission =>
      hasPermission(PermissionAction.bulkUploadExcel);

  bool get hasAttendanceReportsPermission =>
      isGranted(PermissionFeature.employeeList, PermissionAction.view);

  Future<void> checkActionPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) => checkPermissions(context: context, forceRefresh: forceRefresh);

  // ── Status ────────────────────────────────────────────────────────────────

  DataUiStatus _utilsStatus = DataUiStatus.initial;
  DataUiStatus _listStatus = DataUiStatus.initial;
  DataUiStatus _deleteStatus = DataUiStatus.initial;

  String? _utilsError;
  String? _listError;

  DataUiStatus get utilsStatus => _utilsStatus;
  DataUiStatus get listStatus => _listStatus;
  DataUiStatus get deleteStatus => _deleteStatus;
  String? get utilsError => _utilsError;
  String? get listError => _listError;

  // ── Utils + filters ───────────────────────────────────────────────────────

  List<EmployeeCompanyOption> _companies = const [];
  Map<String, String> _statuses = employeeDefaultStatuses;

  int? _selectedCompanyId;
  int? _selectedLocationId;
  int? _selectedDepartmentId;
  int? _selectedDesignationId;
  String? _selectedStatus = employeeDefaultStatusFilter;
  String _searchQuery = '';

  final PagedOptionList<EmployeeLocationOption> _locations = PagedOptionList();
  final PagedOptionList<EmployeeDepartmentOption> _departments =
      PagedOptionList();
  final PagedOptionList<EmployeeDesignationOption> _designations =
      PagedOptionList();

  List<EmployeeCompanyOption> get companies => _companies;

  /// Employment status → label.
  Map<String, String> get statuses => _statuses;

  int? get selectedCompanyId => _selectedCompanyId;
  int? get selectedLocationId => _selectedLocationId;
  int? get selectedDepartmentId => _selectedDepartmentId;
  int? get selectedDesignationId => _selectedDesignationId;

  /// The status the list is narrowed to; null means every status.
  String? get selectedStatus => _selectedStatus;
  String get searchQuery => _searchQuery;

  EmployeeCompanyOption? get selectedCompany {
    for (final company in companies) {
      if (company.id == _selectedCompanyId) return company;
    }
    return null;
  }

  List<EmployeeLocationOption> get locations => _locations.items;
  bool get locationsHasMore => _locations.hasMore;
  bool get locationsLoadingMore => _locations.isLoadingMore;

  List<EmployeeDepartmentOption> get departments => _departments.items;
  bool get departmentsHasMore => _departments.hasMore;
  bool get departmentsLoadingMore => _departments.isLoadingMore;

  List<EmployeeDesignationOption> get designations => _designations.items;
  bool get designationsHasMore => _designations.hasMore;
  bool get designationsLoadingMore => _designations.isLoadingMore;

  /// Whether a filter of the drawer narrows the list beyond its defaults.
  bool get hasActiveFilters =>
      _selectedLocationId != null ||
      _selectedDepartmentId != null ||
      _selectedDesignationId != null ||
      _selectedStatus != employeeDefaultStatusFilter;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount =>
      (_selectedLocationId != null ? 1 : 0) +
      (_selectedDepartmentId != null ? 1 : 0) +
      (_selectedDesignationId != null ? 1 : 0) +
      (_selectedStatus != employeeDefaultStatusFilter ? 1 : 0);

  bool get isSearching => _searchQuery.isNotEmpty;

  // ── List ──────────────────────────────────────────────────────────────────

  List<EmployeeListItem> _items = const [];
  int _listSerial = 0;

  List<EmployeeListItem> get items => _items;

  // ── Utils ─────────────────────────────────────────────────────────────────

  /// Loads the static utils, auto-selects the first company, then loads the
  /// company's location / department / designation options and the first page of
  /// the list.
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
      final utils = await _repository.fetchStaticUtils();
      _companies = utils.companies;
      _statuses = utils.statuses;
      // A restored company the account can no longer see falls back to the
      // default, and takes the choices scoped to it along.
      if (_selectedCompanyId != null &&
          !_companies.any((company) => company.id == _selectedCompanyId)) {
        _selectedCompanyId = null;
        _selectedLocationId = null;
        _selectedDepartmentId = null;
        _selectedDesignationId = null;
        _restoredPage = null;
      }
      if (_selectedCompanyId == null && _companies.isNotEmpty) {
        _selectedCompanyId = _companies.first.id;
      }
      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (error) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = error.message ?? 'Failed to load employee filters';
      notifyListeners();
      return;
    } catch (_) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = employeeNetworkError;
      notifyListeners();
      return;
    }
    final page = _restoredPage ?? 1;
    _restoredPage = null;
    await Future.wait([_loadScopeOptions(), fetchEmployees(page: page)]);
    // The data may have shrunk since the page was left.
    if (page != 1 && _listStatus == DataUiStatus.error) {
      await fetchEmployees(page: 1);
    }
  }

  // ── Back navigation ───────────────────────────────────────────────────────

  /// The page a restored snapshot was on, used once by the next [fetchUtils].
  int? _restoredPage;

  @override
  Map<String, Object?>? captureNavigationState() {
    if (_selectedCompanyId == null) return null;
    return {
      'company': _selectedCompanyId,
      'location': _selectedLocationId,
      'department': _selectedDepartmentId,
      'designation': _selectedDesignationId,
      'status': _selectedStatus,
      'search': _searchQuery,
      'page': currentPage ?? _restoredPage,
    };
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _selectedCompanyId = state['company'] as int?;
    _selectedLocationId = state['location'] as int?;
    _selectedDepartmentId = state['department'] as int?;
    _selectedDesignationId = state['designation'] as int?;
    // A null status is "All statuses", which is a choice too.
    _selectedStatus = state.containsKey('status')
        ? state['status'] as String?
        : employeeDefaultStatusFilter;
    _searchQuery = (state['search'] as String?) ?? '';
    _restoredPage = state['page'] as int?;
    notifyListeners();
  }

  Future<void> _loadScopeOptions() async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    await Future.wait([
      _locations.search('', _locationFetcher(companyId), notifyListeners),
      _departments.search('', _departmentFetcher(companyId), notifyListeners),
      _designations.search('', _designationFetcher(companyId), notifyListeners),
    ]);
  }

  // Option loading is non-fatal: a failed fetch returns null and the dropdown
  // keeps what it has.

  PagedOptionFetcher<EmployeeLocationOption> _locationFetcher(int companyId) {
    return (search, pageParams) async {
      try {
        return await _repository.fetchLocations(
          companyId: companyId,
          search: search,
          pageParams: pageParams,
        );
      } catch (_) {
        return null;
      }
    };
  }

  PagedOptionFetcher<EmployeeDepartmentOption> _departmentFetcher(
    int companyId,
  ) {
    return (search, pageParams) async {
      try {
        final locationId = _selectedLocationId;
        return await _repository.fetchDepartments(
          companyId: companyId,
          locationIds: locationId == null ? const [] : [locationId],
          search: search,
          pageParams: pageParams,
        );
      } catch (_) {
        return null;
      }
    };
  }

  PagedOptionFetcher<EmployeeDesignationOption> _designationFetcher(
    int companyId,
  ) {
    return (search, pageParams) async {
      try {
        return await _repository.fetchDesignations(
          companyId: companyId,
          search: search,
          pageParams: pageParams,
        );
      } catch (_) {
        return null;
      }
    };
  }

  Future<void> selectCompany(int? id) async {
    if (id == _selectedCompanyId) return;
    _selectedCompanyId = id;
    _selectedLocationId = null;
    _selectedDepartmentId = null;
    _selectedDesignationId = null;
    _resetScopeLists();
    notifyListeners();
    await Future.wait([_loadScopeOptions(), fetchEmployees(page: 1)]);
  }

  /// A new location narrows the departments, so the department pick is dropped
  /// and its list reloaded.
  Future<void> selectLocation(int? id) async {
    if (id == _selectedLocationId) return;
    _selectedLocationId = id;
    _selectedDepartmentId = null;
    _departments.reset();
    notifyListeners();
    final companyId = _selectedCompanyId;
    await Future.wait([
      if (companyId != null)
        _departments.search('', _departmentFetcher(companyId), notifyListeners),
      fetchEmployees(page: 1),
    ]);
  }

  Future<void> selectDepartment(int? id) async {
    if (id == _selectedDepartmentId) return;
    _selectedDepartmentId = id;
    notifyListeners();
    await fetchEmployees(page: 1);
  }

  Future<void> selectDesignation(int? id) async {
    if (id == _selectedDesignationId) return;
    _selectedDesignationId = id;
    notifyListeners();
    await fetchEmployees(page: 1);
  }

  /// Narrows the list to [status]; null shows every status.
  Future<void> selectStatus(String? status) async {
    if (status == _selectedStatus) return;
    _selectedStatus = status;
    notifyListeners();
    await fetchEmployees(page: 1);
  }

  Future<void> handleSearch(String query) async {
    final trimmed = query.trim();
    if (trimmed == _searchQuery) return;
    _searchQuery = trimmed;
    notifyListeners();
    await fetchEmployees(page: 1);
  }

  Future<void> clearSearch() => handleSearch('');

  Future<void> searchLocations(String query) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    await _locations.search(
      query,
      _locationFetcher(companyId),
      notifyListeners,
    );
  }

  Future<void> loadMoreLocations() async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    await _locations.loadMore(_locationFetcher(companyId), notifyListeners);
  }

  Future<void> searchDepartments(String query) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    await _departments.search(
      query,
      _departmentFetcher(companyId),
      notifyListeners,
    );
  }

  Future<void> loadMoreDepartments() async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    await _departments.loadMore(_departmentFetcher(companyId), notifyListeners);
  }

  Future<void> searchDesignations(String query) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    await _designations.search(
      query,
      _designationFetcher(companyId),
      notifyListeners,
    );
  }

  Future<void> loadMoreDesignations() async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    await _designations.loadMore(
      _designationFetcher(companyId),
      notifyListeners,
    );
  }

  /// Clears every filter and the search, returns to the first company and to
  /// Active employees.
  Future<void> resetFilters() async {
    _clearFilters();
    notifyListeners();
    await Future.wait([_loadScopeOptions(), fetchEmployees(page: 1)]);
  }

  void _clearFilters() {
    _selectedLocationId = null;
    _selectedDepartmentId = null;
    _selectedDesignationId = null;
    _selectedStatus = employeeDefaultStatusFilter;
    _searchQuery = '';
    _resetScopeLists();
    _selectedCompanyId = _companies.isEmpty ? null : _companies.first.id;
  }

  void _resetScopeLists() {
    _locations.reset();
    _departments.reset();
    _designations.reset();
  }

  // ── List fetch ────────────────────────────────────────────────────────────

  @override
  Future<void> loadPage({int? page}) => fetchEmployees(page: page);

  Future<void> fetchEmployees({int? page}) async {
    final companyId = _selectedCompanyId;
    // The list is per company; an account with none has nothing to list.
    if (companyId == null) {
      _items = const [];
      _listStatus = DataUiStatus.empty;
      notifyListeners();
      return;
    }

    final serial = ++_listSerial;
    _listStatus = DataUiStatus.loading;
    _listError = null;
    notifyListeners();
    try {
      final result = await _repository.fetchEmployees(
        companyId: companyId,
        locationId: _selectedLocationId,
        departmentId: _selectedDepartmentId,
        designationId: _selectedDesignationId,
        status: _selectedStatus,
        search: _searchQuery,
        page: page,
        pageSize: pageSize,
      );
      if (serial != _listSerial) return;
      _items = result.results;
      setPageInfo(
        currentPage: result.page.currentPage,
        totalPages: result.page.totalPages,
      );
      _listStatus = result.results.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (error) {
      if (serial != _listSerial) return;
      _listStatus = DataUiStatus.error;
      _listError = error.message ?? 'Failed to load employees';
    } catch (_) {
      if (serial != _listSerial) return;
      _listStatus = DataUiStatus.error;
      _listError = employeeNetworkError;
    }
    notifyListeners();
  }

  // ── Delete ────────────────────────────────────────────────────────────────

  /// Deletes [employee] (the record and everything under it) and reloads the
  /// page, stepping back one when that was the last row of a later page. True
  /// when deleted; a refusal is toasted and leaves the list as it was.
  Future<bool> deleteEmployee(EmployeeListItem employee) async {
    _deleteStatus = DataUiStatus.loading;
    notifyListeners();
    try {
      await _repository.deleteEmployee(employee.employeeId);
      _deleteStatus = DataUiStatus.loaded;
      CustomToast.showToast(
        'Employee deleted successfully',
        type: ToastType.success,
      );
      notifyListeners();
      final page = _currentPageAfterDelete();
      await loadPage(page: page);
      return true;
    } on ApiException catch (error) {
      _deleteStatus = DataUiStatus.error;
      CustomToast.showToast(
        error.message ?? 'Failed to delete employee',
        type: ToastType.error,
      );
    } catch (_) {
      _deleteStatus = DataUiStatus.error;
      CustomToast.showToast(employeeNetworkError, type: ToastType.error);
    }
    notifyListeners();
    return false;
  }

  int? _currentPageAfterDelete() {
    final page = currentPage;
    if (page != null && page > 1 && _items.length == 1) return page - 1;
    return page;
  }

  // ── Audit history by id ───────────────────────────────────────────────────

  @override
  Future<AuditHistoryByIdResponse<EmployeeHistoryByIdData>> requestHistoryById(
    String id,
  ) => _repository.fetchHistoryById(id);

  // ── Reset ─────────────────────────────────────────────────────────────────

  void resetDataAndState() {
    resetPermissions();
    resetHistory();

    _utilsStatus = DataUiStatus.initial;
    _listStatus = DataUiStatus.initial;
    _deleteStatus = DataUiStatus.initial;
    _utilsError = null;
    _listError = null;

    _companies = const [];
    _statuses = employeeDefaultStatuses;
    _selectedCompanyId = null;
    _clearFilters();

    _items = const [];
    resetPagination();
    _restoredPage = null;
    _listSerial = 0;
    notifyListeners();
  }
}
