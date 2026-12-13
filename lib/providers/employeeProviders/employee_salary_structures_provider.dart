import 'package:material_ui/material_ui.dart';

import '../../models/audit_history_models.dart';
import '../../models/employee/add_employee_models.dart'
    show EmployeeSalaryStructureOption;
import '../../models/employee/employee_common_models.dart';
import '../../models/employee/employee_salary_structure_models.dart';
import '../../models/permission_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/employeeRepositories/employee_salary_structure_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import 'employee_provider_mixins.dart';
import '../../routes/navigation_restorable.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// The Employee Salary Structures list screen's state.
///
/// Edit and delete live on the details page; the list offers assign (create),
/// the two audit trails and the filters: company → employee / salary structure
/// (both scoped on the company) and the assignment's status.
class EmployeeSalaryStructuresProvider extends SafeChangeNotifier
    with
        EmployeePermissionsMixin,
        EmployeePaginationMixin,
        EmployeeHistoryMixin implements NavigationRestorable {
  final EmployeeSalaryStructureRepository _repository;

  EmployeeSalaryStructuresProvider({
    required EmployeeSalaryStructureRepository repository,
  }) : _repository = repository;

  // ── Permissions ───────────────────────────────────────────────────────────

  @override
  List<PermissionCheckRequest> get permissionRequests => [
    for (final action in const [
      PermissionAction.view,
      PermissionAction.create,
      PermissionAction.auditView,
      PermissionAction.auditViewModel,
    ])
      PermissionCheckRequest(
        PermissionFeature.employeeSalaryStructures,
        action,
      ),
  ];

  bool get hasViewPermission => hasPermission(PermissionAction.view);
  bool get hasCreatePermission => hasPermission(PermissionAction.create);
  bool get hasAuditViewPermission => hasPermission(PermissionAction.auditView);
  bool get hasAuditViewModelPermission =>
      hasPermission(PermissionAction.auditViewModel);

  /// The feature is its own permission key, not the `employee` one the shared
  /// mixin's [hasPermission] reads.
  @override
  bool hasPermission(String action) =>
      isGranted(PermissionFeature.employeeSalaryStructures, action);

  Future<void> checkActionPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) => checkPermissions(context: context, forceRefresh: forceRefresh);

  // ── Status ────────────────────────────────────────────────────────────────

  DataUiStatus _utilsStatus = DataUiStatus.initial;
  DataUiStatus _optionsStatus = DataUiStatus.initial;
  DataUiStatus _listStatus = DataUiStatus.initial;

  String? _utilsError;
  String? _listError;

  DataUiStatus get utilsStatus => _utilsStatus;

  /// The company-scoped employee and salary structure lists of the filter
  /// drawer. A failure leaves those dropdowns empty; it never blocks the list.
  DataUiStatus get optionsStatus => _optionsStatus;
  DataUiStatus get listStatus => _listStatus;
  String? get utilsError => _utilsError;
  String? get listError => _listError;

  // ── Filters ───────────────────────────────────────────────────────────────

  List<EmployeeCompanyOption> _companies = const [];
  int? _selectedCompanyId;
  String? _selectedEmployeeId;
  int? _selectedStructureId;
  bool? _selectedStatus;
  String _searchQuery = '';

  final PagedOptionList<EmployeeSalaryStructureEmployeeOption> _employees =
      PagedOptionList();
  final PagedOptionList<EmployeeSalaryStructureOption> _structures =
      PagedOptionList();

  List<EmployeeCompanyOption> get companies => _companies;
  int? get selectedCompanyId => _selectedCompanyId;
  String? get selectedEmployeeId => _selectedEmployeeId;
  int? get selectedStructureId => _selectedStructureId;

  /// `true` = active assignments, `false` = inactive, `null` = every status.
  bool? get selectedStatus => _selectedStatus;
  String get searchQuery => _searchQuery;

  EmployeeCompanyOption? get selectedCompany {
    for (final company in _companies) {
      if (company.id == _selectedCompanyId) return company;
    }
    return null;
  }

  List<EmployeeSalaryStructureEmployeeOption> get employeeOptions =>
      _employees.items;
  bool get employeesHasMore => _employees.hasMore;
  bool get employeesLoadingMore => _employees.isLoadingMore;

  List<EmployeeSalaryStructureOption> get structureOptions => _structures.items;
  bool get structuresHasMore => _structures.hasMore;
  bool get structuresLoadingMore => _structures.isLoadingMore;

  /// Whether the list is narrowed by anything but the company.
  bool get hasActiveFilters =>
      _selectedEmployeeId != null ||
      _selectedStructureId != null ||
      _selectedStatus != null ||
      _searchQuery.isNotEmpty;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount =>
      (_selectedEmployeeId != null ? 1 : 0) +
      (_selectedStructureId != null ? 1 : 0) +
      (_selectedStatus != null ? 1 : 0);

  // ── List data ─────────────────────────────────────────────────────────────

  List<EmployeeSalaryStructureModel> _assignments = const [];
  int _listSerial = 0;

  List<EmployeeSalaryStructureModel> get assignments => _assignments;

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

    // The list is what the user is waiting for; the drawer's lists load
    // alongside it.
    if (_selectedCompanyId != null) {
      await Future.wait([fetchAssignments(page: 1), _loadScopedOptions()]);
    }
  }

  /// Employee and salary structure options for the selected company, in one
  /// utils call.
  Future<void> _loadScopedOptions() async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;

    _optionsStatus = DataUiStatus.loading;
    notifyListeners();
    try {
      final response = await _repository.fetchScopedOptions(
        companyId: companyId,
        employees: true,
        structures: true,
      );
      // A company switched in the meantime has already reset these lists.
      if (companyId != _selectedCompanyId) return;
      _employees.setPage(response.employees);
      _structures.setPage(response.structures);
      _optionsStatus = DataUiStatus.loaded;
    } catch (_) {
      if (companyId != _selectedCompanyId) return;
      _optionsStatus = DataUiStatus.error;
    }
    notifyListeners();
  }

  void _resetScopedOptions() {
    _employees.reset();
    _structures.reset();
    _optionsStatus = DataUiStatus.initial;
  }

  Future<UtilsPaginatedList<EmployeeSalaryStructureEmployeeOption>?>
  _fetchEmployees(String? search, Map<String, dynamic>? pageParams) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return null;
    try {
      final response = await _repository.fetchScopedOptions(
        companyId: companyId,
        employees: true,
        employeeSearch: search,
        pageParams: pageParams,
      );
      return response.employees ??
          UtilsPaginatedList<EmployeeSalaryStructureEmployeeOption>.initial();
    } catch (_) {
      return null;
    }
  }

  Future<UtilsPaginatedList<EmployeeSalaryStructureOption>?> _fetchStructures(
    String? search,
    Map<String, dynamic>? pageParams,
  ) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return null;
    try {
      final response = await _repository.fetchScopedOptions(
        companyId: companyId,
        structures: true,
        structureSearch: search,
        pageParams: pageParams,
      );
      return response.structures ??
          UtilsPaginatedList<EmployeeSalaryStructureOption>.initial();
    } catch (_) {
      return null;
    }
  }

  Future<void> searchEmployees(String query) =>
      _employees.search(query, _fetchEmployees, notifyListeners);
  Future<void> loadMoreEmployees() =>
      _employees.loadMore(_fetchEmployees, notifyListeners);

  Future<void> searchStructures(String query) =>
      _structures.search(query, _fetchStructures, notifyListeners);
  Future<void> loadMoreStructures() =>
      _structures.loadMore(_fetchStructures, notifyListeners);

  Future<void> selectCompany(int? id) async {
    if (id == _selectedCompanyId) return;

    _selectedCompanyId = id;
    // Employee and structure belong to the company; the rest of the filters
    // don't.
    _selectedEmployeeId = null;
    _selectedStructureId = null;
    _resetScopedOptions();
    resetHistory();
    notifyListeners();

    if (id != null) {
      await Future.wait([fetchAssignments(page: 1), _loadScopedOptions()]);
    } else {
      _listSerial++;
      _assignments = const [];
      _listStatus = DataUiStatus.initial;
      notifyListeners();
    }
  }

  Future<void> selectEmployee(String? id) async {
    if (id == _selectedEmployeeId) return;
    _selectedEmployeeId = id;
    notifyListeners();
    await fetchAssignments(page: 1);
  }

  Future<void> selectStructure(int? id) async {
    if (id == _selectedStructureId) return;
    _selectedStructureId = id;
    notifyListeners();
    await fetchAssignments(page: 1);
  }

  Future<void> selectStatus(bool? value) async {
    if (value == _selectedStatus) return;
    _selectedStatus = value;
    notifyListeners();
    await fetchAssignments(page: 1);
  }

  /// Clears every filter and the search, back to the first company.
  Future<void> resetFilters() async {
    _selectedEmployeeId = null;
    _selectedStructureId = null;
    _selectedStatus = null;
    _searchQuery = '';
    final firstCompany = _companies.firstOrNull?.id;
    final companyChanged = firstCompany != _selectedCompanyId;
    _selectedCompanyId = firstCompany;
    // The company's own lists were searched by the user; start them over.
    _resetScopedOptions();
    resetHistory();
    notifyListeners();

    if (_selectedCompanyId != null) {
      await Future.wait([fetchAssignments(page: 1), _loadScopedOptions()]);
    } else if (companyChanged) {
      _listSerial++;
      _assignments = const [];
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
    await fetchAssignments(page: 1);
  }

  Future<void> clearSearch() => handleSearch('');

  // ── List ──────────────────────────────────────────────────────────────────

  @override
  Future<void> loadPage({int? page}) => fetchAssignments(page: page);

  Future<void> fetchAssignments({int? page}) async {
    final restoredPage = _takeRestoredPage();
    if (page == null && restoredPage != null && restoredPage != 1) {
      await fetchAssignments(page: restoredPage);
      // The data may have shrunk since the page was left.
      if (_listStatus == DataUiStatus.error) await fetchAssignments(page: 1);
      return;
    }
    final companyId = _selectedCompanyId;
    if (companyId == null) return;

    final serial = ++_listSerial;
    _listStatus = DataUiStatus.loading;
    _listError = null;
    notifyListeners();

    try {
      final result = await _repository.fetchAssignments(
        companyId: companyId,
        employeeId: _selectedEmployeeId,
        structureId: _selectedStructureId,
        isActive: _selectedStatus,
        search: _searchQuery,
        page: page,
        pageSize: pageSize,
      );
      if (serial != _listSerial) return;
      _assignments = result.results;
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
      _listError = e.message ?? 'Failed to load employee salary structures';
    } catch (_) {
      if (serial != _listSerial) return;
      _listStatus = DataUiStatus.error;
      _listError = employeeNetworkError;
    }
    notifyListeners();
  }

  /// Reloads the page the list is on after the details page changed a record.
  /// After a delete, a page that held only that row steps back one page (the
  /// backend answers 404 for a page past the end).
  Future<void> refreshList({bool afterDelete = false}) {
    final page = currentPage ?? 1;
    final emptiesPage = afterDelete && _assignments.length == 1 && page > 1;
    return fetchAssignments(page: emptiesPage ? page - 1 : page);
  }

  // ── Create ────────────────────────────────────────────────────────────────

  /// The list is newest first, so after an assignment it goes back to its first
  /// page to show it. True when assigned; a refusal (the employee already has
  /// one, an inactive structure…) is toasted with the backend's words.
  Future<bool> createAssignment(Map<String, dynamic> data) async {
    bool success = false;
    try {
      await _repository.createAssignment(data);
      CustomToast.showToast(
        'Salary structure assigned successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to assign the salary structure',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(employeeNetworkError, type: ToastType.error);
    }
    if (success) await fetchAssignments(page: 1);
    return success;
  }

  // ── History ───────────────────────────────────────────────────────────────

  @override
  Future<AuditHistoryByIdResponse<EmployeeHistoryByIdData>> requestHistoryById(
    String id,
  ) => _repository.fetchHistoryById(id);

  // ── Back navigation ───────────────────────────────────────────────────────

  /// The page the list was on, used once by the first list fetch after a
  /// restore (a page that no longer exists falls back to the first).
  int? _restoredPage;

  int? _takeRestoredPage() {
    final page = _restoredPage;
    _restoredPage = null;
    return page;
  }

  @override
  Map<String, Object?>? captureNavigationState() {
    return {
      'page': currentPage ?? _restoredPage,
      'company': _selectedCompanyId,
      'employee': _selectedEmployeeId,
      'structure': _selectedStructureId,
      'status': _selectedStatus,
      'search': _searchQuery,
    };
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _selectedCompanyId = state['company'] as int?;
    _selectedEmployeeId = state['employee'] as String?;
    _selectedStructureId = state['structure'] as int?;
    _selectedStatus = state['status'] as bool?;
    _searchQuery = (state['search'] as String?) ?? '';
    _restoredPage = state['page'] as int?;
    notifyListeners();
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  void resetDataAndState() {
    _restoredPage = null;
    _listSerial++;
    resetPermissions();
    resetHistory();

    _utilsStatus = DataUiStatus.initial;
    _listStatus = DataUiStatus.initial;
    _utilsError = null;
    _listError = null;

    _companies = const [];
    _selectedCompanyId = null;
    _selectedEmployeeId = null;
    _selectedStructureId = null;
    _selectedStatus = null;
    _searchQuery = '';
    _resetScopedOptions();

    _assignments = const [];
    resetPagination();

    notifyListeners();
  }
}
