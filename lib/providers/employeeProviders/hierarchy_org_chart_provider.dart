
import '../../models/employee/employee_common_models.dart';
import '../../models/employee/employee_hierarchy_models.dart';
import '../../models/employee/employee_list_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/employeeRepositories/employee_hierarchy_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import 'employee_provider_mixins.dart';
import 'hierarchy_provider_mixins.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// State of the Org Chart screen: the company's reporting graph (or one
/// employee's managers and reports), the filters that shape it — location →
/// department for the whole-company chart, the focused employee with the
/// direction and depth of their chart, people who have left — and how it is
/// drawn ([HierarchyGraphMixin]).
///
/// The location, department and employee lists come from the one `utils/` call;
/// the location and department narrow the whole-company chart and the employee
/// picker, and are ignored once an employee is focused.
class HierarchyOrgChartProvider extends SafeChangeNotifier
    with
        EmployeePermissionsMixin,
        HierarchyPermissionsMixin,
        HierarchyGraphMixin {
  final EmployeeHierarchyRepository repository;

  HierarchyOrgChartProvider({required this.repository});

  @override
  EmployeeHierarchyRepository get graphRepository => repository;

  @override
  int? get graphCompanyId => _selectedCompanyId;

  @override
  int? get graphLocationId => _selectedLocationId;

  @override
  int? get graphDepartmentId => _selectedDepartmentId;

  // ── Status ────────────────────────────────────────────────────────────────

  DataUiStatus _utilsStatus = DataUiStatus.initial;
  DataUiStatus _optionsStatus = DataUiStatus.initial;
  String? _utilsError;

  DataUiStatus get utilsStatus => _utilsStatus;

  /// The company-scoped lists of the filter drawer. A failure leaves those
  /// dropdowns empty; it never blocks the chart.
  DataUiStatus get optionsStatus => _optionsStatus;
  String? get utilsError => _utilsError;

  // ── Filters ───────────────────────────────────────────────────────────────

  List<EmployeeCompanyOption> _companies = const [];
  int? _selectedCompanyId;
  int? _selectedLocationId;
  int? _selectedDepartmentId;

  /// The focused employee as the picker shows them: a node can focus someone the
  /// picker's loaded page does not hold.
  HierarchyEmployeeOption? _focusOption;

  final PagedOptionList<EmployeeLocationOption> _locations = PagedOptionList();
  final PagedOptionList<HierarchyDepartmentOption> _departments =
      PagedOptionList();
  final PagedOptionList<HierarchyEmployeeOption> _employees = PagedOptionList();

  List<EmployeeCompanyOption> get companies => _companies;
  int? get selectedCompanyId => _selectedCompanyId;
  int? get selectedLocationId => _selectedLocationId;
  int? get selectedDepartmentId => _selectedDepartmentId;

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

  /// The employees the focus can be set to, with the focused one kept in the
  /// list even when the loaded page does not hold them.
  List<HierarchyEmployeeOption> get employees {
    final items = _employees.items;
    final focus = _focusOption;
    if (focus == null || items.any((e) => e.employeeId == focus.employeeId)) {
      return items;
    }
    return [focus, ...items];
  }

  bool get employeesHasMore => _employees.hasMore;
  bool get employeesLoadingMore => _employees.isLoadingMore;

  /// Whether the chart is narrowed or shaped by anything but the company.
  bool get hasActiveFilters =>
      _selectedLocationId != null ||
      _selectedDepartmentId != null ||
      isFocused ||
      graphOptionsChanged;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount =>
      (_selectedLocationId != null ? 1 : 0) +
      (_selectedDepartmentId != null ? 1 : 0) +
      (isFocused ? 1 : 0) +
      (graphOptionsChanged ? 1 : 0);

  /// What the chart is of, for the app bar and the scope bar.
  String get scopeLabel {
    final focus = focusId;
    if (focus != null) {
      final node = graph.nodeById(focus);
      return 'Focused on ${node?.displayName ?? _focusOption?.fullName ?? focus}';
    }
    for (final department in _departments.items) {
      if (department.id == _selectedDepartmentId) {
        return '${department.name} department';
      }
    }
    for (final location in _locations.items) {
      if (location.id == _selectedLocationId) return location.name;
    }
    return 'Whole company';
  }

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

    // The chart is what the user is waiting for; the drawer's lists load beside it.
    if (_selectedCompanyId != null) {
      await Future.wait([loadGraph(), _loadScopedOptions()]);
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
    _employees.reset();
    _optionsStatus = DataUiStatus.initial;
  }

  // Option loading is non-fatal: a failed fetch returns null and the dropdown
  // keeps what it has.

  Future<HierarchyUtils?> _fetchOptions({
    String? locationSearch,
    String? departmentSearch,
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

  Future<void> searchEmployees(String query) =>
      _employees.search(query, _employeeFetcher, notifyListeners);
  Future<void> loadMoreEmployees() =>
      _employees.loadMore(_employeeFetcher, notifyListeners);

  Future<void> selectCompany(int? id) async {
    if (id == _selectedCompanyId) return;

    _selectedCompanyId = id;
    // Everything but the chart's own options belongs to the company.
    _selectedLocationId = null;
    _selectedDepartmentId = null;
    _focusOption = null;
    resetFocus();
    _resetScopedOptions();
    notifyListeners();

    if (id != null) {
      await Future.wait([loadGraph(), _loadScopedOptions()]);
    } else {
      await loadGraph();
    }
  }

  /// A new location narrows the departments and the employees, so the department
  /// pick is dropped and those lists reloaded.
  Future<void> selectLocation(int? id) async {
    if (id == _selectedLocationId) return;
    _selectedLocationId = id;
    _selectedDepartmentId = null;
    notifyListeners();
    await Future.wait([_reloadDependentOptions(), loadGraph()]);
  }

  /// A new department narrows the employees.
  Future<void> selectDepartment(int? id) async {
    if (id == _selectedDepartmentId) return;
    _selectedDepartmentId = id;
    notifyListeners();
    await Future.wait([_reloadDependentOptions(), loadGraph()]);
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

  /// Draws the chart around [employee]; null goes back to the company. A node of
  /// the chart passes just its ID and name, which is all the picker needs to show
  /// them.
  Future<void> focusOn(String? employeeId, {String? name}) async {
    if (employeeId == null || employeeId.isEmpty) {
      _focusOption = null;
    } else {
      final known = _employees.items
          .where((e) => e.employeeId == employeeId)
          .firstOrNull;
      _focusOption =
          known ??
          HierarchyEmployeeOption(
            employeeId: employeeId,
            firstName: name ?? '',
            middleName: '',
            lastName: '',
          );
    }
    await setFocus(employeeId);
  }

  /// Clears every filter and option, back to the first company's whole chart.
  Future<void> resetFilters() async {
    _selectedLocationId = null;
    _selectedDepartmentId = null;
    _focusOption = null;
    resetGraphOptions();
    final firstCompany = _companies.firstOrNull?.id;
    _selectedCompanyId = firstCompany;
    _resetScopedOptions();
    notifyListeners();

    if (firstCompany != null) {
      await Future.wait([loadGraph(), _loadScopedOptions()]);
    } else {
      await loadGraph();
    }
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  void resetDataAndState() {
    resetPermissions();
    resetGraphState();

    _utilsStatus = DataUiStatus.initial;
    _utilsError = null;

    _companies = const [];
    _selectedCompanyId = null;
    _selectedLocationId = null;
    _selectedDepartmentId = null;
    _focusOption = null;
    _resetScopedOptions();

    notifyListeners();
  }
}
