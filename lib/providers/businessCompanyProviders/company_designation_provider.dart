import 'package:dio/dio.dart' show CancelToken;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/businessCompany/company_designation_models.dart';
import '../../models/employee/employee_bulk_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/businessCompanyRepositories/company_designation_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import 'company_designation_options.dart';
import '../../routes/navigation_restorable.dart';
import '../common/paged_list.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// The company designation list: scoped to one company, with search, a
/// department filter and management / executive filters, paging, create
/// (one, or several at once), giving employees a designation, the job-based
/// bulk upload (its permissions are here; the sheets are the shared
/// employee-bulk ones) and per-record history. Editing and deleting live on the
/// details page ([CompanyDesignationDetailsProvider]).
class CompanyDesignationProvider extends SafeChangeNotifier
    implements NavigationRestorable {
  final CompanyDesignationRepository _repository;

  CompanyDesignationProvider({required CompanyDesignationRepository repository})
    : _repository = repository {
    filterOptions = CompanyDesignationOptions(
      repository: repository,
      notify: notifyListeners,
    );
  }

  static const String _networkError =
      'Network error. Please check your connection and try again.';

  /// The department list the filter drawer picks from.
  late final CompanyDesignationOptions filterOptions;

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
          PermissionCheckRequest(PermissionFeature.designation, action),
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

  List<CompanyDesignationCompany> _companies = const [];
  int? _selectedCompanyId;
  int? _selectedDepartmentId;
  bool? _isManagement;
  bool? _isExecutive;
  String? _searchQuery;

  List<CompanyDesignationCompany> get companies => _companies;
  int? get selectedCompanyId => _selectedCompanyId;

  /// The company the list is scoped to (shown as the app bar's subtitle).
  CompanyDesignationCompany? get selectedCompany =>
      _companies.where((c) => c.id == _selectedCompanyId).firstOrNull;
  int? get selectedDepartmentId => _selectedDepartmentId;

  /// `true` keeps management designations, `false` the others, null both.
  bool? get isManagementFilter => _isManagement;

  /// `true` keeps executive designations, `false` the others, null both.
  bool? get isExecutiveFilter => _isExecutive;

  /// What the list is narrowed by; the company is the scope, not a filter, so
  /// it is not counted.
  bool get hasActiveFilters =>
      _selectedDepartmentId != null ||
      _isManagement != null ||
      _isExecutive != null ||
      _searchQuery != null;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount =>
      (_selectedDepartmentId != null ? 1 : 0) +
      (_isManagement != null ? 1 : 0) +
      (_isExecutive != null ? 1 : 0);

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
      _utilsError = e.message ?? 'Failed to load company designation filters';
      notifyListeners();
    } catch (_) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = _networkError;
      notifyListeners();
    }
  }

  /// The selected company's departments, for the filter (one request). Best
  /// effort: a failure costs the department filter, not the list.
  Future<void> loadFilterOptions() => filterOptions.load(_selectedCompanyId, {
    DesignationOptionList.departments,
  });

  /// Another company starts over: its own departments, and none of the
  /// previous company's filters.
  Future<void> selectCompany(int? id) async {
    if (id == null || id == _selectedCompanyId) return;
    _selectedCompanyId = id;
    _selectedDepartmentId = null;
    clearHistoryById();
    notifyListeners();
    await Future.wait([loadFilterOptions(), fetchDesignations()]);
  }

  Future<void> selectDepartment(int? id) async {
    if (id == _selectedDepartmentId) return;
    _selectedDepartmentId = id;
    notifyListeners();
    await fetchDesignations();
  }

  Future<void> selectManagement(bool? value) async {
    if (value == _isManagement) return;
    _isManagement = value;
    notifyListeners();
    await fetchDesignations();
  }

  Future<void> selectExecutive(bool? value) async {
    if (value == _isExecutive) return;
    _isExecutive = value;
    notifyListeners();
    await fetchDesignations();
  }

  /// Clears the department, the role filters and the search; the company stays.
  Future<void> resetFilters() async {
    _selectedDepartmentId = null;
    _isManagement = null;
    _isExecutive = null;
    _searchQuery = null;
    clearHistoryById();
    notifyListeners();
    await fetchDesignations();
  }

  // ── Search ────────────────────────────────────────────────────────────────

  Future<void> handleSearch(String query) async {
    final next = query.isEmpty ? null : query;
    if (next == _searchQuery) return;
    _searchQuery = next;
    await fetchDesignations();
  }

  Future<void> clearSearch() => handleSearch('');

  // ── List data ─────────────────────────────────────────────────────────────

  late final list = PagedList<CompanyDesignationListItem>(
    fetch: _fetchPage,
    idOf: (item) => item.id,
    notify: notifyListeners,
    failure: 'Failed to load company designations',
  );

  List<CompanyDesignationListItem> get designations => list.items;

  /// Reads the list from the start, with the filters in force. [silent] keeps
  /// the rows and the place on screen: for after a change to one of them.
  Future<void> fetchDesignations({bool silent = false}) async {
    if (_selectedCompanyId == null) return;
    await list.refresh(silent: silent);
  }

  Future<PageResult<CompanyDesignationListItem>> _fetchPage(
    int page,
    int pageSize,
    CancelToken cancel,
  ) async {
    final response = await _repository.fetchDesignations(
      companyId: _selectedCompanyId!,
      departmentId: _selectedDepartmentId,
      isManagement: _isManagement,
      isExecutive: _isExecutive,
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
    return fetchDesignations(silent: true);
  }

  // ── Create ────────────────────────────────────────────────────────────────

  /// The new designation is the newest record, so the list goes back to its
  /// first page to show it — in the company it was made for, which the list
  /// follows when that is not the one it showed. (A filter still applies: a
  /// new non-management designation does not appear under "Management".)
  Future<bool> createDesignation(CompanyDesignationFormData data) async {
    bool success = false;
    try {
      await _repository.createDesignation(data);
      CustomToast.showToast(
        'Company designation created successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to create company designation',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    if (success) await _showCompany(data.companyId);
    return success;
  }

  /// Creates several designations in one all-or-nothing request: if any row is
  /// refused, none is created and the backend's message is toasted.
  Future<bool> bulkCreateDesignations(
    List<CompanyDesignationFormData> designations,
  ) async {
    if (designations.isEmpty) return false;
    bool success = false;
    try {
      final count = await _repository.bulkCreateDesignations(designations);
      CustomToast.showToast(
        '$count ${count == 1 ? 'designation' : 'designations'} created '
        'successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to create the designations',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    if (success) await _showCompany(designations.first.companyId);
    return success;
  }

  Future<void> _showCompany(int companyId) {
    if (companyId != _selectedCompanyId &&
        _companies.any((c) => c.id == companyId)) {
      return selectCompany(companyId);
    }
    return fetchDesignations();
  }

  // ── Assign employees ──────────────────────────────────────────────────────

  /// Gives [employeeIds] the designation [designationId]. The call can succeed
  /// while skipping some (another company's employees), so the result is handed
  /// back for the screen to list them. Null when the call failed (the reason
  /// was toasted). The counts on the list are stale afterwards, so it is
  /// re-fetched.
  Future<DesignationEmployeeActionResult?> assignEmployees({
    required int designationId,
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
      await refreshList();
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

  AuditHistoryByIdResponse<CompanyDesignationHistoryByIdData>? _historyById;
  int? _lastHistoryByIdId;

  AuditHistoryByIdResponse<CompanyDesignationHistoryByIdData>?
  get historyById => _historyById;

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
      'department': _selectedDepartmentId,
      'search': _searchQuery,
    };
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _selectedCompanyId = state['company'] as int?;
    _selectedDepartmentId = state['department'] as int?;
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
    _selectedDepartmentId = null;
    _isManagement = null;
    _isExecutive = null;
    _searchQuery = null;
    filterOptions.reset();

    list.reset();

    _historyById = null;
    _lastHistoryByIdId = null;

    _granted.clear();

    notifyListeners();
  }
}
