import 'package:dio/dio.dart' show CancelToken;
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/leaveManagement/employee_leave_management_models.dart';
import '../../models/permission_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/leaveManagementRepositories/my_leave_request_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import 'paged_option_list.dart';
import '../../routes/navigation_restorable.dart';
import '../common/paged_list.dart';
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
  DataUiStatus _createStatus = DataUiStatus.initial;

  String? _utilsError;

  DataUiStatus get utilsStatus => _utilsStatus;
  DataUiStatus get listStatus => list.status;
  DataUiStatus get createStatus => _createStatus;
  String? get utilsError => _utilsError;
  String? get listError => list.error;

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

  late final list = PagedList<EmployeeLeaveRequestListItemModel>(
    fetch: _fetchPage,
    idOf: (item) => item.id,
    notify: notifyListeners,
    failure: 'Failed to load your leave requests',
  );
  String? _searchQuery;

  List<EmployeeLeaveRequestListItemModel> get leaveRequests => list.items;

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
    await fetchLeaveRequests();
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
    await fetchLeaveRequests();
  }

  Future<void> selectStatus(String? status) async {
    if (status == _selectedStatus) return;
    _selectedStatus = status;
    notifyListeners();
    await fetchLeaveRequests();
  }

  Future<void> selectStartDate(String? date) async {
    if (date == _selectedStartDate) return;
    _selectedStartDate = date;
    notifyListeners();
    await fetchLeaveRequests();
  }

  Future<void> selectEndDate(String? date) async {
    if (date == _selectedEndDate) return;
    _selectedEndDate = date;
    notifyListeners();
    await fetchLeaveRequests();
  }

  Future<void> handleSearch(String query) async {
    _searchQuery = query.isEmpty ? null : query;
    await fetchLeaveRequests();
  }

  Future<void> clearSearch() async {
    _searchQuery = null;
    await fetchLeaveRequests();
  }

  // ── List fetch ────────────────────────────────────────────────────────────

  /// Reads the list from the start, with the filters in force. [silent] keeps
  /// the rows and the place on screen: for after a change to one of them.
  Future<void> fetchLeaveRequests({bool silent = false}) async {
    await list.refresh(silent: silent);
  }

  Future<PageResult<EmployeeLeaveRequestListItemModel>> _fetchPage(
    int page,
    int pageSize,
    CancelToken cancel,
  ) async {
    final result = await _repository.fetchLeaveRequests(
      leavePolicyId: _selectedLeavePolicyId,
      status: _selectedStatus,
      startDate: _selectedStartDate,
      endDate: _selectedEndDate,
      page: page,
      pageSize: pageSize,
      search: _searchQuery,
      cancelToken: cancel,
    );
    return (
      items: result.results,
      count: result.count,
      totalPages: result.totalPages,
    );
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
      await fetchLeaveRequests();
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

  @override
  Map<String, Object?>? captureNavigationState() {
    return {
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
    notifyListeners();
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  void resetDataAndState() {
    _hasViewPermission = false;
    _hasCreatePermission = false;
    _permissionStatus = DataUiStatus.initial;

    _utilsStatus = DataUiStatus.initial;
    _createStatus = DataUiStatus.initial;
    _utilsError = null;

    _companies = const [];
    _selectedCompanyId = null;
    _statuses = const {};
    _filterPolicies.reset();
    _selectedLeavePolicyId = null;
    _selectedStatus = null;
    _selectedStartDate = null;
    _selectedEndDate = null;

    list.reset();
    _searchQuery = null;
    notifyListeners();
  }
}
