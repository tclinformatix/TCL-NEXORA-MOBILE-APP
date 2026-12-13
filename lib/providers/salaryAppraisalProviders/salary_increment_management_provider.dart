import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/permission_models.dart';
import '../../models/salary/bonus_record_models.dart' show BonusEmployeeOption;
import '../../models/salaryAppraisal/salary_increment_models.dart';
import '../../models/salary/salary_type_common_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/salaryAppraisalRepositories/salary_increment_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/pagination_utils.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import '../permissions_provider.dart';
import '../../routes/navigation_restorable.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// State for the Employee Salary Increment Management list screen: permissions,
/// the Company / Employee / Status filters, the search, the paginated list, the
/// per-record audit history and request creation for another employee.
///
/// `company_id` is always sent, and the first company is selected on load.
/// Update / submit / cancel belong to the details screen
/// (`SalaryIncrementManagementDetailsProvider`).
class SalaryIncrementManagementProvider extends SafeChangeNotifier
    implements NavigationRestorable {
  final SalaryIncrementManagementRepository _repository;

  SalaryIncrementManagementProvider({
    required SalaryIncrementManagementRepository repository,
  }) : _repository = repository;

  static const String _networkError =
      'Network error. Please check your connection and try again.';

  // ── Permissions ───────────────────────────────────────────────────────────

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  bool _hasViewPermission = false;
  bool _hasCreatePermission = false;
  bool _hasAuditViewPermission = false;
  bool _hasAuditViewModelPermission = false;

  /// `loading` until the (forced) permission check has answered, so the screen
  /// shows a spinner instead of flashing the no-permission view.
  DataUiStatus get permissionStatus => _permissionStatus;
  bool get hasViewPermission => _hasViewPermission;
  bool get hasCreatePermission => _hasCreatePermission;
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
        for (final action in [
          PermissionAction.view,
          PermissionAction.create,
          PermissionAction.auditView,
          PermissionAction.auditViewModel,
        ])
          PermissionCheckRequest(
            PermissionFeature.employeeSalaryIncrementManagement,
            action,
          ),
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

  List<SalaryTypeCompanyModel> _companies = const [];
  List<SalaryTypeChoice> _statuses = defaultSalaryIncrementStatuses;
  int? _selectedCompanyId;
  String? _selectedEmployeeId;
  String? _selectedStatus;
  String? _searchQuery;

  /// The company's employees for the Employee filter (server-side search and
  /// "Load More"), reloaded whenever the company changes.
  final PagedOptionList<BonusEmployeeOption> _filterEmployees =
      PagedOptionList<BonusEmployeeOption>();

  List<SalaryTypeCompanyModel> get companies => _companies;
  List<SalaryTypeChoice> get statuses => _statuses;
  int? get selectedCompanyId => _selectedCompanyId;
  String? get selectedEmployeeId => _selectedEmployeeId;
  String? get selectedStatus => _selectedStatus;
  String? get searchQuery => _searchQuery;

  List<BonusEmployeeOption> get filterEmployees => _filterEmployees.items;
  bool get filterEmployeesHasMore => _filterEmployees.hasMore;
  bool get filterEmployeesLoadingMore => _filterEmployees.isLoadingMore;
  String get filterEmployeesSearchText => _filterEmployees.searchText;

  SalaryTypeCompanyModel? get selectedCompany {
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
      (_searchQuery?.isNotEmpty ?? false);

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount =>
      (_selectedEmployeeId != null ? 1 : 0) + (_selectedStatus != null ? 1 : 0);

  // ── List ──────────────────────────────────────────────────────────────────

  List<SalaryIncrementListItem> _items = const [];
  int? _currentPage;
  int? _totalPages;
  int _pageSize = PaginationUtils.defaultPageSize;

  /// Bumped per list request (and on reset): only the latest one may land.
  int _listToken = 0;

  List<SalaryIncrementListItem> get items => _items;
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
      if (utils.statuses.isNotEmpty) _statuses = utils.statuses;
      if (selectedCompany == null) {
        _selectedCompanyId = _companies.firstOrNull?.id;
      }

      if (_selectedCompanyId == null) {
        _utilsStatus = DataUiStatus.loaded;
        notifyListeners();
        return;
      }
      await _loadCompanyScopedData();
    } on ApiException catch (e) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = e.message ?? 'Failed to load salary increment filters';
      notifyListeners();
    } catch (_) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = _networkError;
      notifyListeners();
    }
  }

  /// Throws on failure; callers turn that into the utils-error state.
  Future<void> _loadCompanyScopedData() async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    _filterEmployees.reset();
    final response = await _repository.fetchOptions(
      companyId: companyId,
      employees: true,
    );
    if (companyId != _selectedCompanyId) return;
    _filterEmployees.setPage(response.employees);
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
    } on ApiException catch (e) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = e.message ?? failureMessage;
      notifyListeners();
    } catch (_) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = _networkError;
      notifyListeners();
    }
  }

  Future<void> selectCompany(int? companyId) async {
    if (companyId == _selectedCompanyId) return;
    _selectedCompanyId = companyId;
    _selectedEmployeeId = null;
    _filterEmployees.reset();
    if (companyId == null) {
      _listToken++;
      _items = const [];
      _listStatus = DataUiStatus.initial;
      notifyListeners();
      return;
    }
    await _reloadCompanyScopedData('Failed to load salary increment filters');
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

  /// Back to the first company with every other filter and the search cleared.
  Future<void> resetFilters() async {
    _selectedCompanyId = _companies.firstOrNull?.id;
    _selectedEmployeeId = null;
    _selectedStatus = null;
    _searchQuery = null;
    _filterEmployees.reset();
    if (_selectedCompanyId == null) {
      _listToken++;
      _items = const [];
      _listStatus = DataUiStatus.initial;
      notifyListeners();
      return;
    }
    await _reloadCompanyScopedData('Failed to reset salary increment filters');
  }

  // ── Filter employees (server-side search + "Load More") ──────────────────

  Future<UtilsPaginatedList<BonusEmployeeOption>?> _fetchFilterEmployees(
    String? search,
    Map<String, dynamic>? pageParams,
  ) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return null;
    try {
      final response = await _repository.fetchOptions(
        companyId: companyId,
        employees: true,
        employeeSearch: search,
        pageParams: pageParams,
      );
      return response.employees ??
          UtilsPaginatedList<BonusEmployeeOption>.initial();
    } catch (_) {
      return null;
    }
  }

  Future<void> searchFilterEmployees(String query) =>
      _filterEmployees.search(query, _fetchFilterEmployees, notifyListeners);
  Future<void> loadMoreFilterEmployees() =>
      _filterEmployees.loadMore(_fetchFilterEmployees, notifyListeners);

  // ── Search ────────────────────────────────────────────────────────────────

  Future<void> handleSearch(String query) async {
    final trimmed = query.trim();
    final next = trimmed.isEmpty ? null : trimmed;
    if (next == _searchQuery) return;
    _searchQuery = next;
    await fetchRequests(page: 1);
  }

  Future<void> clearSearch() => handleSearch('');

  // ── List fetch + pagination ───────────────────────────────────────────────

  Future<void> fetchRequests({int? page}) async {
    final restoredPage = _takeRestoredPage();
    if (page == null && restoredPage != null && restoredPage != 1) {
      await fetchRequests(page: restoredPage);
      // The data may have shrunk since the page was left.
      if (_listStatus == DataUiStatus.error) await fetchRequests(page: 1);
      return;
    }
    final companyId = _selectedCompanyId;
    if (companyId == null) return;

    final token = ++_listToken;
    _listStatus = DataUiStatus.loading;
    _listError = null;
    notifyListeners();
    try {
      final result = await _repository.fetchRequests(
        companyId: companyId,
        employeeId: _selectedEmployeeId,
        status: _selectedStatus,
        search: _searchQuery,
        page: page,
        pageSize: _pageSize,
      );
      if (token != _listToken) return;
      _items = result.results;
      _currentPage = result.currentPage;
      _totalPages = result.totalPages;
      _listStatus = result.results.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (token != _listToken) return;
      _listStatus = DataUiStatus.error;
      _listError = e.message ?? 'Failed to load salary increment requests';
    } catch (_) {
      if (token != _listToken) return;
      _listStatus = DataUiStatus.error;
      _listError = _networkError;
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

  // ── Create ────────────────────────────────────────────────────────────────

  /// Creates a draft request for the employee named in [data] and returns its
  /// id (null on failure) so the screen can open it — submitting happens on
  /// the details page only.
  Future<int?> createRequest(Map<String, dynamic> data) async {
    _createStatus = DataUiStatus.loading;
    notifyListeners();
    try {
      final created = await _repository.createRequest(data);
      _createStatus = DataUiStatus.loaded;
      CustomToast.showToast(
        'Salary increment request created successfully',
        type: ToastType.success,
      );
      notifyListeners();
      await fetchRequests(page: 1);
      return created.id;
    } on ApiException catch (e) {
      _createStatus = DataUiStatus.error;
      CustomToast.showToast(
        e.message ?? 'Failed to create salary increment request',
        type: ToastType.error,
      );
    } catch (_) {
      _createStatus = DataUiStatus.error;
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    notifyListeners();
    return null;
  }

  // ── Audit history by id ───────────────────────────────────────────────────

  AuditHistoryByIdResponse<SalaryTypeHistoryByIdData>? _historyById;
  AuditHistoryByIdResponse<SalaryTypeHistoryByIdData>? get historyById =>
      _historyById;

  Future<void> fetchHistoryById({required int id, bool force = false}) async {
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
      'search': _searchQuery,
    };
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _selectedCompanyId = state['company'] as int?;
    _selectedEmployeeId = state['employee'] as String?;
    _selectedStatus = state['status'] as String?;
    _searchQuery = state['search'] as String?;
    _restoredPage = state['page'] as int?;
    notifyListeners();
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  void resetDataAndState() {
    _restoredPage = null;
    _listToken++;

    _permissionStatus = DataUiStatus.initial;
    _hasViewPermission = false;
    _hasCreatePermission = false;
    _hasAuditViewPermission = false;
    _hasAuditViewModelPermission = false;

    _utilsStatus = DataUiStatus.initial;
    _listStatus = DataUiStatus.initial;
    _createStatus = DataUiStatus.initial;
    _historyStatus = DataUiStatus.initial;
    _utilsError = null;
    _listError = null;
    _historyError = null;

    _companies = const [];
    _statuses = defaultSalaryIncrementStatuses;
    _selectedCompanyId = null;
    _selectedEmployeeId = null;
    _selectedStatus = null;
    _searchQuery = null;
    _filterEmployees.reset();

    _items = const [];
    _currentPage = null;
    _totalPages = null;

    _historyById = null;
    notifyListeners();
  }
}
