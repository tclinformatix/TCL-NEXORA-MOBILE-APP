import 'package:dio/dio.dart' show CancelToken;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/businessCompany/company_department_models.dart';
import '../../models/employee/employee_bulk_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/businessCompanyRepositories/company_department_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import 'company_department_options.dart';
import '../../routes/navigation_restorable.dart';
import '../common/paged_list.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// The company department list: scoped to one company, with search, a location
/// and a department type filter, paging, create (one, or several at once),
/// moving employees in, the job-based bulk upload (its permissions are here;
/// the sheets are the shared employee-bulk ones) and per-record history.
/// Editing and deleting live on the details page
/// ([CompanyDepartmentDetailsProvider]).
class CompanyDepartmentProvider extends SafeChangeNotifier
    implements NavigationRestorable {
  final CompanyDepartmentRepository _repository;

  CompanyDepartmentProvider({required CompanyDepartmentRepository repository})
    : _repository = repository {
    filterOptions = CompanyDepartmentOptions(
      repository: repository,
      notify: notifyListeners,
    );
  }

  static const String _networkError =
      'Network error. Please check your connection and try again.';

  /// The location and department type lists the filter drawer picks from.
  late final CompanyDepartmentOptions filterOptions;

  // ── Permissions ───────────────────────────────────────────────────────────

  /// The umbrella `bulk-upload` and one action per format (the backend accepts
  /// any of them on the upload routes).
  static const List<String> bulkActions = [
    PermissionAction.bulkUpload,
    PermissionAction.bulkUploadExcel,
    PermissionAction.bulkUploadCsv,
    PermissionAction.bulkUploadJson,
  ];

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  final Set<String> _granted = {};

  /// `loading` until the (forced) permission check has answered, so the screen
  /// shows a spinner instead of flashing the no-permission view.
  DataUiStatus get permissionStatus => _permissionStatus;

  bool hasPermission(String action) => _granted.contains(action);
  bool get hasViewPermission => hasPermission(PermissionAction.view);
  bool get hasCreatePermission => hasPermission(PermissionAction.create);
  bool get hasAssignPermission => hasPermission(PermissionAction.assign);
  bool get hasAuditViewPermission => hasPermission(PermissionAction.auditView);
  bool get hasAuditViewModelPermission =>
      hasPermission(PermissionAction.auditViewModel);

  /// The formats the user may upload in: the umbrella grants every one, or each
  /// has its own action.
  List<EmployeeBulkFormat> get bulkFormats => [
    for (final format in EmployeeBulkFormat.values)
      if (hasPermission(PermissionAction.bulkUpload) ||
          hasPermission(format.permissionAction))
        format,
  ];

  bool get hasBulkUploadPermission => bulkFormats.isNotEmpty;

  Future<void> checkActionPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    notifyListeners();

    final permissionProvider = context.read<PermissionsProvider>();

    final results = await permissionProvider.bulkCheckPermissions(
      requests: [
        for (final action in [
          PermissionAction.view,
          PermissionAction.create,
          PermissionAction.assign,
          PermissionAction.auditView,
          PermissionAction.auditViewModel,
          ...bulkActions,
        ])
          PermissionCheckRequest(PermissionFeature.companyDepartment, action),
      ],
      userId:
          permissionProvider.loadedUserId ??
          context.read<AuthProvider>().currentUser!.username,
      forceRefresh: forceRefresh,
    );

    _granted.clear();
    for (final result in results) {
      if (result.allowed) _granted.add(result.action);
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

  // ── Company scope and filters ─────────────────────────────────────────────

  List<CompanyDepartmentCompany> _companies = const [];
  int? _selectedCompanyId;
  int? _selectedLocationId;
  int? _selectedDepartmentTypeId;
  String? _searchQuery;

  List<CompanyDepartmentCompany> get companies => _companies;
  int? get selectedCompanyId => _selectedCompanyId;

  /// The company the list is scoped to (shown as the app bar's subtitle).
  CompanyDepartmentCompany? get selectedCompany =>
      _companies.where((c) => c.id == _selectedCompanyId).firstOrNull;
  int? get selectedLocationId => _selectedLocationId;
  int? get selectedDepartmentTypeId => _selectedDepartmentTypeId;

  /// What the list is narrowed by; the company is the scope, not a filter, so
  /// it is not counted.
  bool get hasActiveFilters =>
      _selectedLocationId != null ||
      _selectedDepartmentTypeId != null ||
      _searchQuery != null;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount =>
      (_selectedLocationId != null ? 1 : 0) +
      (_selectedDepartmentTypeId != null ? 1 : 0);

  // ── Utils ─────────────────────────────────────────────────────────────────

  /// The companies. The list needs one, so the first is selected when none is
  /// yet; the screen then loads the filter options and the first page. A
  /// failure here leaves the list unscoped, which is its error state.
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
      if (_selectedCompanyId == null ||
          !_companies.any((c) => c.id == _selectedCompanyId)) {
        _selectedCompanyId = _companies.firstOrNull?.id;
      }
      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = e.message ?? 'Failed to load company department filters';
      notifyListeners();
    } catch (_) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = _networkError;
      notifyListeners();
    }
  }

  /// The selected company's locations and department types, for the filters
  /// (one request). Best effort: a failure costs the two filters, not the list.
  Future<void> loadFilterOptions() => filterOptions.load(_selectedCompanyId, {
    DepartmentOptionList.locations,
    DepartmentOptionList.departmentTypes,
  });

  /// Another company starts over: its own locations and types, and none of the
  /// previous company's filters.
  Future<void> selectCompany(int? id) async {
    if (id == null || id == _selectedCompanyId) return;
    _selectedCompanyId = id;
    _selectedLocationId = null;
    _selectedDepartmentTypeId = null;
    clearHistoryById();
    notifyListeners();
    await Future.wait([loadFilterOptions(), fetchDepartments()]);
  }

  Future<void> selectLocation(int? id) async {
    if (id == _selectedLocationId) return;
    _selectedLocationId = id;
    notifyListeners();
    await fetchDepartments();
  }

  Future<void> selectDepartmentType(int? id) async {
    if (id == _selectedDepartmentTypeId) return;
    _selectedDepartmentTypeId = id;
    notifyListeners();
    await fetchDepartments();
  }

  /// Clears the location, the type and the search; the company stays.
  Future<void> resetFilters() async {
    _selectedLocationId = null;
    _selectedDepartmentTypeId = null;
    _searchQuery = null;
    clearHistoryById();
    notifyListeners();
    await fetchDepartments();
  }

  // ── Search ────────────────────────────────────────────────────────────────

  Future<void> handleSearch(String query) async {
    final next = query.isEmpty ? null : query;
    if (next == _searchQuery) return;
    _searchQuery = next;
    await fetchDepartments();
  }

  Future<void> clearSearch() => handleSearch('');

  // ── List data ─────────────────────────────────────────────────────────────

  late final list = PagedList<CompanyDepartmentListItem>(
    fetch: _fetchPage,
    idOf: (item) => item.id,
    notify: notifyListeners,
    failure: 'Failed to load company departments',
  );

  List<CompanyDepartmentListItem> get departments => list.items;

  /// Reads the list from the start, with the filters in force. [silent] keeps
  /// the rows and the place on screen: for after a change to one of them.
  Future<void> fetchDepartments({bool silent = false}) async {
    if (_selectedCompanyId == null) return;
    await list.refresh(silent: silent);
  }

  Future<PageResult<CompanyDepartmentListItem>> _fetchPage(
    int page,
    int pageSize,
    CancelToken cancel,
  ) async {
    final response = await _repository.fetchDepartments(
      companyId: _selectedCompanyId!,
      locationId: _selectedLocationId,
      departmentTypeId: _selectedDepartmentTypeId,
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

  /// Reads the loaded rows again and keeps the place on screen. The details
  /// provider shares no state with this one, so its screen calls this after a
  /// change there.
  Future<void> refreshList() {
    return fetchDepartments(silent: true);
  }

  // ── Create ────────────────────────────────────────────────────────────────

  /// The new department is the newest record, so the list goes back to its
  /// first page to show it — in the company it was made for, which the list
  /// follows when that is not the one it showed.
  Future<bool> createDepartment(CompanyDepartmentFormData data) async {
    bool success = false;
    try {
      await _repository.createDepartment(data);
      CustomToast.showToast(
        'Company department created successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to create company department',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    if (success) await _showCompany(data.companyId);
    return success;
  }

  /// Creates several departments in one all-or-nothing request: if any row is
  /// refused, none is created and the backend's message is toasted.
  Future<bool> bulkCreateDepartments(
    List<CompanyDepartmentFormData> departments,
  ) async {
    if (departments.isEmpty) return false;
    bool success = false;
    try {
      final count = await _repository.bulkCreateDepartments(departments);
      CustomToast.showToast(
        '$count ${count == 1 ? 'department' : 'departments'} created '
        'successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to create the departments',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    if (success) await _showCompany(departments.first.companyId);
    return success;
  }

  Future<void> _showCompany(int companyId) {
    if (companyId != _selectedCompanyId &&
        _companies.any((c) => c.id == companyId)) {
      return selectCompany(companyId);
    }
    return fetchDepartments();
  }

  // ── Assign employees ──────────────────────────────────────────────────────

  /// Moves [employeeIds] into [departmentId], optionally giving them
  /// [designationId]. The call can succeed while skipping some (another
  /// company's employees), so the result is handed back for the screen to list
  /// them. Null when the call failed (the reason was toasted).
  Future<DepartmentEmployeeActionResult?> assignEmployees({
    required int departmentId,
    required List<String> employeeIds,
    int? designationId,
  }) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return null;
    try {
      final result = await _repository.assignEmployees(
        companyId: companyId,
        departmentId: departmentId,
        employeeIds: employeeIds,
        designationId: designationId,
      );
      CustomToast.showToast(
        result.message.isNotEmpty
            ? result.message
            : 'Employees assigned to the department successfully',
        type: result.succeeded > 0 ? ToastType.success : ToastType.warning,
      );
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

  // ── History ───────────────────────────────────────────────────────────────

  AuditHistoryByIdResponse<CompanyDepartmentHistoryByIdData>? _historyById;
  int? _lastHistoryByIdId;

  AuditHistoryByIdResponse<CompanyDepartmentHistoryByIdData>? get historyById =>
      _historyById;

  Future<void> fetchHistoryById({required int id, bool force = false}) async {
    if (!force &&
        (_historyByIdStatus == DataUiStatus.loading ||
            ((_historyByIdStatus == DataUiStatus.loaded ||
                    _historyByIdStatus == DataUiStatus.empty) &&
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

  // ── Back navigation ───────────────────────────────────────────────────────

  @override
  Map<String, Object?>? captureNavigationState() {
    return {
      'company': _selectedCompanyId,
      'location': _selectedLocationId,
      'departmentType': _selectedDepartmentTypeId,
      'search': _searchQuery,
    };
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _selectedCompanyId = state['company'] as int?;
    _selectedLocationId = state['location'] as int?;
    _selectedDepartmentTypeId = state['departmentType'] as int?;
    _searchQuery = state['search'] as String?;
    notifyListeners();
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
    _selectedDepartmentTypeId = null;
    _searchQuery = null;
    filterOptions.reset();

    list.reset();

    _historyById = null;
    _lastHistoryByIdId = null;

    _granted.clear();

    notifyListeners();
  }
}
