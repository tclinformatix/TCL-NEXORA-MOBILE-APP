import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/leaveManagement/employee_encashment_management_models.dart';
import '../../models/leaveManagement/employee_leave_management_models.dart';
import '../../models/leaveManagement/my_encashment_request_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/leaveManagementRepositories/employee_encashment_management_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/pagination_utils.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import 'paged_option_list.dart';
import '../../routes/navigation_restorable.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// State for the Employee Encashment Management list screen: permissions, the
/// Company / Employee / Status / Year filters, the search, the paginated list,
/// the per-record audit history and request creation for another employee.
///
/// Mirrors `MyEncashmentRequestsProvider` (same list rows, same create-a-Draft
/// flow) but is scoped to a company — `company_id` is always sent, and the first
/// company is selected on load — and has no year summary: the encashment summary
/// belongs to one employee, so it is only loaded by the create / edit form.
/// Update / submit / cancel belong to the details screen
/// (`EmployeeEncashmentDetailsProvider`).
class EmployeeEncashmentManagementProvider extends SafeChangeNotifier
    implements NavigationRestorable {
  final EmployeeEncashmentManagementRepository _repository;

  EmployeeEncashmentManagementProvider({
    required EmployeeEncashmentManagementRepository repository,
  }) : _repository = repository;

  // ── Permissions ───────────────────────────────────────────────────────────

  bool _hasViewPermission = false;
  bool _hasCreatePermission = false;
  bool _hasAuditViewPermission = false;
  bool _hasAuditViewModelPermission = false;
  DataUiStatus _permissionStatus = DataUiStatus.initial;

  bool get hasViewPermission => _hasViewPermission;
  bool get hasCreatePermission => _hasCreatePermission;
  bool get hasAuditViewPermission => _hasAuditViewPermission;
  bool get hasAuditViewModelPermission => _hasAuditViewModelPermission;
  DataUiStatus get permissionStatus => _permissionStatus;

  Future<void> checkActionPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    notifyListeners();

    final permissionsProvider = context.read<PermissionsProvider>();
    const feature = PermissionFeature.hrEncashment;
    final results = await permissionsProvider.bulkCheckPermissions(
      requests: [
        PermissionCheckRequest(feature, PermissionAction.view),
        PermissionCheckRequest(feature, PermissionAction.create),
        PermissionCheckRequest(feature, PermissionAction.auditView),
        PermissionCheckRequest(feature, PermissionAction.auditViewModel),
      ],
      userId:
          permissionsProvider.loadedUserId ??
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

  // ── Status ────────────────────────────────────────────────────────────────

  DataUiStatus _utilsStatus = DataUiStatus.initial;
  DataUiStatus _listStatus = DataUiStatus.initial;
  DataUiStatus _createStatus = DataUiStatus.initial;
  DataUiStatus _historyStatus = DataUiStatus.initial;

  String? _utilsError;
  String? _listError;
  String? _historyError;

  DataUiStatus get utilsStatus => _utilsStatus;
  DataUiStatus get listStatus => _listStatus;
  DataUiStatus get createStatus => _createStatus;
  DataUiStatus get historyStatus => _historyStatus;
  String? get utilsError => _utilsError;
  String? get listError => _listError;
  String? get historyError => _historyError;

  // ── Filters ───────────────────────────────────────────────────────────────

  List<EmployeeLeaveCompanyModel> _companies = const [];
  Map<String, String> _statuses = const {};
  int? _selectedCompanyId;
  String? _selectedEmployeeId;
  String? _selectedStatus;
  int? _selectedYear;
  String? _searchQuery;

  /// The company's employees for the Employee filter (server-side search and
  /// "Load More"), reloaded whenever the company changes.
  final PagedOptionList<EmployeeLeaveEmployeeOptionModel> _filterEmployees =
      PagedOptionList();

  List<EmployeeLeaveCompanyModel> get companies => _companies;
  Map<String, String> get statuses => _statuses;
  int? get selectedCompanyId => _selectedCompanyId;
  String? get selectedEmployeeId => _selectedEmployeeId;
  String? get selectedStatus => _selectedStatus;
  int? get selectedYear => _selectedYear;
  String? get searchQuery => _searchQuery;

  List<int> get years => encashmentFilterYears();

  List<EmployeeLeaveEmployeeOptionModel> get filterEmployees =>
      _filterEmployees.items;
  bool get filterEmployeesHasMore => _filterEmployees.hasMore;
  bool get filterEmployeesLoadingMore => _filterEmployees.isLoadingMore;

  EmployeeLeaveCompanyModel? get selectedCompany {
    final id = _selectedCompanyId;
    if (id == null) return null;
    for (final company in _companies) {
      if (company.id == id) return company;
    }
    return null;
  }

  /// Whether anything narrows the list beyond the company, which is always
  /// applied.
  bool get hasActiveFilters =>
      _selectedEmployeeId != null ||
      _selectedStatus != null ||
      _selectedYear != null ||
      (_searchQuery?.isNotEmpty ?? false);

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount =>
      (_selectedEmployeeId != null ? 1 : 0) +
      (_selectedStatus != null ? 1 : 0) +
      (_selectedYear != null ? 1 : 0);

  // ── List ──────────────────────────────────────────────────────────────────

  List<MyEncashmentListItemModel> _items = const [];
  int? _currentPage;
  int? _totalPages;
  int _pageSize = PaginationUtils.defaultPageSize;
  int _listSerial = 0;

  List<MyEncashmentListItemModel> get items => _items;
  int? get currentPage => _currentPage;
  int? get totalPages => _totalPages;
  int get pageSize => _pageSize;
  bool get canGoPrevious => _currentPage != null && _currentPage! > 1;
  bool get canGoNext =>
      _currentPage != null &&
      _totalPages != null &&
      _currentPage! < _totalPages!;

  // ── Utils ─────────────────────────────────────────────────────────────────

  /// Loads the companies and status choices, selects the first company, then
  /// loads that company's employees and the first page of the list.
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
      if (selectedCompany == null) {
        _selectedCompanyId = _companies.firstOrNull?.id;
      }

      if (_selectedCompanyId == null) {
        _utilsStatus = DataUiStatus.loaded;
        notifyListeners();
        return;
      }
      await _loadCompanyScopedData();
    } on ApiException catch (error) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = error.message ?? 'Failed to load encashment filters';
      notifyListeners();
    } catch (_) {
      _utilsStatus = DataUiStatus.error;
      _utilsError =
          'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  /// Throws on failure; callers turn that into the utils-error state.
  Future<void> _loadCompanyScopedData() async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    _filterEmployees.reset();
    final employees = await _repository.fetchEmployees(companyId: companyId);
    if (companyId != _selectedCompanyId) return;
    _filterEmployees.setPage(employees);
    _utilsStatus = DataUiStatus.loaded;
    notifyListeners();
    await fetchRequests(page: 1);
  }

  /// Runs [_loadCompanyScopedData] behind the utils skeleton.
  Future<void> _reloadCompanyScopedData(String failureMessage) async {
    _utilsStatus = DataUiStatus.loading;
    _utilsError = null;
    notifyListeners();
    try {
      await _loadCompanyScopedData();
    } on ApiException catch (error) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = error.message ?? failureMessage;
      notifyListeners();
    } catch (_) {
      _utilsStatus = DataUiStatus.error;
      _utilsError =
          'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> selectCompany(int? companyId) async {
    if (companyId == _selectedCompanyId) return;
    _selectedCompanyId = companyId;
    _selectedEmployeeId = null;
    _filterEmployees.reset();
    if (companyId == null) {
      _items = const [];
      _listStatus = DataUiStatus.initial;
      notifyListeners();
      return;
    }
    await _reloadCompanyScopedData('Failed to load encashment filters');
  }

  Future<void> selectEmployee(String? employeeId) async {
    if (employeeId == _selectedEmployeeId) return;
    _selectedEmployeeId = employeeId;
    notifyListeners();
    await fetchRequests(page: 1);
  }

  Future<void> selectStatus(String? status) async {
    if (status == _selectedStatus) return;
    _selectedStatus = status;
    notifyListeners();
    await fetchRequests(page: 1);
  }

  Future<void> selectYear(int? year) async {
    if (year == _selectedYear) return;
    _selectedYear = year;
    notifyListeners();
    await fetchRequests(page: 1);
  }

  /// Back to the first company with every other filter and the search cleared.
  Future<void> resetFilters() async {
    _selectedCompanyId = _companies.firstOrNull?.id;
    _selectedEmployeeId = null;
    _selectedStatus = null;
    _selectedYear = null;
    _searchQuery = null;
    _filterEmployees.reset();
    if (_selectedCompanyId == null) {
      _items = const [];
      _listStatus = DataUiStatus.initial;
      notifyListeners();
      return;
    }
    await _reloadCompanyScopedData('Failed to reset encashment filters');
  }

  // ── Filter employees (server-side search + "Load More") ──────────────────

  PagedOptionFetcher<EmployeeLeaveEmployeeOptionModel> _employeeFetcher(
    int companyId,
  ) {
    return (search, pageParams) async {
      try {
        return await _repository.fetchEmployees(
          companyId: companyId,
          search: search,
          pageParams: pageParams,
        );
      } catch (_) {
        return null;
      }
    };
  }

  Future<void> searchFilterEmployees(String query) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    await _filterEmployees.search(
      query,
      _employeeFetcher(companyId),
      notifyListeners,
    );
  }

  Future<void> loadMoreFilterEmployees() async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    await _filterEmployees.loadMore(
      _employeeFetcher(companyId),
      notifyListeners,
    );
  }

  // ── Search ────────────────────────────────────────────────────────────────

  Future<void> handleSearch(String query) async {
    final trimmed = query.trim();
    _searchQuery = trimmed.isEmpty ? null : trimmed;
    await fetchRequests(page: 1);
  }

  Future<void> clearSearch() async {
    _searchQuery = null;
    await fetchRequests(page: 1);
  }

  // ── List fetch + pagination ───────────────────────────────────────────────

  Future<void> fetchRequests({int? page}) async {
    final restoredPage = _takeRestoredPage();
    if (page == null && restoredPage != null && restoredPage != 1) {
      await fetchRequests(page: restoredPage);
      // The data may have shrunk since the page was left.
      if (_listStatus == DataUiStatus.error) await fetchRequests(page: 1);
      return;
    }
    final serial = ++_listSerial;
    _listStatus = DataUiStatus.loading;
    _listError = null;
    notifyListeners();
    try {
      final result = await _repository.fetchRequests(
        companyId: _selectedCompanyId,
        employeeId: _selectedEmployeeId,
        status: _selectedStatus,
        year: _selectedYear,
        page: page,
        pageSize: _pageSize,
        search: _searchQuery,
      );
      if (serial != _listSerial) return;
      _items = result.results;
      _currentPage = result.currentPage;
      _totalPages = result.totalPages;
      _listStatus = result.results.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (error) {
      if (serial != _listSerial) return;
      _listStatus = DataUiStatus.error;
      _listError =
          error.message ?? 'Failed to load employee encashment requests';
    } catch (_) {
      if (serial != _listSerial) return;
      _listStatus = DataUiStatus.error;
      _listError = 'Network error. Please check your connection and try again.';
    }
    notifyListeners();
  }

  /// Re-syncs the current list page after the details screen changed a request
  /// (the two providers share no state).
  Future<void> refreshAfterChange() => fetchRequests(page: _currentPage);

  Future<void> goToFirstPage() async => fetchRequests(page: 1);

  Future<void> goToPreviousPage() async {
    if (canGoPrevious) await fetchRequests(page: _currentPage! - 1);
  }

  Future<void> goToNextPage() async {
    if (canGoNext) await fetchRequests(page: _currentPage! + 1);
  }

  Future<void> goToLastPage() async {
    if (_totalPages != null) await fetchRequests(page: _totalPages);
  }

  Future<void> jumpToPage(int page) async {
    if (_totalPages == null || page < 1 || page > (_totalPages ?? 1)) return;
    await fetchRequests(page: page);
  }

  Future<void> changePageSize(int pageSize) async {
    if (_pageSize == pageSize) return;
    _pageSize = pageSize;
    notifyListeners();
    await fetchRequests(page: 1);
  }

  // ── Create form ───────────────────────────────────────────────────────────
  //
  // The create form has its own company → employee selection, independent of
  // the filter drawer's (HR may raise a request for a company other than the one
  // currently filtered), so its employee options are separate state.

  final PagedOptionList<EmployeeLeaveEmployeeOptionModel> _formEmployees =
      PagedOptionList();
  bool _formEmployeesLoading = false;
  int? _formCompanyId;

  List<EmployeeLeaveEmployeeOptionModel> get formEmployees =>
      _formEmployees.items;
  bool get formEmployeesLoading => _formEmployeesLoading;
  bool get formEmployeesHasMore => _formEmployees.hasMore;
  bool get formEmployeesLoadingMore => _formEmployees.isLoadingMore;

  Future<void> loadFormEmployees({required int companyId}) async {
    _formCompanyId = companyId;
    _formEmployees.reset();
    _formEmployeesLoading = true;
    notifyListeners();
    try {
      final page = await _repository.fetchEmployees(companyId: companyId);
      if (_formCompanyId == companyId) _formEmployees.setPage(page);
    } catch (_) {
      // The dropdown just stays empty; picking the company again retries.
    } finally {
      if (_formCompanyId == companyId) {
        _formEmployeesLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> searchFormEmployees({
    required int companyId,
    required String query,
  }) {
    return _formEmployees.search(
      query,
      _employeeFetcher(companyId),
      notifyListeners,
    );
  }

  Future<void> loadMoreFormEmployees({required int companyId}) {
    return _formEmployees.loadMore(
      _employeeFetcher(companyId),
      notifyListeners,
    );
  }

  void resetFormState() {
    _formCompanyId = null;
    _formEmployees.reset();
    _formEmployeesLoading = false;
    _createStatus = DataUiStatus.initial;
  }

  /// [employeeId]'s summary for the create form. A new request always counts
  /// against the current year. Throws [ApiException] for the form to display.
  Future<MyEncashableModel> fetchEncashableForCreate({
    required String employeeId,
    int? companyId,
  }) {
    return _repository.fetchEncashable(
      employeeId: employeeId,
      companyId: companyId,
    );
  }

  /// Creates a Draft request for [employeeId] and returns its id (null on
  /// failure) so the screen can open it — submitting happens on the details
  /// page only.
  Future<int?> createRequest({
    required String employeeId,
    required int numberOfDays,
    required String employeeComments,
  }) async {
    _createStatus = DataUiStatus.loading;
    notifyListeners();
    try {
      final created = await _repository.createRequest(
        employeeId: employeeId,
        numberOfDays: numberOfDays,
        employeeComments: employeeComments,
      );
      _createStatus = DataUiStatus.loaded;
      CustomToast.showToast(
        'Encashment request created successfully',
        type: ToastType.success,
      );
      notifyListeners();
      await fetchRequests(page: 1);
      return created.id;
    } on ApiException catch (error) {
      _createStatus = DataUiStatus.error;
      CustomToast.showToast(
        error.message ?? 'Failed to create encashment request',
        type: ToastType.error,
      );
    } catch (_) {
      _createStatus = DataUiStatus.error;
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    notifyListeners();
    return null;
  }

  // ── Audit history by id ───────────────────────────────────────────────────

  AuditHistoryByIdResponse<EmployeeEncashmentHistoryByIdData>? _historyById;
  AuditHistoryByIdResponse<EmployeeEncashmentHistoryByIdData>?
  get historyById => _historyById;

  Future<void> fetchHistoryById({
    required int requestId,
    bool force = false,
  }) async {
    if (!force && _historyStatus == DataUiStatus.loading) return;
    _historyStatus = DataUiStatus.loading;
    _historyError = null;
    notifyListeners();
    try {
      final result = await _repository.fetchHistoryById(requestId);
      _historyById = result;
      _historyStatus = result.history.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (error) {
      _historyById = null;
      _historyStatus = DataUiStatus.error;
      _historyError =
          error.message ?? 'Failed to load encashment request history';
    } catch (_) {
      _historyById = null;
      _historyStatus = DataUiStatus.error;
      _historyError =
          'Network error. Please check your connection and try again.';
    }
    notifyListeners();
  }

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
      'page': _currentPage ?? _restoredPage,
      'company': _selectedCompanyId,
      'employee': _selectedEmployeeId,
      'status': _selectedStatus,
      'year': _selectedYear,
      'search': _searchQuery,
    };
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _selectedCompanyId = state['company'] as int?;
    _selectedEmployeeId = state['employee'] as String?;
    _selectedStatus = state['status'] as String?;
    _selectedYear = state['year'] as int?;
    _searchQuery = state['search'] as String?;
    _restoredPage = state['page'] as int?;
    notifyListeners();
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  void resetDataAndState() {
    _restoredPage = null;
    _hasViewPermission = false;
    _hasCreatePermission = false;
    _hasAuditViewPermission = false;
    _hasAuditViewModelPermission = false;
    _permissionStatus = DataUiStatus.initial;

    _utilsStatus = DataUiStatus.initial;
    _listStatus = DataUiStatus.initial;
    _historyStatus = DataUiStatus.initial;
    _utilsError = null;
    _listError = null;
    _historyError = null;

    _companies = const [];
    _statuses = const {};
    _selectedCompanyId = null;
    _selectedEmployeeId = null;
    _selectedStatus = null;
    _selectedYear = null;
    _searchQuery = null;
    _filterEmployees.reset();

    _items = const [];
    _currentPage = null;
    _totalPages = null;
    _listSerial = 0;

    _historyById = null;
    resetFormState();
    notifyListeners();
  }
}
