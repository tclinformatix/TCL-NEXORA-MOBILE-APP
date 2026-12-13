import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/leaveManagement/employee_leave_management_models.dart';
import '../../models/permission_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/leaveManagementRepositories/employee_leave_management_repository.dart';
import '../../services/download_manager.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/pagination_utils.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import '../selection_mode_mixin.dart';
import '../../routes/navigation_restorable.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

class EmployeeLeaveManagementProvider extends SafeChangeNotifier
    with SelectionModeMixin<int>
    implements NavigationRestorable {
  final EmployeeLeaveManagementRepository _repository;

  EmployeeLeaveManagementProvider({
    required EmployeeLeaveManagementRepository repository,
  }) : _repository = repository;

  bool _hasViewPermission = false;
  bool _hasCreatePermission = false;
  bool _hasUpdatePermission = false;
  bool _hasDeletePermission = false;
  bool _hasAuditViewPermission = false;
  bool _hasAuditViewModelPermission = false;
  bool _hasExportPermission = false;
  bool _hasBulkPermission = false;
  DataUiStatus _permissionStatus = DataUiStatus.initial;

  bool get hasViewPermission => _hasViewPermission;
  bool get hasCreatePermission => _hasCreatePermission;
  bool get hasUpdatePermission => _hasUpdatePermission;
  bool get hasDeletePermission => _hasDeletePermission;
  bool get hasAuditViewPermission => _hasAuditViewPermission;
  bool get hasAuditViewModelPermission => _hasAuditViewModelPermission;
  bool get hasExportPermission => _hasExportPermission;
  bool get hasBulkPermission => _hasBulkPermission;
  DataUiStatus get permissionStatus => _permissionStatus;

  Future<void> checkActionPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    notifyListeners();

    final permissionsProvider = context.read<PermissionsProvider>();
    const feature = PermissionFeature.employeeLeaveManagement;
    final results = await permissionsProvider.bulkCheckPermissions(
      requests: [
        PermissionCheckRequest(feature, PermissionAction.view),
        PermissionCheckRequest(feature, PermissionAction.create),
        PermissionCheckRequest(feature, PermissionAction.update),
        PermissionCheckRequest(feature, PermissionAction.delete),
        PermissionCheckRequest(feature, PermissionAction.auditView),
        PermissionCheckRequest(feature, PermissionAction.auditViewModel),
        PermissionCheckRequest(feature, PermissionAction.export),
        PermissionCheckRequest(feature, PermissionAction.bulk),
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
        case PermissionAction.update:
          _hasUpdatePermission = result.allowed;
          break;
        case PermissionAction.delete:
          _hasDeletePermission = result.allowed;
          break;
        case PermissionAction.auditView:
          _hasAuditViewPermission = result.allowed;
          break;
        case PermissionAction.auditViewModel:
          _hasAuditViewModelPermission = result.allowed;
          break;
        case PermissionAction.export:
          _hasExportPermission = result.allowed;
          break;
        case PermissionAction.bulk:
          _hasBulkPermission = result.allowed;
          break;
      }
    }
    _permissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  DataUiStatus _utilsStatus = DataUiStatus.initial;
  DataUiStatus _listStatus = DataUiStatus.initial;
  DataUiStatus _historyStatus = DataUiStatus.initial;
  DataUiStatus _bulkActionStatus = DataUiStatus.initial;
  DataUiStatus _exportStatus = DataUiStatus.initial;

  String? _utilsError;
  String? _listError;
  String? _historyError;
  String? _bulkActionError;
  String? _exportError;

  DataUiStatus get utilsStatus => _utilsStatus;
  DataUiStatus get listStatus => _listStatus;
  DataUiStatus get historyStatus => _historyStatus;
  DataUiStatus get bulkActionStatus => _bulkActionStatus;
  DataUiStatus get exportStatus => _exportStatus;
  String? get utilsError => _utilsError;
  String? get listError => _listError;
  String? get historyError => _historyError;
  String? get bulkActionError => _bulkActionError;
  String? get exportError => _exportError;

  List<EmployeeLeaveCompanyModel> _companies = const [];
  int? _selectedCompanyId;
  Map<String, String> _statuses = const {};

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

  UtilsPaginatedList<EmployeeLeaveLocationModel> _filterLocationsPage =
      UtilsPaginatedList.initial();
  UtilsPaginatedList<EmployeeLeaveEmployeeOptionModel> _filterEmployeesPage =
      UtilsPaginatedList.initial();
  UtilsPaginatedList<EmployeeLeavePolicyOptionModel> _filterLeavePoliciesPage =
      UtilsPaginatedList.initial();

  bool _filterLocationsLoadingMore = false;
  bool _filterEmployeesLoadingMore = false;
  bool _filterLeavePoliciesLoadingMore = false;
  String _filterLocationSearch = '';
  String _filterEmployeeSearch = '';
  String _filterLeavePolicySearch = '';

  List<EmployeeLeaveLocationModel> _selectedLocations = const [];
  String? _selectedEmployeeId;
  int? _selectedLeavePolicyId;
  String? _selectedStatus;
  String? _selectedStartDate;
  String? _selectedEndDate;

  List<EmployeeLeaveLocationModel> get filterLocations =>
      _filterLocationsPage.results;
  List<EmployeeLeaveEmployeeOptionModel> get filterEmployees =>
      _filterEmployeesPage.results;
  List<EmployeeLeavePolicyOptionModel> get filterLeavePolicies =>
      _filterLeavePoliciesPage.results;
  bool get filterLocationsHasMore => _filterLocationsPage.hasMore;
  bool get filterEmployeesHasMore => _filterEmployeesPage.hasMore;
  bool get filterLeavePoliciesHasMore => _filterLeavePoliciesPage.hasMore;
  bool get filterLocationsLoadingMore => _filterLocationsLoadingMore;
  bool get filterEmployeesLoadingMore => _filterEmployeesLoadingMore;
  bool get filterLeavePoliciesLoadingMore => _filterLeavePoliciesLoadingMore;
  List<EmployeeLeaveLocationModel> get selectedLocations => _selectedLocations;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount =>
      (_selectedLocations.isNotEmpty ? 1 : 0) +
      (_selectedEmployeeId != null ? 1 : 0) +
      (_selectedLeavePolicyId != null ? 1 : 0) +
      (_selectedStatus != null ? 1 : 0) +
      (_selectedStartDate != null ? 1 : 0) +
      (_selectedEndDate != null ? 1 : 0);
  List<int> get selectedLocationIds =>
      _selectedLocations.map((location) => location.id).toList(growable: false);
  String? get selectedEmployeeId => _selectedEmployeeId;
  int? get selectedLeavePolicyId => _selectedLeavePolicyId;
  String? get selectedStatus => _selectedStatus;
  String? get selectedStartDate => _selectedStartDate;
  String? get selectedEndDate => _selectedEndDate;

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

  final Map<int, EmployeeLeaveRequestListItemModel> _selectedItemCache = {};

  List<int> get selectableIds => _leaveRequests
      .where(isItemSelectable)
      .map((request) => request.id)
      .toList(growable: false);
  int get selectionBarSelectableCount =>
      selectedCount + selectableIds.where((id) => !isSelected(id)).length;
  List<EmployeeLeaveRequestListItemModel> get selectedRequestItems =>
      selectedIds
          .map((id) => _selectedItemCache[id])
          .whereType<EmployeeLeaveRequestListItemModel>()
          .toList(growable: false);

  bool isItemSelectable(EmployeeLeaveRequestListItemModel item) =>
      item.status.toLowerCase() != 'cancelled';

  void startSelectionMode(EmployeeLeaveRequestListItemModel item) {
    if (!_hasBulkPermission) return;
    if (!isItemSelectable(item)) {
      CustomToast.showToast(
        'Cancelled leave requests cannot be selected',
        type: ToastType.warning,
      );
      return;
    }
    _selectedItemCache[item.id] = item;
    enterSelectionMode(item.id);
  }

  void startBulkSelection() {
    if (!_hasBulkPermission) return;
    if (selectableIds.isEmpty) {
      CustomToast.showToast(
        'No eligible leave requests are available on this page',
        type: ToastType.warning,
      );
      return;
    }
    enterSelectionMode();
  }

  void toggleItemSelection(EmployeeLeaveRequestListItemModel item) {
    if (!isItemSelectable(item)) {
      CustomToast.showToast(
        'Cancelled leave requests cannot be selected',
        type: ToastType.warning,
      );
      return;
    }
    final wasSelected = isSelected(item.id);
    toggleSelection(item.id);
    if (wasSelected) {
      _selectedItemCache.remove(item.id);
    } else {
      _selectedItemCache[item.id] = item;
    }
  }

  void toggleSelectAll() {
    final currentIds = selectableIds;
    final allCurrentSelected =
        currentIds.isNotEmpty && currentIds.every(isSelected);
    if (allCurrentSelected) {
      for (final id in currentIds) {
        selectedIds.remove(id);
        _selectedItemCache.remove(id);
      }
      notifyListeners();
      return;
    }
    for (final request in _leaveRequests.where(isItemSelectable)) {
      selectedIds.add(request.id);
      _selectedItemCache[request.id] = request;
    }
    notifyListeners();
  }

  void cancelSelectionMode() {
    _selectedItemCache.clear();
    exitSelectionMode();
  }

  AuditHistoryByIdResponse<EmployeeLeaveHistoryByIdData>? _historyById;
  AuditHistoryByIdResponse<EmployeeLeaveHistoryByIdData>? get historyById =>
      _historyById;

  UtilsPaginatedList<EmployeeLeaveLocationModel> _exportLocationsPage =
      UtilsPaginatedList.initial();
  bool _exportLocationsLoading = false;
  bool _exportLocationsLoadingMore = false;
  String _exportLocationSearch = '';
  int? _exportCompanyId;

  List<EmployeeLeaveLocationModel> get exportLocations =>
      _exportLocationsPage.results;
  bool get exportLocationsLoading => _exportLocationsLoading;
  bool get exportLocationsLoadingMore => _exportLocationsLoadingMore;
  bool get exportLocationsHasMore => _exportLocationsPage.hasMore;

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
      _selectedCompanyId ??= _companies.firstOrNull?.id;

      if (_selectedCompanyId == null) {
        _utilsStatus = DataUiStatus.loaded;
        notifyListeners();
        return;
      }
      await _loadCompanyScopedData();
    } on ApiException catch (error) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = error.message ?? 'Failed to load employee leave filters';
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

    final utils = await _repository.fetchUtils(
      companyId: companyId,
      location: true,
      locationSearch: _filterLocationSearch.isEmpty
          ? null
          : _filterLocationSearch,
      locationIds: selectedLocationIds,
      employee: true,
      employeeSearch: _filterEmployeeSearch.isEmpty
          ? null
          : _filterEmployeeSearch,
      leave: true,
      leaveSearch: _filterLeavePolicySearch.isEmpty
          ? null
          : _filterLeavePolicySearch,
    );
    _filterLocationsPage =
        utils.locations ??
        UtilsPaginatedList<EmployeeLeaveLocationModel>.initial();
    _filterEmployeesPage =
        utils.employees ??
        UtilsPaginatedList<EmployeeLeaveEmployeeOptionModel>.initial();
    _filterLeavePoliciesPage =
        utils.leavePolicies ??
        UtilsPaginatedList<EmployeeLeavePolicyOptionModel>.initial();
    _utilsStatus = DataUiStatus.loaded;
    notifyListeners();
    await fetchLeaveRequests(page: 1);
  }

  Future<void> selectCompany(int? companyId) async {
    if (companyId == _selectedCompanyId) return;
    _selectedCompanyId = companyId;
    _clearScopedFilters();
    cancelSelectionMode();
    if (companyId == null) {
      _leaveRequests = const [];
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
      _utilsError = error.message ?? 'Failed to load employee leave filters';
      notifyListeners();
    } catch (_) {
      _utilsStatus = DataUiStatus.error;
      _utilsError =
          'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  void _clearScopedFilters() {
    _filterLocationsPage = UtilsPaginatedList.initial();
    _filterEmployeesPage = UtilsPaginatedList.initial();
    _filterLeavePoliciesPage = UtilsPaginatedList.initial();
    _filterLocationSearch = '';
    _filterEmployeeSearch = '';
    _filterLeavePolicySearch = '';
    _selectedLocations = const [];
    _selectedEmployeeId = null;
    _selectedLeavePolicyId = null;
    _selectedStatus = null;
    _selectedStartDate = null;
    _selectedEndDate = null;
  }

  Future<void> resetFilters() async {
    _selectedCompanyId = _companies.firstOrNull?.id;
    _clearScopedFilters();
    _searchQuery = null;
    cancelSelectionMode();
    if (_selectedCompanyId == null) {
      _leaveRequests = const [];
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
      _utilsError = error.message ?? 'Failed to reset employee leave filters';
      notifyListeners();
    } catch (_) {
      _utilsStatus = DataUiStatus.error;
      _utilsError =
          'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> selectLocations(
    List<EmployeeLeaveLocationModel> locations,
  ) async {
    _selectedLocations = List.unmodifiable(locations);
    _selectedEmployeeId = null;
    _filterEmployeeSearch = '';
    _filterEmployeesPage = UtilsPaginatedList.initial();
    notifyListeners();
    await _reloadEmployees();
    await fetchLeaveRequests(page: 1);
  }

  Future<void> searchFilterLocations(String query) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    _filterLocationSearch = query;
    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        location: true,
        locationSearch: query.isEmpty ? null : query,
      );
      _filterLocationsPage = result.locations ?? UtilsPaginatedList.initial();
      notifyListeners();
    } catch (_) {}
  }

  Future<void> loadMoreFilterLocations() async {
    final companyId = _selectedCompanyId;
    if (companyId == null ||
        _filterLocationsLoadingMore ||
        !_filterLocationsPage.hasMore) {
      return;
    }
    _filterLocationsLoadingMore = true;
    notifyListeners();
    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        location: true,
        locationSearch: _filterLocationSearch.isEmpty
            ? null
            : _filterLocationSearch,
        locationPageParams: _filterLocationsPage.nextPageQueryParams,
      );
      _filterLocationsPage = _filterLocationsPage.appendPage(
        result.locations ?? UtilsPaginatedList.initial(),
      );
    } catch (_) {
    } finally {
      _filterLocationsLoadingMore = false;
      notifyListeners();
    }
  }

  Future<void> _reloadEmployees() async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        locationIds: selectedLocationIds,
        employee: true,
        employeeSearch: _filterEmployeeSearch.isEmpty
            ? null
            : _filterEmployeeSearch,
      );
      _filterEmployeesPage = result.employees ?? UtilsPaginatedList.initial();
      notifyListeners();
    } catch (_) {}
  }

  Future<void> searchFilterEmployees(String query) async {
    _filterEmployeeSearch = query;
    await _reloadEmployees();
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
        locationIds: selectedLocationIds,
        employee: true,
        employeeSearch: _filterEmployeeSearch.isEmpty
            ? null
            : _filterEmployeeSearch,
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

  Future<void> searchFilterLeavePolicies(String query) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    _filterLeavePolicySearch = query;
    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        leave: true,
        leaveSearch: query.isEmpty ? null : query,
      );
      _filterLeavePoliciesPage =
          result.leavePolicies ?? UtilsPaginatedList.initial();
      notifyListeners();
    } catch (_) {}
  }

  Future<void> loadMoreFilterLeavePolicies() async {
    final companyId = _selectedCompanyId;
    if (companyId == null ||
        _filterLeavePoliciesLoadingMore ||
        !_filterLeavePoliciesPage.hasMore) {
      return;
    }
    _filterLeavePoliciesLoadingMore = true;
    notifyListeners();
    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        leave: true,
        leaveSearch: _filterLeavePolicySearch.isEmpty
            ? null
            : _filterLeavePolicySearch,
        leavePageParams: _filterLeavePoliciesPage.nextPageQueryParams,
      );
      _filterLeavePoliciesPage = _filterLeavePoliciesPage.appendPage(
        result.leavePolicies ?? UtilsPaginatedList.initial(),
      );
    } catch (_) {
    } finally {
      _filterLeavePoliciesLoadingMore = false;
      notifyListeners();
    }
  }

  Future<void> selectEmployee(String? employeeId) async {
    if (employeeId == _selectedEmployeeId) return;
    _selectedEmployeeId = employeeId;
    notifyListeners();
    await fetchLeaveRequests(page: 1);
  }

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
        companyId: _selectedCompanyId,
        locationIds: selectedLocationIds,
        employeeId: _selectedEmployeeId,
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
      _listError = error.message ?? 'Failed to load employee leave requests';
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

  Future<EmployeeLeaveBulkActionResult?> performBulkAction({
    required EmployeeLeaveBulkAction action,
    String? comments,
  }) async {
    if (selectedIds.isEmpty) return null;
    if (action == EmployeeLeaveBulkAction.reject &&
        (comments == null || comments.trim().isEmpty)) {
      CustomToast.showToast(
        'A rejection reason is required',
        type: ToastType.warning,
      );
      return null;
    }

    final requestIds = selectedIds.toList(growable: false);
    _bulkActionStatus = DataUiStatus.loading;
    _bulkActionError = null;
    notifyListeners();
    try {
      final result = await _repository.performBulkAction(
        action: action,
        leaveRequestIds: requestIds,
        comments: comments,
      );
      _bulkActionStatus = DataUiStatus.loaded;
      cancelSelectionMode();
      await fetchLeaveRequests(page: _currentPage);
      return result;
    } on ApiException catch (error) {
      _bulkActionStatus = DataUiStatus.error;
      _bulkActionError =
          error.message ?? 'Failed to process the selected leave requests';
      CustomToast.showToast(_bulkActionError!, type: ToastType.error);
      notifyListeners();
      return null;
    } catch (_) {
      _bulkActionStatus = DataUiStatus.error;
      _bulkActionError =
          'Network error. Please check your connection and try again.';
      CustomToast.showToast(_bulkActionError!, type: ToastType.error);
      notifyListeners();
      return null;
    }
  }

  Future<void> fetchHistoryById({
    required int leaveRequestId,
    bool force = false,
  }) async {
    if (!force && _historyStatus == DataUiStatus.loading) return;
    _historyStatus = DataUiStatus.loading;
    _historyError = null;
    notifyListeners();
    try {
      final result = await _repository.fetchHistoryById(leaveRequestId);
      _historyById = result;
      _historyStatus = result.history.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (error) {
      _historyById = null;
      _historyStatus = DataUiStatus.error;
      _historyError = error.message ?? 'Failed to load leave request history';
      notifyListeners();
    } catch (_) {
      _historyById = null;
      _historyStatus = DataUiStatus.error;
      _historyError =
          'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  void clearHistory() {
    _historyById = null;
    _historyStatus = DataUiStatus.initial;
    _historyError = null;
  }

  Future<void> prepareExportLocations(int companyId) async {
    _exportCompanyId = companyId;
    _exportLocationSearch = '';
    _exportLocationsPage = UtilsPaginatedList.initial();
    _exportLocationsLoading = true;
    _exportError = null;
    _exportStatus = DataUiStatus.initial;
    notifyListeners();
    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        location: true,
      );
      if (_exportCompanyId != companyId) return;
      _exportLocationsPage = result.locations ?? UtilsPaginatedList.initial();
    } on ApiException catch (error) {
      _exportError = error.message ?? 'Failed to load locations';
    } catch (_) {
      _exportError =
          'Network error. Please check your connection and try again.';
    } finally {
      if (_exportCompanyId == companyId) {
        _exportLocationsLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> searchExportLocations(String query) async {
    final companyId = _exportCompanyId;
    if (companyId == null) return;
    _exportLocationSearch = query;
    _exportLocationsLoading = true;
    notifyListeners();
    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        location: true,
        locationSearch: query.isEmpty ? null : query,
      );
      if (_exportCompanyId != companyId || _exportLocationSearch != query) {
        return;
      }
      _exportLocationsPage = result.locations ?? UtilsPaginatedList.initial();
    } catch (_) {
    } finally {
      if (_exportCompanyId == companyId && _exportLocationSearch == query) {
        _exportLocationsLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadMoreExportLocations() async {
    final companyId = _exportCompanyId;
    if (companyId == null ||
        _exportLocationsLoadingMore ||
        !_exportLocationsPage.hasMore) {
      return;
    }
    _exportLocationsLoadingMore = true;
    notifyListeners();
    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        location: true,
        locationSearch: _exportLocationSearch.isEmpty
            ? null
            : _exportLocationSearch,
        locationPageParams: _exportLocationsPage.nextPageQueryParams,
      );
      _exportLocationsPage = _exportLocationsPage.appendPage(
        result.locations ?? UtilsPaginatedList.initial(),
      );
    } catch (_) {
    } finally {
      _exportLocationsLoadingMore = false;
      notifyListeners();
    }
  }

  Future<DownloadResult?> downloadLeaveSummary({
    required int companyId,
    String? selectedDate,
    String? startDate,
    String? endDate,
    String? leaveStatus,
    List<int> locationIds = const [],
  }) async {
    _exportStatus = DataUiStatus.loading;
    _exportError = null;
    notifyListeners();
    try {
      final result = await _repository.downloadLeaveSummary(
        companyId: companyId,
        selectedDate: selectedDate,
        startDate: startDate,
        endDate: endDate,
        leaveStatus: leaveStatus,
        locationIds: locationIds,
      );
      _exportStatus = DataUiStatus.loaded;
      CustomToast.showToast(
        'Leave request summary downloaded successfully',
        type: ToastType.success,
      );
      notifyListeners();
      return result;
    } on ApiException catch (error) {
      _exportStatus = DataUiStatus.error;
      _exportError =
          error.message ?? 'Failed to download leave request summary';
      CustomToast.showToast(_exportError!, type: ToastType.error);
      notifyListeners();
      return null;
    } catch (_) {
      _exportStatus = DataUiStatus.error;
      _exportError =
          'Network error. Please check your connection and try again.';
      CustomToast.showToast(_exportError!, type: ToastType.error);
      notifyListeners();
      return null;
    }
  }

  // ── Create Form ──────────────────────────────────────────────────────────
  //
  // The create-request form is opened from the list screen's FAB. It has its
  // own company/employee-scoped state, independent of the filter drawer's
  // (the form lets the user pick a different company than the one currently
  // filtered) — same pattern as Workshifts' `formLocations`/`formDepartments`.

  UtilsPaginatedList<EmployeeLeaveEmployeeOptionModel> _formEmployeesPage =
      UtilsPaginatedList.initial();
  bool _formEmployeesLoading = false;
  bool _formEmployeesLoadingMore = false;
  String _formEmployeeSearch = '';

  List<EmployeeLeaveEmployeeOptionModel> get formEmployees =>
      _formEmployeesPage.results;
  bool get formEmployeesLoading => _formEmployeesLoading;
  bool get formEmployeesLoadingMore => _formEmployeesLoadingMore;
  bool get formEmployeesHasMore => _formEmployeesPage.hasMore;

  Future<void> loadFormEmployees({required int companyId}) async {
    _formEmployeesLoading = true;
    notifyListeners();
    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        employee: true,
        employeeSearch: _formEmployeeSearch.isEmpty
            ? null
            : _formEmployeeSearch,
      );
      _formEmployeesPage = result.employees ?? UtilsPaginatedList.initial();
    } catch (_) {
    } finally {
      _formEmployeesLoading = false;
      notifyListeners();
    }
  }

  Future<void> searchFormEmployees({
    required int companyId,
    required String query,
  }) async {
    _formEmployeeSearch = query;
    await loadFormEmployees(companyId: companyId);
  }

  Future<void> loadMoreFormEmployees({required int companyId}) async {
    if (_formEmployeesLoadingMore || !_formEmployeesPage.hasMore) return;
    _formEmployeesLoadingMore = true;
    notifyListeners();
    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        employee: true,
        employeeSearch: _formEmployeeSearch.isEmpty
            ? null
            : _formEmployeeSearch,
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

  DataUiStatus _eligiblePoliciesStatus = DataUiStatus.initial;
  List<EmployeeLeaveEligiblePolicyModel> _eligiblePolicies = const [];

  DataUiStatus get eligiblePoliciesStatus => _eligiblePoliciesStatus;
  List<EmployeeLeaveEligiblePolicyModel> get eligiblePolicies =>
      _eligiblePolicies;

  Future<void> fetchEligiblePolicies({
    required int companyId,
    required String employeeId,
  }) async {
    _eligiblePoliciesStatus = DataUiStatus.loading;
    notifyListeners();
    try {
      final result = await _repository.fetchEligiblePolicies(
        companyId: companyId,
        employeeId: employeeId,
      );
      _eligiblePolicies = result.results;
      _eligiblePoliciesStatus = DataUiStatus.loaded;
    } catch (_) {
      _eligiblePolicies = const [];
      _eligiblePoliciesStatus = DataUiStatus.error;
    } finally {
      notifyListeners();
    }
  }

  DataUiStatus _policyBreakdownStatus = DataUiStatus.initial;
  EmployeeLeavePolicyBreakdownModel? _policyBreakdown;

  DataUiStatus get policyBreakdownStatus => _policyBreakdownStatus;
  EmployeeLeavePolicyBreakdownModel? get policyBreakdown => _policyBreakdown;

  Future<void> fetchPolicyBreakdown({
    required int companyId,
    required int leavePolicyId,
    required String employeeId,
  }) async {
    _policyBreakdownStatus = DataUiStatus.loading;
    notifyListeners();
    try {
      _policyBreakdown = await _repository.fetchPolicyBreakdown(
        companyId: companyId,
        leavePolicyId: leavePolicyId,
        employeeId: employeeId,
      );
      _policyBreakdownStatus = DataUiStatus.loaded;
    } catch (_) {
      _policyBreakdown = null;
      _policyBreakdownStatus = DataUiStatus.error;
    } finally {
      notifyListeners();
    }
  }

  void clearPolicyBreakdown() {
    _policyBreakdown = null;
    _policyBreakdownStatus = DataUiStatus.initial;
    notifyListeners();
  }

  DataUiStatus _previewStatus = DataUiStatus.initial;
  EmployeeLeaveRequestPreviewModel? _requestPreview;

  DataUiStatus get previewStatus => _previewStatus;
  EmployeeLeaveRequestPreviewModel? get requestPreview => _requestPreview;

  Future<void> fetchPreview({
    required int leavePolicyId,
    required String employeeId,
    required String leaveStartDate,
    required String leaveEndDate,
    int? leaveRequestId,
  }) async {
    _previewStatus = DataUiStatus.loading;
    notifyListeners();
    try {
      _requestPreview = await _repository.fetchPreview(
        leavePolicyId: leavePolicyId,
        employeeId: employeeId,
        leaveStartDate: leaveStartDate,
        leaveEndDate: leaveEndDate,
        leaveRequestId: leaveRequestId,
      );
      _previewStatus = DataUiStatus.loaded;
    } catch (_) {
      _requestPreview = null;
      _previewStatus = DataUiStatus.error;
    } finally {
      notifyListeners();
    }
  }

  void clearPreview() {
    _requestPreview = null;
    _previewStatus = DataUiStatus.initial;
    notifyListeners();
  }

  DataUiStatus _createStatus = DataUiStatus.initial;
  DataUiStatus get createStatus => _createStatus;

  Future<bool> createLeaveRequest({
    required String employeeId,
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
        employeeId: employeeId,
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

  void resetFormState() {
    _formEmployeesPage = UtilsPaginatedList.initial();
    _formEmployeesLoading = false;
    _formEmployeesLoadingMore = false;
    _formEmployeeSearch = '';
    _eligiblePolicies = const [];
    _eligiblePoliciesStatus = DataUiStatus.initial;
    _policyBreakdown = null;
    _policyBreakdownStatus = DataUiStatus.initial;
    _requestPreview = null;
    _previewStatus = DataUiStatus.initial;
    _createStatus = DataUiStatus.initial;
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
      'locations': _selectedLocations,
      'employee': _selectedEmployeeId,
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
    _selectedLocations =
        (state['locations'] as List<EmployeeLeaveLocationModel>?) ?? const [];
    _selectedEmployeeId = state['employee'] as String?;
    _selectedLeavePolicyId = state['leavePolicy'] as int?;
    _selectedStatus = state['status'] as String?;
    _selectedStartDate = state['startDate'] as String?;
    _selectedEndDate = state['endDate'] as String?;
    _searchQuery = state['search'] as String?;
    _restoredPage = state['page'] as int?;
    notifyListeners();
  }

  void resetDataAndState() {
    _restoredPage = null;
    _hasViewPermission = false;
    _hasCreatePermission = false;
    _hasUpdatePermission = false;
    _hasDeletePermission = false;
    _hasAuditViewPermission = false;
    _hasAuditViewModelPermission = false;
    _hasExportPermission = false;
    _hasBulkPermission = false;
    _permissionStatus = DataUiStatus.initial;

    _utilsStatus = DataUiStatus.initial;
    _listStatus = DataUiStatus.initial;
    _historyStatus = DataUiStatus.initial;
    _bulkActionStatus = DataUiStatus.initial;
    _exportStatus = DataUiStatus.initial;
    _utilsError = null;
    _listError = null;
    _historyError = null;
    _bulkActionError = null;
    _exportError = null;

    _companies = const [];
    _selectedCompanyId = null;
    _statuses = const {};
    _clearScopedFilters();

    _leaveRequests = const [];
    _searchQuery = null;
    _currentPage = null;
    _totalPages = null;
    _listRequestSerial = 0;

    _historyById = null;
    _selectedItemCache.clear();
    resetSelectionMode();

    _exportLocationsPage = UtilsPaginatedList.initial();
    _exportLocationsLoading = false;
    _exportLocationsLoadingMore = false;
    _exportLocationSearch = '';
    _exportCompanyId = null;
    resetFormState();
    notifyListeners();
  }
}
