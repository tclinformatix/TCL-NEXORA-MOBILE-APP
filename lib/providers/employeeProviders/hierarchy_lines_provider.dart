
import '../../models/audit_history_models.dart';
import '../../models/employee/employee_common_models.dart';
import '../../models/employee/employee_hierarchy_models.dart';
import '../../models/employee/employee_list_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/employeeRepositories/employee_hierarchy_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../widgets/general/show_toast_message.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import 'employee_provider_mixins.dart';
import 'hierarchy_provider_mixins.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// State of the Reporting Lines screen: the company's reporting lines as a
/// paginated, searchable list narrowed by location → department, designation and
/// employee, plus the actions on them — add, edit, deactivate, delete, bulk
/// assign, reassign a manager — and the audit trails.
///
/// The location, department, designation and employee lists all come from the
/// one `utils/` call (it has no per-list flag), so a first load fills the four of
/// them together and a search or "Load More" asks for the one list it needs.
class HierarchyLinesProvider extends SafeChangeNotifier
    with
        EmployeePermissionsMixin,
        HierarchyPermissionsMixin,
        EmployeePaginationMixin,
        EmployeeHistoryMixin {
  final EmployeeHierarchyRepository repository;

  HierarchyLinesProvider({required this.repository});

  // ── Status ────────────────────────────────────────────────────────────────

  DataUiStatus _utilsStatus = DataUiStatus.initial;
  DataUiStatus _optionsStatus = DataUiStatus.initial;
  DataUiStatus _listStatus = DataUiStatus.initial;

  String? _utilsError;
  String? _listError;

  DataUiStatus get utilsStatus => _utilsStatus;

  /// The company-scoped lists of the filter drawer. A failure leaves those
  /// dropdowns empty; it never blocks the list.
  DataUiStatus get optionsStatus => _optionsStatus;
  DataUiStatus get listStatus => _listStatus;
  String? get utilsError => _utilsError;
  String? get listError => _listError;

  // ── Filters ───────────────────────────────────────────────────────────────

  List<EmployeeCompanyOption> _companies = const [];
  int? _selectedCompanyId;
  int? _selectedLocationId;
  int? _selectedDepartmentId;
  int? _selectedDesignationId;
  String? _selectedEmployeeId;
  String _searchQuery = '';

  final PagedOptionList<EmployeeLocationOption> _locations = PagedOptionList();
  final PagedOptionList<HierarchyDepartmentOption> _departments =
      PagedOptionList();
  final PagedOptionList<EmployeeDesignationOption> _designations =
      PagedOptionList();
  final PagedOptionList<HierarchyEmployeeOption> _employees = PagedOptionList();

  List<EmployeeCompanyOption> get companies => _companies;
  int? get selectedCompanyId => _selectedCompanyId;
  int? get selectedLocationId => _selectedLocationId;
  int? get selectedDepartmentId => _selectedDepartmentId;
  int? get selectedDesignationId => _selectedDesignationId;
  String? get selectedEmployeeId => _selectedEmployeeId;
  String get searchQuery => _searchQuery;

  EmployeeCompanyOption? get selectedCompany {
    for (final company in _companies) {
      if (company.id == _selectedCompanyId) return company;
    }
    return null;
  }

  List<EmployeeLocationOption> get locations => _locations.items;
  bool get locationsHasMore => _locations.hasMore;
  bool get locationsLoadingMore => _locations.isLoadingMore;

  List<HierarchyDepartmentOption> get departments => _departments.items;
  bool get departmentsHasMore => _departments.hasMore;
  bool get departmentsLoadingMore => _departments.isLoadingMore;

  List<EmployeeDesignationOption> get designations => _designations.items;
  bool get designationsHasMore => _designations.hasMore;
  bool get designationsLoadingMore => _designations.isLoadingMore;

  List<HierarchyEmployeeOption> get employees => _employees.items;
  bool get employeesHasMore => _employees.hasMore;
  bool get employeesLoadingMore => _employees.isLoadingMore;

  /// Whether the list is narrowed by anything but the company.
  bool get hasActiveFilters =>
      _selectedLocationId != null ||
      _selectedDepartmentId != null ||
      _selectedDesignationId != null ||
      _selectedEmployeeId != null ||
      _searchQuery.isNotEmpty;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount =>
      (_selectedLocationId != null ? 1 : 0) +
      (_selectedDepartmentId != null ? 1 : 0) +
      (_selectedDesignationId != null ? 1 : 0) +
      (_selectedEmployeeId != null ? 1 : 0);

  // ── List data ─────────────────────────────────────────────────────────────

  List<HierarchyLine> _lines = const [];
  int _listSerial = 0;

  List<HierarchyLine> get lines => _lines;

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
      final utils = await repository.fetchStaticUtils();
      _companies = utils.companies;
      if (_companies.isNotEmpty &&
          !_companies.any((c) => c.id == _selectedCompanyId)) {
        _selectedCompanyId = _companies.first.id;
      }
      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = e.message ?? 'Failed to load filters';
      notifyListeners();
      return;
    } catch (_) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = employeeNetworkError;
      notifyListeners();
      return;
    }

    // The list is what the user is waiting for; the drawer's lists load beside it.
    if (_selectedCompanyId != null) {
      await Future.wait([fetchLines(page: 1), _loadScopedOptions()]);
    }
  }

  Future<void> _loadScopedOptions() async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;

    _optionsStatus = DataUiStatus.loading;
    notifyListeners();
    try {
      final response = await repository.fetchScopedUtils(companyId: companyId);
      // A company switched in the meantime has already reset these lists.
      if (companyId != _selectedCompanyId) return;
      _locations.setPage(response.locations);
      _departments.setPage(response.departments);
      _designations.setPage(response.designations);
      _employees.setPage(response.employees);
      _optionsStatus = DataUiStatus.loaded;
    } catch (_) {
      if (companyId != _selectedCompanyId) return;
      _optionsStatus = DataUiStatus.error;
    }
    notifyListeners();
  }

  void _resetScopedOptions() {
    _locations.reset();
    _departments.reset();
    _designations.reset();
    _employees.reset();
    _optionsStatus = DataUiStatus.initial;
  }

  // Option loading is non-fatal: a failed fetch returns null and the dropdown
  // keeps what it has.

  Future<HierarchyUtils?> _fetchOptions({
    String? locationSearch,
    String? departmentSearch,
    String? designationSearch,
    String? employeeSearch,
    Map<String, dynamic>? pageParams,
  }) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return null;
    try {
      return await repository.fetchScopedUtils(
        companyId: companyId,
        locationIds: _selectedLocationId == null
            ? const []
            : [_selectedLocationId!],
        departmentIds: _selectedDepartmentId == null
            ? const []
            : [_selectedDepartmentId!],
        locationSearch: locationSearch,
        departmentSearch: departmentSearch,
        designationSearch: designationSearch,
        employeeSearch: employeeSearch,
        pageParams: pageParams,
      );
    } catch (_) {
      return null;
    }
  }

  PagedOptionFetcher<EmployeeLocationOption> get _locationFetcher =>
      (search, pageParams) async {
        final response = await _fetchOptions(
          locationSearch: search,
          pageParams: pageParams,
        );
        if (response == null) return null;
        return response.locations ??
            UtilsPaginatedList<EmployeeLocationOption>.initial();
      };

  PagedOptionFetcher<HierarchyDepartmentOption> get _departmentFetcher =>
      (search, pageParams) async {
        final response = await _fetchOptions(
          departmentSearch: search,
          pageParams: pageParams,
        );
        if (response == null) return null;
        return response.departments ??
            UtilsPaginatedList<HierarchyDepartmentOption>.initial();
      };

  PagedOptionFetcher<EmployeeDesignationOption> get _designationFetcher =>
      (search, pageParams) async {
        final response = await _fetchOptions(
          designationSearch: search,
          pageParams: pageParams,
        );
        if (response == null) return null;
        return response.designations ??
            UtilsPaginatedList<EmployeeDesignationOption>.initial();
      };

  PagedOptionFetcher<HierarchyEmployeeOption> get _employeeFetcher =>
      (search, pageParams) async {
        final response = await _fetchOptions(
          employeeSearch: search,
          pageParams: pageParams,
        );
        if (response == null) return null;
        return response.employees ??
            UtilsPaginatedList<HierarchyEmployeeOption>.initial();
      };

  Future<void> searchLocations(String query) =>
      _locations.search(query, _locationFetcher, notifyListeners);
  Future<void> loadMoreLocations() =>
      _locations.loadMore(_locationFetcher, notifyListeners);

  Future<void> searchDepartments(String query) =>
      _departments.search(query, _departmentFetcher, notifyListeners);
  Future<void> loadMoreDepartments() =>
      _departments.loadMore(_departmentFetcher, notifyListeners);

  Future<void> searchDesignations(String query) =>
      _designations.search(query, _designationFetcher, notifyListeners);
  Future<void> loadMoreDesignations() =>
      _designations.loadMore(_designationFetcher, notifyListeners);

  Future<void> searchEmployees(String query) =>
      _employees.search(query, _employeeFetcher, notifyListeners);
  Future<void> loadMoreEmployees() =>
      _employees.loadMore(_employeeFetcher, notifyListeners);

  Future<void> selectCompany(int? id) async {
    if (id == _selectedCompanyId) return;

    _selectedCompanyId = id;
    // Everything but the search belongs to the company.
    _selectedLocationId = null;
    _selectedDepartmentId = null;
    _selectedDesignationId = null;
    _selectedEmployeeId = null;
    _resetScopedOptions();
    resetHistory();
    notifyListeners();

    if (id != null) {
      await Future.wait([fetchLines(page: 1), _loadScopedOptions()]);
    } else {
      _listSerial++;
      _lines = const [];
      _listStatus = DataUiStatus.initial;
      notifyListeners();
    }
  }

  /// A new location narrows the departments and the employees, so those picks
  /// are dropped and their lists reloaded.
  Future<void> selectLocation(int? id) async {
    if (id == _selectedLocationId) return;
    _selectedLocationId = id;
    _selectedDepartmentId = null;
    _selectedEmployeeId = null;
    notifyListeners();
    await Future.wait([_reloadDependentOptions(), fetchLines(page: 1)]);
  }

  /// A new department narrows the employees.
  Future<void> selectDepartment(int? id) async {
    if (id == _selectedDepartmentId) return;
    _selectedDepartmentId = id;
    _selectedEmployeeId = null;
    notifyListeners();
    await Future.wait([_reloadDependentOptions(), fetchLines(page: 1)]);
  }

  Future<void> _reloadDependentOptions() async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    final response = await _fetchOptions();
    // The filter may have moved on while this was in flight.
    if (response == null || companyId != _selectedCompanyId) return;
    _departments.setPage(response.departments);
    _employees.setPage(response.employees);
    notifyListeners();
  }

  Future<void> selectDesignation(int? id) async {
    if (id == _selectedDesignationId) return;
    _selectedDesignationId = id;
    notifyListeners();
    await fetchLines(page: 1);
  }

  Future<void> selectEmployee(String? id) async {
    if (id == _selectedEmployeeId) return;
    _selectedEmployeeId = id;
    notifyListeners();
    await fetchLines(page: 1);
  }

  /// Clears every filter and the search, back to the first company.
  Future<void> resetFilters() async {
    _selectedLocationId = null;
    _selectedDepartmentId = null;
    _selectedDesignationId = null;
    _selectedEmployeeId = null;
    _searchQuery = '';
    final firstCompany = _companies.firstOrNull?.id;
    final companyChanged = firstCompany != _selectedCompanyId;
    _selectedCompanyId = firstCompany;
    // The lists were searched by the user; start them over.
    _resetScopedOptions();
    resetHistory();
    notifyListeners();

    if (_selectedCompanyId != null) {
      await Future.wait([fetchLines(page: 1), _loadScopedOptions()]);
    } else if (companyChanged) {
      _listSerial++;
      _lines = const [];
      _listStatus = DataUiStatus.initial;
      notifyListeners();
    }
  }

  // ── Search ────────────────────────────────────────────────────────────────

  Future<void> handleSearch(String query) async {
    final trimmed = query.trim();
    if (trimmed == _searchQuery) return;
    _searchQuery = trimmed;
    notifyListeners();
    await fetchLines(page: 1);
  }

  Future<void> clearSearch() => handleSearch('');

  // ── List ──────────────────────────────────────────────────────────────────

  @override
  Future<void> loadPage({int? page}) => fetchLines(page: page);

  Future<void> fetchLines({int? page}) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;

    final serial = ++_listSerial;
    _listStatus = DataUiStatus.loading;
    _listError = null;
    notifyListeners();

    try {
      final result = await repository.fetchLines(
        companyId: companyId,
        locationId: _selectedLocationId,
        departmentId: _selectedDepartmentId,
        designationId: _selectedDesignationId,
        employeeId: _selectedEmployeeId,
        search: _searchQuery,
        page: page,
        pageSize: pageSize,
      );
      if (serial != _listSerial) return;
      _lines = result.results;
      setPageInfo(
        currentPage: result.page.currentPage,
        totalPages: result.page.totalPages,
      );
      _listStatus = result.results.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (serial != _listSerial) return;
      _listStatus = DataUiStatus.error;
      _listError = e.message ?? 'Failed to load reporting lines';
    } catch (_) {
      if (serial != _listSerial) return;
      _listStatus = DataUiStatus.error;
      _listError = employeeNetworkError;
    }
    notifyListeners();
  }

  /// Reloads the page the list is on after a change. After a delete, a page that
  /// held only that row steps back one page (the backend answers 404 for a page
  /// past the end).
  Future<void> refreshList({bool afterDelete = false}) {
    final page = currentPage ?? 1;
    final emptiesPage = afterDelete && _lines.length == 1 && page > 1;
    return fetchLines(page: emptiesPage ? page - 1 : page);
  }

  // ── Actions ───────────────────────────────────────────────────────────────

  /// Runs a mutation: toasts [success] (or the backend's own words when it gave
  /// some) on success and the refusal otherwise. True when it went through.
  Future<bool> _mutate(
    Future<String?> Function() request, {
    required String success,
    required String failure,
    bool afterDelete = false,
  }) async {
    var ok = false;
    try {
      final message = await request();
      CustomToast.showToast(message ?? success, type: ToastType.success);
      ok = true;
    } on ApiException catch (e) {
      CustomToast.showToast(e.message ?? failure, type: ToastType.error);
    } catch (_) {
      CustomToast.showToast(employeeNetworkError, type: ToastType.error);
    }
    // The list is ordered by employee, not by when a line was filed, so a new
    // line has no better page to be shown on than the one the user is on.
    if (ok) await refreshList(afterDelete: afterDelete);
    return ok;
  }

  Future<bool> createLine(Map<String, dynamic> data) => _mutate(
    () async {
      await repository.createLine(data);
      return null;
    },
    success: 'Reporting line created',
    failure: 'Failed to create the reporting line',
  );

  Future<bool> updateLine(int id, Map<String, dynamic> data) => _mutate(
    () async {
      await repository.updateLine(id, data);
      return null;
    },
    success: 'Reporting line updated',
    failure: 'Failed to update the reporting line',
  );

  Future<bool> deactivateLine(HierarchyLine line) => _mutate(
    () => repository.deactivateLine(line.id),
    success: 'Reporting line deactivated',
    failure: 'Failed to deactivate the reporting line',
  );

  Future<bool> deleteLine(HierarchyLine line) => _mutate(
    () async {
      await repository.deleteLine(line.id);
      return 'Reporting line deleted';
    },
    success: 'Reporting line deleted',
    failure: 'Failed to delete the reporting line',
    afterDelete: true,
  );

  /// Assigns a manager to several employees at once. All or nothing: a refusal
  /// names the row and nothing is saved.
  Future<bool> bulkAssign(List<Map<String, dynamic>> assignments) => _mutate(
    () => repository.bulkAssign(assignments),
    success: 'Reporting lines assigned',
    failure: 'Failed to assign the managers',
  );

  /// Moves every direct report of [fromManagerId] to [toManagerId] (null leaves
  /// them without a manager).
  Future<bool> reassignManager({
    required String fromManagerId,
    String? toManagerId,
  }) => _mutate(
    () => repository.reassignManager(
      fromManagerId: fromManagerId,
      toManagerId: toManagerId,
    ),
    success: 'Direct reports reassigned',
    failure: 'Failed to reassign the direct reports',
  );

  // ── History ───────────────────────────────────────────────────────────────

  @override
  Future<AuditHistoryByIdResponse<EmployeeHistoryByIdData>> requestHistoryById(
    String id,
  ) => repository.fetchHistoryById(id);

  // ── Reset ─────────────────────────────────────────────────────────────────

  void resetDataAndState() {
    _listSerial++;
    resetPermissions();
    resetHistory();

    _utilsStatus = DataUiStatus.initial;
    _listStatus = DataUiStatus.initial;
    _utilsError = null;
    _listError = null;

    _companies = const [];
    _selectedCompanyId = null;
    _selectedLocationId = null;
    _selectedDepartmentId = null;
    _selectedDesignationId = null;
    _selectedEmployeeId = null;
    _searchQuery = '';
    _resetScopedOptions();

    _lines = const [];
    resetPagination();

    notifyListeners();
  }
}
