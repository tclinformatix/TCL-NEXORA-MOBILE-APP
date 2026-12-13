import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/leaveManagement/leave_balance_models.dart';
import '../../models/permission_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/leaveManagementRepositories/leave_balance_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/pagination_utils.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import '../../routes/navigation_restorable.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

class LeaveBalanceProvider extends SafeChangeNotifier
    implements NavigationRestorable {
  final LeaveBalanceRepository _repository;

  LeaveBalanceProvider({required LeaveBalanceRepository repository})
    : _repository = repository;

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  bool _hasViewPermission = false;
  bool _hasCreatePermission = false;
  bool _hasUpdatePermission = false;
  bool _hasAuditViewPermission = false;
  bool _hasAuditViewModelPermission = false;

  DataUiStatus get permissionStatus => _permissionStatus;
  bool get hasViewPermission => _hasViewPermission;
  bool get hasCreatePermission => _hasCreatePermission;
  bool get hasUpdatePermission => _hasUpdatePermission;
  bool get hasAuditViewPermission => _hasAuditViewPermission;
  bool get hasAuditViewModelPermission => _hasAuditViewModelPermission;

  Future<void> checkActionPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    notifyListeners();
    final permissions = context.read<PermissionsProvider>();
    final results = await permissions.bulkCheckPermissions(
      requests: [
        PermissionCheckRequest(
          PermissionFeature.leaveBalance,
          PermissionAction.view,
        ),
        PermissionCheckRequest(
          PermissionFeature.leaveBalance,
          PermissionAction.create,
        ),
        // Bulk carry-forward is a list-page action backed by `update`.
        PermissionCheckRequest(
          PermissionFeature.leaveBalance,
          PermissionAction.update,
        ),
        PermissionCheckRequest(
          PermissionFeature.leaveBalance,
          PermissionAction.auditView,
        ),
        PermissionCheckRequest(
          PermissionFeature.leaveBalance,
          PermissionAction.auditViewModel,
        ),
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

  DataUiStatus _utilsStatus = DataUiStatus.initial;
  String? _utilsError;
  List<LeaveBalanceCompanyModel> _companies = const [];
  UtilsPaginatedList<LeaveBalancePolicyOptionModel> _filterPoliciesPage =
      UtilsPaginatedList.initial();
  UtilsPaginatedList<LeaveBalanceEmployeeOptionModel> _filterEmployeesPage =
      UtilsPaginatedList.initial();
  bool _filterPoliciesLoadingMore = false;
  bool _filterEmployeesLoadingMore = false;
  String _filterPolicySearch = '';
  int? _selectedCompanyId;
  int? _selectedYear;
  int? _selectedLeavePolicyId;
  String? _selectedEmployeeId;

  DataUiStatus get utilsStatus => _utilsStatus;
  String? get utilsError => _utilsError;
  List<LeaveBalanceCompanyModel> get companies => _companies;
  List<LeaveBalancePolicyOptionModel> get filterPolicies =>
      _filterPoliciesPage.results;
  List<LeaveBalanceEmployeeOptionModel> get filterEmployees =>
      _filterEmployeesPage.results;
  bool get filterPoliciesHasMore => _filterPoliciesPage.hasMore;
  bool get filterEmployeesHasMore => _filterEmployeesPage.hasMore;
  bool get filterPoliciesLoadingMore => _filterPoliciesLoadingMore;
  bool get filterEmployeesLoadingMore => _filterEmployeesLoadingMore;
  int? get selectedCompanyId => _selectedCompanyId;
  int? get selectedYear => _selectedYear;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount =>
      (_selectedYear != null ? 1 : 0) +
      (_selectedLeavePolicyId != null ? 1 : 0) +
      (_selectedEmployeeId != null ? 1 : 0);
  int? get selectedLeavePolicyId => _selectedLeavePolicyId;
  String? get selectedEmployeeId => _selectedEmployeeId;

  List<int> get years {
    final current = DateTime.now().year;
    // Six choices in total: the current five-year window plus next year.
    return List.generate(6, (index) => current + 1 - index);
  }

  LeaveBalanceCompanyModel? get selectedCompany {
    final selectedId = _selectedCompanyId;
    if (selectedId == null) return null;
    for (final company in _companies) {
      if (company.id == selectedId) return company;
    }
    return null;
  }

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
      final staticUtils = await _repository.fetchUtils(staticData: true);
      _companies = staticUtils.companies;
      _selectedCompanyId ??= _companies.firstOrNull?.id;
      if (_selectedCompanyId == null) {
        _utilsStatus = DataUiStatus.loaded;
        notifyListeners();
        return;
      }
      await _loadCompanyScopedData();
    } on ApiException catch (error) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = error.message ?? 'Failed to load leave balance filters';
      notifyListeners();
    } catch (_) {
      _utilsStatus = DataUiStatus.error;
      _utilsError =
          'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> _loadCompanyScopedData() async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    final result = await _repository.fetchUtils(
      companyId: companyId,
      leave: true,
      leaveSearch: _filterPolicySearch.isEmpty ? null : _filterPolicySearch,
      employee: true,
    );
    _filterPoliciesPage = result.leavePolicies ?? UtilsPaginatedList.initial();
    _filterEmployeesPage = result.employees ?? UtilsPaginatedList.initial();
    _utilsStatus = DataUiStatus.loaded;
    notifyListeners();
    await fetchLeaveBalances(page: 1, force: true);
  }

  Future<void> selectCompany(int? companyId) async {
    if (companyId == _selectedCompanyId) return;
    _selectedCompanyId = companyId;
    _selectedLeavePolicyId = null;
    _selectedEmployeeId = null;
    _filterPolicySearch = '';
    _filterPoliciesPage = UtilsPaginatedList.initial();
    _filterEmployeesPage = UtilsPaginatedList.initial();
    clearHistoryById();
    if (companyId == null) {
      _balances = const [];
      _listStatus = DataUiStatus.initial;
      notifyListeners();
      return;
    }
    _utilsStatus = DataUiStatus.loading;
    _utilsError = null;
    notifyListeners();
    try {
      await _loadCompanyScopedData();
    } on ApiException catch (error) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = error.message ?? 'Failed to load leave balance filters';
      notifyListeners();
    } catch (_) {
      _utilsStatus = DataUiStatus.error;
      _utilsError =
          'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> selectYear(int? year) async {
    if (year == _selectedYear) return;
    _selectedYear = year;
    notifyListeners();
    await fetchLeaveBalances(page: 1, force: true);
  }

  Future<void> selectLeavePolicy(int? leavePolicyId) async {
    if (leavePolicyId == _selectedLeavePolicyId) return;
    _selectedLeavePolicyId = leavePolicyId;
    notifyListeners();
    await fetchLeaveBalances(page: 1, force: true);
  }

  Future<void> selectEmployee(String? employeeId) async {
    if (employeeId == _selectedEmployeeId) return;
    _selectedEmployeeId = employeeId;
    notifyListeners();
    await fetchLeaveBalances(page: 1, force: true);
  }

  Future<void> searchFilterPolicies(String query) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    _filterPolicySearch = query.trim();
    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        leave: true,
        leaveSearch: _filterPolicySearch.isEmpty ? null : _filterPolicySearch,
      );
      _filterPoliciesPage =
          result.leavePolicies ?? UtilsPaginatedList.initial();
      notifyListeners();
    } catch (_) {}
  }

  Future<void> loadMoreFilterPolicies() async {
    final companyId = _selectedCompanyId;
    if (companyId == null ||
        _filterPoliciesLoadingMore ||
        !_filterPoliciesPage.hasMore) {
      return;
    }
    _filterPoliciesLoadingMore = true;
    notifyListeners();
    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        leave: true,
        leaveSearch: _filterPolicySearch.isEmpty ? null : _filterPolicySearch,
        leavePageParams: _filterPoliciesPage.nextPageQueryParams,
      );
      _filterPoliciesPage = _filterPoliciesPage.appendPage(
        result.leavePolicies ?? UtilsPaginatedList.initial(),
      );
    } catch (_) {
    } finally {
      _filterPoliciesLoadingMore = false;
      notifyListeners();
    }
  }

  Future<void> loadMoreFilterEmployees() async {
    final companyId = _selectedCompanyId;
    if (companyId == null ||
        _filterEmployeesLoadingMore ||
        !_filterEmployeesPage.hasMore) {
      return;
    }
    _filterEmployeesLoadingMore = true;
    notifyListeners();
    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        employee: true,
        employeePageParams: _filterEmployeesPage.nextPageQueryParams,
      );
      _filterEmployeesPage = _filterEmployeesPage.appendPage(
        result.employees ?? UtilsPaginatedList.initial(),
      );
    } catch (_) {
    } finally {
      _filterEmployeesLoadingMore = false;
      notifyListeners();
    }
  }

  Future<void> resetFilters() async {
    _selectedCompanyId = _companies.firstOrNull?.id;
    _selectedYear = null;
    _selectedLeavePolicyId = null;
    _selectedEmployeeId = null;
    _filterPolicySearch = '';
    _searchQuery = null;
    _filterPoliciesPage = UtilsPaginatedList.initial();
    _filterEmployeesPage = UtilsPaginatedList.initial();
    if (_selectedCompanyId == null) {
      _balances = const [];
      _listStatus = DataUiStatus.initial;
      notifyListeners();
      return;
    }
    _utilsStatus = DataUiStatus.loading;
    notifyListeners();
    try {
      await _loadCompanyScopedData();
    } on ApiException catch (error) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = error.message ?? 'Failed to reset leave balance filters';
      notifyListeners();
    } catch (_) {
      _utilsStatus = DataUiStatus.error;
      _utilsError =
          'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  DataUiStatus _listStatus = DataUiStatus.initial;
  String? _listError;
  List<LeaveBalanceListItemModel> _balances = const [];
  String? _searchQuery;
  int? _currentPage;
  int? _totalPages;
  int _pageSize = PaginationUtils.defaultPageSize;
  int _listRequestSerial = 0;

  DataUiStatus get listStatus => _listStatus;
  String? get listError => _listError;
  List<LeaveBalanceListItemModel> get balances => _balances;
  int? get currentPage => _currentPage;
  int? get totalPages => _totalPages;
  int get pageSize => _pageSize;
  bool get canGoPrevious => _currentPage != null && _currentPage! > 1;
  bool get canGoNext =>
      _currentPage != null &&
      _totalPages != null &&
      _currentPage! < _totalPages!;

  Future<void> fetchLeaveBalances({int? page, bool force = false}) async {
    final restoredPage = _takeRestoredPage();
    if (page == null && restoredPage != null && restoredPage != 1) {
      await fetchLeaveBalances(force: force, page: restoredPage);
      // The data may have shrunk since the page was left.
      if (_listStatus == DataUiStatus.error) {
        await fetchLeaveBalances(force: force, page: 1);
      }
      return;
    }
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    if (!force && _listStatus == DataUiStatus.loading) return;
    final requestSerial = ++_listRequestSerial;
    _listStatus = DataUiStatus.loading;
    _listError = null;
    notifyListeners();
    try {
      final result = await _repository.fetchLeaveBalances(
        companyId: companyId,
        year: _selectedYear,
        leavePolicyId: _selectedLeavePolicyId,
        employeeId: _selectedEmployeeId,
        page: page,
        pageSize: _pageSize,
        search: _searchQuery,
      );
      if (requestSerial != _listRequestSerial) return;
      _balances = result.results;
      _currentPage = result.currentPage;
      _totalPages = result.totalPages;
      _listStatus = _balances.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (error) {
      if (requestSerial != _listRequestSerial) return;
      _listStatus = DataUiStatus.error;
      _listError = error.message ?? 'Failed to load leave balances';
    } catch (_) {
      if (requestSerial != _listRequestSerial) return;
      _listStatus = DataUiStatus.error;
      _listError = 'Network error. Please check your connection and try again.';
    } finally {
      if (requestSerial == _listRequestSerial) notifyListeners();
    }
  }

  Future<void> handleSearch(String query) async {
    _searchQuery = query.trim().isEmpty ? null : query.trim();
    await fetchLeaveBalances(page: 1, force: true);
  }

  Future<void> clearSearch() async {
    _searchQuery = null;
    await fetchLeaveBalances(page: 1, force: true);
  }

  Future<void> goToFirstPage() => fetchLeaveBalances(page: 1, force: true);
  Future<void> goToPreviousPage() =>
      fetchLeaveBalances(page: (_currentPage ?? 2) - 1, force: true);
  Future<void> goToNextPage() =>
      fetchLeaveBalances(page: (_currentPage ?? 0) + 1, force: true);
  Future<void> goToLastPage() =>
      fetchLeaveBalances(page: _totalPages, force: true);
  Future<void> jumpToPage(int page) =>
      fetchLeaveBalances(page: page, force: true);

  Future<void> changePageSize(int value) async {
    if (_pageSize == value) return;
    _pageSize = value;
    notifyListeners();
    await fetchLeaveBalances(page: 1, force: true);
  }

  Future<bool> createBalance(Map<String, dynamic> data) async {
    try {
      await _repository.create(data);
      CustomToast.showToast(
        'Leave balance created successfully',
        type: ToastType.success,
      );
      await fetchLeaveBalances(force: true);
      return true;
    } on ApiException catch (error) {
      CustomToast.showToast(
        error.message ?? 'Failed to create leave balance',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    return false;
  }

  Future<bool> carryForward(int id) async {
    try {
      await _repository.carryForward(id);
      CustomToast.showToast(
        'Leave balance carried forward successfully',
        type: ToastType.success,
      );
      await fetchLeaveBalances(force: true);
      return true;
    } on ApiException catch (error) {
      CustomToast.showToast(
        error.message ?? 'Failed to carry forward leave balance',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    return false;
  }

  Future<bool> bulkCarryForward({
    required int companyId,
    required int sourceYear,
  }) async {
    try {
      await _repository.bulkCarryForward(
        companyId: companyId,
        year: sourceYear,
      );
      CustomToast.showToast(
        'Leave balances carried forward successfully',
        type: ToastType.success,
      );
      await fetchLeaveBalances(force: true);
      return true;
    } on ApiException catch (error) {
      CustomToast.showToast(
        error.message ?? 'Failed to carry forward leave balances',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    return false;
  }

  UtilsPaginatedList<LeaveBalancePolicyOptionModel> _formPoliciesPage =
      UtilsPaginatedList.initial();
  UtilsPaginatedList<LeaveBalanceEmployeeOptionModel> _formEmployeesPage =
      UtilsPaginatedList.initial();
  bool _formOptionsLoading = false;
  bool _formPoliciesLoadingMore = false;
  bool _formEmployeesLoadingMore = false;
  String _formPolicySearch = '';

  List<LeaveBalancePolicyOptionModel> get formPolicies =>
      _formPoliciesPage.results;
  List<LeaveBalanceEmployeeOptionModel> get formEmployees =>
      _formEmployeesPage.results;
  bool get formOptionsLoading => _formOptionsLoading;
  bool get formPoliciesLoadingMore => _formPoliciesLoadingMore;
  bool get formEmployeesLoadingMore => _formEmployeesLoadingMore;
  bool get formPoliciesHasMore => _formPoliciesPage.hasMore;
  bool get formEmployeesHasMore => _formEmployeesPage.hasMore;

  Future<void> loadFormOptions({required int companyId}) async {
    _formOptionsLoading = true;
    notifyListeners();
    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        leave: true,
        leaveSearch: _formPolicySearch.isEmpty ? null : _formPolicySearch,
        employee: true,
      );
      _formPoliciesPage = result.leavePolicies ?? UtilsPaginatedList.initial();
      _formEmployeesPage = result.employees ?? UtilsPaginatedList.initial();
    } catch (_) {
      _formPoliciesPage = UtilsPaginatedList.initial();
      _formEmployeesPage = UtilsPaginatedList.initial();
    } finally {
      _formOptionsLoading = false;
      notifyListeners();
    }
  }

  Future<void> searchFormPolicies({
    required int companyId,
    required String query,
  }) async {
    _formPolicySearch = query.trim();
    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        leave: true,
        leaveSearch: _formPolicySearch.isEmpty ? null : _formPolicySearch,
      );
      _formPoliciesPage = result.leavePolicies ?? UtilsPaginatedList.initial();
      notifyListeners();
    } catch (_) {}
  }

  Future<void> loadMoreFormPolicies({required int companyId}) async {
    if (_formPoliciesLoadingMore || !_formPoliciesPage.hasMore) return;
    _formPoliciesLoadingMore = true;
    notifyListeners();
    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        leave: true,
        leaveSearch: _formPolicySearch.isEmpty ? null : _formPolicySearch,
        leavePageParams: _formPoliciesPage.nextPageQueryParams,
      );
      _formPoliciesPage = _formPoliciesPage.appendPage(
        result.leavePolicies ?? UtilsPaginatedList.initial(),
      );
    } catch (_) {
    } finally {
      _formPoliciesLoadingMore = false;
      notifyListeners();
    }
  }

  Future<void> loadMoreFormEmployees({required int companyId}) async {
    if (_formEmployeesLoadingMore || !_formEmployeesPage.hasMore) return;
    _formEmployeesLoadingMore = true;
    notifyListeners();
    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        employee: true,
        employeePageParams: _formEmployeesPage.nextPageQueryParams,
      );
      _formEmployeesPage = _formEmployeesPage.appendPage(
        result.employees ?? UtilsPaginatedList.initial(),
      );
    } catch (_) {
    } finally {
      _formEmployeesLoadingMore = false;
      notifyListeners();
    }
  }

  void resetFormOptions() {
    _formPoliciesPage = UtilsPaginatedList.initial();
    _formEmployeesPage = UtilsPaginatedList.initial();
    _formOptionsLoading = false;
    _formPoliciesLoadingMore = false;
    _formEmployeesLoadingMore = false;
    _formPolicySearch = '';
    notifyListeners();
  }

  DataUiStatus _historyStatus = DataUiStatus.initial;
  String? _historyError;
  AuditHistoryByIdResponse<LeaveBalanceHistoryByIdData>? _historyById;
  int? _historyBalanceId;

  DataUiStatus get historyStatus => _historyStatus;
  String? get historyError => _historyError;
  AuditHistoryByIdResponse<LeaveBalanceHistoryByIdData>? get historyById =>
      _historyById;

  Future<void> fetchHistoryById(int id, {bool force = false}) async {
    if (!force &&
        (_historyStatus == DataUiStatus.loading ||
            (_historyStatus == DataUiStatus.loaded &&
                _historyBalanceId == id))) {
      return;
    }
    _historyBalanceId = id;
    _historyStatus = DataUiStatus.loading;
    _historyError = null;
    notifyListeners();
    try {
      _historyById = await _repository.fetchHistoryById(id);
      _historyStatus = _historyById!.history.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (error) {
      _historyById = null;
      _historyStatus = DataUiStatus.error;
      _historyError = error.message ?? 'Failed to load history';
    } catch (_) {
      _historyById = null;
      _historyStatus = DataUiStatus.error;
      _historyError =
          'Network error. Please check your connection and try again.';
    } finally {
      notifyListeners();
    }
  }

  void clearHistoryById() {
    _historyStatus = DataUiStatus.initial;
    _historyError = null;
    _historyById = null;
    _historyBalanceId = null;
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
      'year': _selectedYear,
      'leavePolicy': _selectedLeavePolicyId,
      'employee': _selectedEmployeeId,
      'search': _searchQuery,
    };
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _selectedCompanyId = state['company'] as int?;
    _selectedYear = state['year'] as int?;
    _selectedLeavePolicyId = state['leavePolicy'] as int?;
    _selectedEmployeeId = state['employee'] as String?;
    _searchQuery = state['search'] as String?;
    _restoredPage = state['page'] as int?;
    notifyListeners();
  }

  void resetDataAndState() {
    _restoredPage = null;
    _permissionStatus = DataUiStatus.initial;
    _hasViewPermission = false;
    _hasCreatePermission = false;
    _hasUpdatePermission = false;
    _hasAuditViewPermission = false;
    _hasAuditViewModelPermission = false;
    _utilsStatus = DataUiStatus.initial;
    _utilsError = null;
    _companies = const [];
    _filterPoliciesPage = UtilsPaginatedList.initial();
    _filterEmployeesPage = UtilsPaginatedList.initial();
    _filterPoliciesLoadingMore = false;
    _filterEmployeesLoadingMore = false;
    _filterPolicySearch = '';
    _selectedCompanyId = null;
    _selectedYear = null;
    _selectedLeavePolicyId = null;
    _selectedEmployeeId = null;
    _listStatus = DataUiStatus.initial;
    _listError = null;
    _balances = const [];
    _searchQuery = null;
    _currentPage = null;
    _totalPages = null;
    _pageSize = PaginationUtils.defaultPageSize;
    // Invalidate any request that was still in flight when the screen reset.
    _listRequestSerial++;
    _formPoliciesPage = UtilsPaginatedList.initial();
    _formEmployeesPage = UtilsPaginatedList.initial();
    _formOptionsLoading = false;
    _formPoliciesLoadingMore = false;
    _formEmployeesLoadingMore = false;
    _formPolicySearch = '';
    clearHistoryById();
    notifyListeners();
  }
}
