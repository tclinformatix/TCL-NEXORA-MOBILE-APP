import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/leaveManagement/employee_leave_management_models.dart';
import '../../models/permission_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/leaveManagementRepositories/my_leave_request_repository.dart';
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

/// State for the "My Requests" list tab of My Leave Requests: permissions,
/// company-scoped filter options, the paginated list and request creation.
///
/// Mirrors [EmployeeLeaveManagementProvider]'s list handling minus everything
/// that only makes sense for HR review (location/employee filters, selection
/// mode + bulk actions, export summary, audit history). The company is *not*
/// a list scope here — `fetch/` takes no `company_id` — it only scopes the
/// leave-policy options, so a company change clears the policy filter.
///
/// The create/edit form's own option state lives in
/// `MyLeaveRequestFormProvider` so both modals behave identically wherever
/// they are opened from.
class MyLeaveRequestsProvider extends SafeChangeNotifier
    implements NavigationRestorable {
  final MyLeaveRequestRepository _repository;

  MyLeaveRequestsProvider({required MyLeaveRequestRepository repository})
    : _repository = repository;

  // ── Permissions ───────────────────────────────────────────────────────────

  bool _hasViewPermission = false;
  bool _hasCreatePermission = false;
  DataUiStatus _permissionStatus = DataUiStatus.initial;

  bool get hasViewPermission => _hasViewPermission;
  bool get hasCreatePermission => _hasCreatePermission;
  DataUiStatus get permissionStatus => _permissionStatus;

  Future<void> checkActionPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    notifyListeners();

    final permissionsProvider = context.read<PermissionsProvider>();
    const feature = PermissionFeature.myLeaveRequests;
    final results = await permissionsProvider.bulkCheckPermissions(
      requests: [
        PermissionCheckRequest(feature, PermissionAction.view),
        PermissionCheckRequest(feature, PermissionAction.create),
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
      }
    }
    _permissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  // ── Status ────────────────────────────────────────────────────────────────

  DataUiStatus _utilsStatus = DataUiStatus.initial;
  DataUiStatus _listStatus = DataUiStatus.initial;
  DataUiStatus _createStatus = DataUiStatus.initial;

  String? _utilsError;
  String? _listError;

  DataUiStatus get utilsStatus => _utilsStatus;
  DataUiStatus get listStatus => _listStatus;
  DataUiStatus get createStatus => _createStatus;
  String? get utilsError => _utilsError;
  String? get listError => _listError;

  // ── Filters ───────────────────────────────────────────────────────────────

  List<EmployeeLeaveCompanyModel> _companies = const [];
  int? _selectedCompanyId;
  Map<String, String> _statuses = const {};

  final _filterPolicies = PagedOptionList<EmployeeLeaveEligiblePolicyModel>();
  int? _selectedLeavePolicyId;
  String? _selectedStatus;
  String? _selectedStartDate;
  String? _selectedEndDate;

  List<EmployeeLeaveCompanyModel> get companies => _companies;
  int? get selectedCompanyId => _selectedCompanyId;
  Map<String, String> get statuses => _statuses;
  List<EmployeeLeaveStatusOption> get statusOptions =>
      employeeLeaveStatusOptionsFromMap(_statuses);

  EmployeeLeaveCompanyModel? get selectedCompany {
    final id = _selectedCompanyId;
    if (id == null) return null;
    for (final company in _companies) {
      if (company.id == id) return company;
    }
    return null;
  }

  List<EmployeeLeaveEligiblePolicyModel> get filterLeavePolicies =>
      _filterPolicies.items;
  bool get filterLeavePoliciesHasMore => _filterPolicies.hasMore;
  bool get filterLeavePoliciesLoadingMore => _filterPolicies.isLoadingMore;
  int? get selectedLeavePolicyId => _selectedLeavePolicyId;
  String? get selectedStatus => _selectedStatus;
  String? get selectedStartDate => _selectedStartDate;
  String? get selectedEndDate => _selectedEndDate;

  bool get hasActiveFilters =>
      (_searchQuery ?? '').isNotEmpty ||
      _selectedLeavePolicyId != null ||
      _selectedStatus != null ||
      _selectedStartDate != null ||
      _selectedEndDate != null;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount =>
      (_selectedLeavePolicyId != null ? 1 : 0) +
      (_selectedStatus != null ? 1 : 0) +
      (_selectedStartDate != null ? 1 : 0) +
      (_selectedEndDate != null ? 1 : 0);

  // ── List ──────────────────────────────────────────────────────────────────

  List<EmployeeLeaveRequestListItemModel> _leaveRequests = const [];
  String? _searchQuery;
  int? _currentPage;
  int? _totalPages;
  int _pageSize = PaginationUtils.defaultPageSize;
  int _listRequestSerial = 0;

  List<EmployeeLeaveRequestListItemModel> get leaveRequests => _leaveRequests;
  int? get currentPage => _currentPage;
  int? get totalPages => _totalPages;
  int get pageSize => _pageSize;
  bool get canGoPrevious => _currentPage != null && _currentPage! > 1;
  bool get canGoNext =>
      _currentPage != null &&
      _totalPages != null &&
      _currentPage! < _totalPages!;

  // ── Utils ─────────────────────────────────────────────────────────────────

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
      _statuses = staticUtils.statuses;
      final selected = _selectedCompanyId;
      if (selected == null || !_companies.any((c) => c.id == selected)) {
        _selectedCompanyId = _companies.firstOrNull?.id;
      }
      await _loadCompanyScopedData();
    } on ApiException catch (error) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = error.message ?? 'Failed to load leave request filters';
      notifyListeners();
    } catch (_) {
      _utilsStatus = DataUiStatus.error;
      _utilsError =
          'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  /// Loads the leave-policy filter options for the selected company, then the
  /// list itself. The list needs no company, so it still loads when the
  /// account has none.
  Future<void> _loadCompanyScopedData() async {
    final companyId = _selectedCompanyId;
    if (companyId != null) {
      final utils = await _repository.fetchUtils(
        companyId: companyId,
        leave: true,
      );
      _filterPolicies.setPage(utils.leavePolicies);
    } else {
      _filterPolicies.reset();
    }
    _utilsStatus = DataUiStatus.loaded;
    notifyListeners();
    await fetchLeaveRequests(page: 1);
  }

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
    _filterPolicies.reset();
    _selectedLeavePolicyId = null;
    await _reloadCompanyScopedData('Failed to load leave request filters');
  }

  Future<void> resetFilters() async {
    _selectedCompanyId = _companies.firstOrNull?.id;
    _filterPolicies.reset();
    _selectedLeavePolicyId = null;
    _selectedStatus = null;
    _selectedStartDate = null;
    _selectedEndDate = null;
    _searchQuery = null;
    await _reloadCompanyScopedData('Failed to reset leave request filters');
  }

  Future<UtilsPaginatedList<EmployeeLeaveEligiblePolicyModel>?>
  _fetchFilterPolicies(String? search, Map<String, dynamic>? pageParams) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return null;
    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        leave: true,
        leaveSearch: search,
        leavePageParams: pageParams,
      );
      return result.leavePolicies ?? UtilsPaginatedList.initial();
    } catch (_) {
      return null;
    }
  }

  Future<void> searchFilterLeavePolicies(String query) =>
      _filterPolicies.search(query, _fetchFilterPolicies, notifyListeners);

  Future<void> loadMoreFilterLeavePolicies() =>
      _filterPolicies.loadMore(_fetchFilterPolicies, notifyListeners);

  Future<void> selectLeavePolicy(int? leavePolicyId) async {
    if (leavePolicyId == _selectedLeavePolicyId) return;
    _selectedLeavePolicyId = leavePolicyId;
    notifyListeners();
    await fetchLeaveRequests(page: 1);
  }

  Future<void> selectStatus(String? status) async {
    if (status == _selectedStatus) return;
    _selectedStatus = status;
    notifyListeners();
    await fetchLeaveRequests(page: 1);
  }

  Future<void> selectStartDate(String? date) async {
    if (date == _selectedStartDate) return;
    _selectedStartDate = date;
    notifyListeners();
    await fetchLeaveRequests(page: 1);
  }

  Future<void> selectEndDate(String? date) async {
    if (date == _selectedEndDate) return;
    _selectedEndDate = date;
    notifyListeners();
    await fetchLeaveRequests(page: 1);
  }

  Future<void> handleSearch(String query) async {
    _searchQuery = query.isEmpty ? null : query;
    await fetchLeaveRequests(page: 1);
  }

  Future<void> clearSearch() async {
    _searchQuery = null;
    await fetchLeaveRequests(page: 1);
  }

  // ── List fetch + pagination ───────────────────────────────────────────────

  Future<void> fetchLeaveRequests({int? page}) async {
    final restoredPage = _takeRestoredPage();
    if (page == null && restoredPage != null && restoredPage != 1) {
      await fetchLeaveRequests(page: restoredPage);
      // The data may have shrunk since the page was left.
      if (_listStatus == DataUiStatus.error) await fetchLeaveRequests(page: 1);
      return;
    }
    final requestSerial = ++_listRequestSerial;
    _listStatus = DataUiStatus.loading;
    _listError = null;
    notifyListeners();
    try {
      final result = await _repository.fetchLeaveRequests(
        leavePolicyId: _selectedLeavePolicyId,
        status: _selectedStatus,
        startDate: _selectedStartDate,
        endDate: _selectedEndDate,
        page: page,
        pageSize: _pageSize,
        search: _searchQuery,
      );
      if (requestSerial != _listRequestSerial) return;
      _leaveRequests = result.results;
      _currentPage = result.currentPage;
      _totalPages = result.totalPages;
      _listStatus = result.results.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (error) {
      if (requestSerial != _listRequestSerial) return;
      _listStatus = DataUiStatus.error;
      _listError = error.message ?? 'Failed to load your leave requests';
      notifyListeners();
    } catch (_) {
      if (requestSerial != _listRequestSerial) return;
      _listStatus = DataUiStatus.error;
      _listError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> goToFirstPage() async => fetchLeaveRequests(page: 1);

  Future<void> goToPreviousPage() async {
    if (canGoPrevious) await fetchLeaveRequests(page: _currentPage! - 1);
  }

  Future<void> goToNextPage() async {
    if (canGoNext) await fetchLeaveRequests(page: _currentPage! + 1);
  }

  Future<void> goToLastPage() async {
    if (_totalPages != null) await fetchLeaveRequests(page: _totalPages);
  }

  Future<void> jumpToPage(int page) async {
    if (_totalPages == null || page < 1 || page > (_totalPages ?? 1)) return;
    await fetchLeaveRequests(page: page);
  }

  Future<void> changePageSize(int pageSize) async {
    if (_pageSize == pageSize) return;
    _pageSize = pageSize;
    notifyListeners();
    await fetchLeaveRequests(page: 1);
  }

  // ── Create ────────────────────────────────────────────────────────────────

  Future<bool> createLeaveRequest({
    required int leavePolicyId,
    required String leaveStartDate,
    required String leaveEndDate,
    required String leaveReason,
    List<PlatformFile> documents = const [],
  }) async {
    _createStatus = DataUiStatus.loading;
    notifyListeners();
    try {
      await _repository.createLeaveRequest(
        leavePolicyId: leavePolicyId,
        leaveStartDate: leaveStartDate,
        leaveEndDate: leaveEndDate,
        leaveReason: leaveReason,
        documents: documents,
      );
      _createStatus = DataUiStatus.loaded;
      CustomToast.showToast(
        'Leave request created successfully',
        type: ToastType.success,
      );
      notifyListeners();
      await fetchLeaveRequests(page: 1);
      return true;
    } on ApiException catch (error) {
      _createStatus = DataUiStatus.error;
      CustomToast.showToast(
        error.message ?? 'Failed to create leave request',
        type: ToastType.error,
      );
      notifyListeners();
      return false;
    } catch (_) {
      _createStatus = DataUiStatus.error;
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
      notifyListeners();
      return false;
    }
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
      'leavePolicy': _selectedLeavePolicyId,
      'status': _selectedStatus,
      'startDate': _selectedStartDate,
      'endDate': _selectedEndDate,
      'search': _searchQuery,
    };
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _selectedCompanyId = state['company'] as int?;
    _selectedLeavePolicyId = state['leavePolicy'] as int?;
    _selectedStatus = state['status'] as String?;
    _selectedStartDate = state['startDate'] as String?;
    _selectedEndDate = state['endDate'] as String?;
    _searchQuery = state['search'] as String?;
    _restoredPage = state['page'] as int?;
    notifyListeners();
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  void resetDataAndState() {
    _restoredPage = null;
    _hasViewPermission = false;
    _hasCreatePermission = false;
    _permissionStatus = DataUiStatus.initial;

    _utilsStatus = DataUiStatus.initial;
    _listStatus = DataUiStatus.initial;
    _createStatus = DataUiStatus.initial;
    _utilsError = null;
    _listError = null;

    _companies = const [];
    _selectedCompanyId = null;
    _statuses = const {};
    _filterPolicies.reset();
    _selectedLeavePolicyId = null;
    _selectedStatus = null;
    _selectedStartDate = null;
    _selectedEndDate = null;

    _leaveRequests = const [];
    _searchQuery = null;
    _currentPage = null;
    _totalPages = null;
    _listRequestSerial = 0;
    notifyListeners();
  }
}
