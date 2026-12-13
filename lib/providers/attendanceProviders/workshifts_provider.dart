import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/attendance/workshifts_models.dart';
import '../../models/audit_history_models.dart';
import '../../models/permission_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/attendanceRepositories/workshifts_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import '../../routes/navigation_restorable.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

class WorkshiftsProvider extends SafeChangeNotifier
    implements NavigationRestorable {
  final WorkshiftsRepository _repository;

  WorkshiftsProvider({required WorkshiftsRepository repository})
    : _repository = repository;

  // ── Permissions ───────────────────────────────────────────────────────────

  bool _hasViewPermission = false;
  bool _hasCreatePermission = false;
  bool _hasUpdatePermission = false;
  bool _hasDeletePermission = false;
  bool _hasAuditViewPermission = false;
  bool _hasAuditViewModelPermission = false;

  bool get hasViewPermission => _hasViewPermission;
  bool get hasCreatePermission => _hasCreatePermission;
  bool get hasUpdatePermission => _hasUpdatePermission;
  bool get hasDeletePermission => _hasDeletePermission;
  bool get hasAuditViewPermission => _hasAuditViewPermission;
  bool get hasAuditViewModelPermission => _hasAuditViewModelPermission;

  Future<void> checkActionPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    final permissionProvider = context.read<PermissionsProvider>();

    final results = await permissionProvider.bulkCheckPermissions(
      requests: [
        PermissionCheckRequest(
          PermissionFeature.workshifts,
          PermissionAction.view,
        ),
        PermissionCheckRequest(
          PermissionFeature.workshifts,
          PermissionAction.create,
        ),
        PermissionCheckRequest(
          PermissionFeature.workshifts,
          PermissionAction.update,
        ),
        PermissionCheckRequest(
          PermissionFeature.workshifts,
          PermissionAction.delete,
        ),
        PermissionCheckRequest(
          PermissionFeature.workshifts,
          PermissionAction.auditView,
        ),
        PermissionCheckRequest(
          PermissionFeature.workshifts,
          PermissionAction.auditViewModel,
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
      }
    }
    notifyListeners();
  }

  // ── Statuses / errors ─────────────────────────────────────────────────────

  DataUiStatus _utilsStatus = DataUiStatus.initial;
  DataUiStatus _listStatus = DataUiStatus.initial;
  DataUiStatus _historyByIdStatus = DataUiStatus.initial;

  String? _utilsError;
  String? _listError;
  String? _historyByIdError;

  DataUiStatus get utilsStatus => _utilsStatus;
  DataUiStatus get listStatus => _listStatus;
  DataUiStatus get historyByIdStatus => _historyByIdStatus;

  String? get utilsError => _utilsError;
  String? get listError => _listError;
  String? get historyByIdError => _historyByIdError;

  // ── Company (filter) ──────────────────────────────────────────────────────

  List<WorkshiftsUtilsCompanyModel> _companies = const [];
  int? _selectedCompanyId;

  List<WorkshiftsUtilsCompanyModel> get filterCompanies => _companies;
  int? get selectedCompanyId => _selectedCompanyId;

  WorkshiftsUtilsCompanyModel? get selectedCompany {
    final id = _selectedCompanyId;
    if (id == null) return null;
    for (final c in _companies) {
      if (c.id == id) return c;
    }
    return null;
  }

  // ── Filter locations (single-select, paginated) ──────────────────────────

  UtilsPaginatedList<WorkshiftLocationModel> _filterLocationsPage =
      UtilsPaginatedList.initial();
  bool _filterLocationsLoadingMore = false;
  String _filterLocationSearch = '';
  int? _selectedLocationId;

  List<WorkshiftLocationModel> get filterLocations =>
      _filterLocationsPage.results;
  bool get filterLocationsHasMore => _filterLocationsPage.hasMore;
  bool get filterLocationsLoadingMore => _filterLocationsLoadingMore;
  int? get selectedLocationId => _selectedLocationId;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount =>
      (_selectedLocationId != null ? 1 : 0) +
      (_selectedDepartmentId != null ? 1 : 0);

  // ── Filter departments (single-select, paginated, scoped to selected location) ─

  UtilsPaginatedList<WorkshiftDepartmentModel> _filterDepartmentsPage =
      UtilsPaginatedList.initial();
  bool _filterDepartmentsLoadingMore = false;
  String _filterDepartmentSearch = '';
  int? _selectedDepartmentId;

  List<WorkshiftDepartmentModel> get filterDepartments =>
      _filterDepartmentsPage.results;
  bool get filterDepartmentsHasMore => _filterDepartmentsPage.hasMore;
  bool get filterDepartmentsLoadingMore => _filterDepartmentsLoadingMore;
  int? get selectedDepartmentId => _selectedDepartmentId;

  // ── Form locations/departments (multi-select, paginated, company-scoped
  // only — NOT location-dependent, since the form allows multiple locations
  // at once so there's no single location to scope by) ─────────────────────

  UtilsPaginatedList<WorkshiftLocationModel> _formLocationsPage =
      UtilsPaginatedList.initial();
  bool _formLocationsLoading = false;
  bool _formLocationsLoadingMore = false;
  String _formLocationSearch = '';

  UtilsPaginatedList<WorkshiftDepartmentModel> _formDepartmentsPage =
      UtilsPaginatedList.initial();
  bool _formDepartmentsLoading = false;
  bool _formDepartmentsLoadingMore = false;
  String _formDepartmentSearch = '';

  List<WorkshiftLocationModel> get formLocations => _formLocationsPage.results;
  bool get formLocationsHasMore => _formLocationsPage.hasMore;
  bool get formLocationsLoading => _formLocationsLoading;
  bool get formLocationsLoadingMore => _formLocationsLoadingMore;

  List<WorkshiftDepartmentModel> get formDepartments =>
      _formDepartmentsPage.results;
  bool get formDepartmentsHasMore => _formDepartmentsPage.hasMore;
  bool get formDepartmentsLoading => _formDepartmentsLoading;
  bool get formDepartmentsLoadingMore => _formDepartmentsLoadingMore;

  // ── List data ─────────────────────────────────────────────────────────────

  List<WorkshiftListItemModel> _workshifts = const [];
  List<WorkshiftListItemModel> get workshifts => _workshifts;

  String? _searchQuery;
  int? _currentPage;
  int? _totalPages;
  int _pageSize = 20;
  int? get currentPage => _currentPage;
  int? get totalPages => _totalPages;
  int get pageSize => _pageSize;

  bool get canGoPrevious => _currentPage != null && _currentPage! > 1;
  bool get canGoNext =>
      _currentPage != null &&
      _totalPages != null &&
      _currentPage! < _totalPages!;

  // ── History ───────────────────────────────────────────────────────────────

  AuditHistoryByIdResponse<WorkshiftsHistoryByIdData>? _historyById;
  int? _lastHistoryByIdId;

  AuditHistoryByIdResponse<WorkshiftsHistoryByIdData>? get historyById =>
      _historyById;

  // ── Utils / company selection ────────────────────────────────────────────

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
      final staticUtils = await _repository.fetchUtils(static_: true);
      _companies = staticUtils.companies;

      if (_selectedCompanyId == null && _companies.isNotEmpty) {
        _selectedCompanyId = _companies.first.id;
      }

      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();

      if (_selectedCompanyId != null) {
        await _loadCompanyScopedData();
      }
    } on ApiException catch (e) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = e.message ?? 'Failed to load companies';
      notifyListeners();
    } catch (_) {
      _utilsStatus = DataUiStatus.error;
      _utilsError =
          'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> _loadCompanyScopedData() async {
    await Future.wait([
      _fetchFilterLocations(reset: true),
      _fetchFilterDepartments(reset: true),
    ]);
    await fetchWorkshifts();
  }

  Future<void> selectCompany(int? id) async {
    if (id == _selectedCompanyId) return;

    _selectedCompanyId = id;
    _selectedLocationId = null;
    _selectedDepartmentId = null;
    _filterLocationSearch = '';
    _filterDepartmentSearch = '';
    _filterLocationsPage = UtilsPaginatedList.initial();
    _filterDepartmentsPage = UtilsPaginatedList.initial();
    clearHistoryById();
    notifyListeners();

    if (id != null) {
      await _loadCompanyScopedData();
    } else {
      _workshifts = const [];
      _listStatus = DataUiStatus.initial;
      notifyListeners();
    }
  }

  Future<void> resetFilters() async {
    _selectedLocationId = null;
    _selectedDepartmentId = null;
    _filterLocationSearch = '';
    _filterDepartmentSearch = '';
    _filterLocationsPage = UtilsPaginatedList.initial();
    _filterDepartmentsPage = UtilsPaginatedList.initial();
    _searchQuery = null;

    final firstCompany = _companies.firstOrNull;
    _selectedCompanyId = firstCompany?.id;
    notifyListeners();

    if (_selectedCompanyId != null) {
      await _loadCompanyScopedData();
    }
  }

  // ── Filter locations ──────────────────────────────────────────────────────

  Future<void> _fetchFilterLocations({
    bool reset = false,
    bool loadMore = false,
  }) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;

    if (loadMore) {
      if (_filterLocationsLoadingMore || !_filterLocationsPage.hasMore) return;
      _filterLocationsLoadingMore = true;
      notifyListeners();
    } else if (reset) {
      _filterLocationsPage = UtilsPaginatedList.initial();
    }

    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        location: true,
        locationSearch: _filterLocationSearch.isEmpty
            ? null
            : _filterLocationSearch,
        pageParams: loadMore ? _filterLocationsPage.nextPageQueryParams : null,
      );
      final page =
          result.locations ??
          UtilsPaginatedList<WorkshiftLocationModel>.initial();
      _filterLocationsPage = loadMore
          ? _filterLocationsPage.appendPage(page)
          : page;
    } catch (_) {
      // Filter option loading failures are non-fatal; the field just shows fewer/no options.
    } finally {
      _filterLocationsLoadingMore = false;
      notifyListeners();
    }
  }

  Future<void> selectLocation(int? id) async {
    if (id == _selectedLocationId) return;
    _selectedLocationId = id;
    _selectedDepartmentId = null;
    _filterDepartmentSearch = '';
    _filterDepartmentsPage = UtilsPaginatedList.initial();
    notifyListeners();

    await _fetchFilterDepartments(reset: true);
    await fetchWorkshifts();
  }

  Future<void> searchFilterLocations(String query) async {
    _filterLocationSearch = query;
    await _fetchFilterLocations(reset: true);
  }

  Future<void> loadMoreFilterLocations() =>
      _fetchFilterLocations(loadMore: true);

  // ── Filter departments ─────────────────────────────────────────────────────

  Future<void> _fetchFilterDepartments({
    bool reset = false,
    bool loadMore = false,
  }) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;

    if (loadMore) {
      if (_filterDepartmentsLoadingMore || !_filterDepartmentsPage.hasMore) {
        return;
      }
      _filterDepartmentsLoadingMore = true;
      notifyListeners();
    } else if (reset) {
      _filterDepartmentsPage = UtilsPaginatedList.initial();
    }

    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        department: true,
        locationId: _selectedLocationId,
        departmentSearch: _filterDepartmentSearch.isEmpty
            ? null
            : _filterDepartmentSearch,
        pageParams: loadMore
            ? _filterDepartmentsPage.nextPageQueryParams
            : null,
      );
      final page =
          result.departments ??
          UtilsPaginatedList<WorkshiftDepartmentModel>.initial();
      _filterDepartmentsPage = loadMore
          ? _filterDepartmentsPage.appendPage(page)
          : page;
    } catch (_) {
      // Filter option loading failures are non-fatal; the field just shows fewer/no options.
    } finally {
      _filterDepartmentsLoadingMore = false;
      notifyListeners();
    }
  }

  Future<void> selectDepartment(int? id) async {
    if (id == _selectedDepartmentId) return;
    _selectedDepartmentId = id;
    notifyListeners();
    await fetchWorkshifts();
  }

  Future<void> searchFilterDepartments(String query) async {
    _filterDepartmentSearch = query;
    await _fetchFilterDepartments(reset: true);
  }

  Future<void> loadMoreFilterDepartments() =>
      _fetchFilterDepartments(loadMore: true);

  // ── Form (create/update) company/location/department ──────────────────────
  //
  // The create/update form is single-select for company/location/department
  // (the API accepts arrays but only one of each is ever sent) and mirrors
  // the filter drawer's cascading pattern — department scoped by location.
  // Selection itself lives in the form widget's own local state, not here;
  // these methods just take the ids explicitly rather than reading
  // `_selectedCompanyId`/`_selectedLocationId`, because the form lets the
  // user pick a different company than the one currently filtered (when
  // more than one is available) so it can't just reuse the filter's state.

  /// Loads both the location and department choices for the create/update
  /// form, scoped to [companyId] (and [locationId] for departments, if the
  /// form already has one selected — e.g. when prefilling an edit).
  Future<void> loadFormEntities({
    required int companyId,
    int? locationId,
  }) async {
    _formLocationSearch = '';
    _formDepartmentSearch = '';
    _formLocationsPage = UtilsPaginatedList.initial();
    _formDepartmentsPage = UtilsPaginatedList.initial();
    _formLocationsLoading = true;
    _formDepartmentsLoading = true;
    notifyListeners();

    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        location: true,
        department: true,
        locationId: locationId,
      );
      _formLocationsPage = result.locations ?? UtilsPaginatedList.initial();
      _formDepartmentsPage = result.departments ?? UtilsPaginatedList.initial();
    } catch (_) {
      // Non-fatal: the dropdowns just show no options.
    } finally {
      _formLocationsLoading = false;
      _formDepartmentsLoading = false;
      notifyListeners();
    }
  }

  Future<void> searchFormLocations({
    required int companyId,
    required String query,
  }) async {
    _formLocationSearch = query;
    _formLocationsLoading = true;
    _formLocationsPage = UtilsPaginatedList.initial();
    notifyListeners();

    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        location: true,
        locationSearch: query.isEmpty ? null : query,
      );
      _formLocationsPage = result.locations ?? UtilsPaginatedList.initial();
    } catch (_) {
    } finally {
      _formLocationsLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadMoreFormLocations({required int companyId}) async {
    if (_formLocationsLoadingMore || !_formLocationsPage.hasMore) return;

    _formLocationsLoadingMore = true;
    notifyListeners();

    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        location: true,
        locationSearch: _formLocationSearch.isEmpty
            ? null
            : _formLocationSearch,
        pageParams: _formLocationsPage.nextPageQueryParams,
      );
      final page =
          result.locations ??
          UtilsPaginatedList<WorkshiftLocationModel>.initial();
      _formLocationsPage = _formLocationsPage.appendPage(page);
    } catch (_) {
    } finally {
      _formLocationsLoadingMore = false;
      notifyListeners();
    }
  }

  /// Re-scopes the department list to [locationId] (or clears the scope
  /// back to the whole company when null) — call when the form's location
  /// selection changes.
  Future<void> loadFormDepartments({
    required int companyId,
    int? locationId,
  }) async {
    _formDepartmentSearch = '';
    _formDepartmentsPage = UtilsPaginatedList.initial();
    _formDepartmentsLoading = true;
    notifyListeners();

    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        department: true,
        locationId: locationId,
      );
      _formDepartmentsPage = result.departments ?? UtilsPaginatedList.initial();
    } catch (_) {
    } finally {
      _formDepartmentsLoading = false;
      notifyListeners();
    }
  }

  Future<void> searchFormDepartments({
    required int companyId,
    int? locationId,
    required String query,
  }) async {
    _formDepartmentSearch = query;
    _formDepartmentsLoading = true;
    _formDepartmentsPage = UtilsPaginatedList.initial();
    notifyListeners();

    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        department: true,
        locationId: locationId,
        departmentSearch: query.isEmpty ? null : query,
      );
      _formDepartmentsPage = result.departments ?? UtilsPaginatedList.initial();
    } catch (_) {
    } finally {
      _formDepartmentsLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadMoreFormDepartments({
    required int companyId,
    int? locationId,
  }) async {
    if (_formDepartmentsLoadingMore || !_formDepartmentsPage.hasMore) return;

    _formDepartmentsLoadingMore = true;
    notifyListeners();

    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        department: true,
        locationId: locationId,
        departmentSearch: _formDepartmentSearch.isEmpty
            ? null
            : _formDepartmentSearch,
        pageParams: _formDepartmentsPage.nextPageQueryParams,
      );
      final page =
          result.departments ??
          UtilsPaginatedList<WorkshiftDepartmentModel>.initial();
      _formDepartmentsPage = _formDepartmentsPage.appendPage(page);
    } catch (_) {
    } finally {
      _formDepartmentsLoadingMore = false;
      notifyListeners();
    }
  }

  // ── Search ────────────────────────────────────────────────────────────────

  Future<void> handleSearch(String query) async {
    _searchQuery = query.isEmpty ? null : query;
    await fetchWorkshifts();
  }

  Future<void> clearSearch() async {
    _searchQuery = null;
    await fetchWorkshifts();
  }

  // ── Pagination ────────────────────────────────────────────────────────────

  Future<void> goToFirstPage() async {
    if (_currentPage == 1) return;
    await fetchWorkshifts(page: 1);
  }

  Future<void> goToPreviousPage() async {
    if (!canGoPrevious) return;
    await fetchWorkshifts(page: _currentPage! - 1);
  }

  Future<void> goToNextPage() async {
    if (!canGoNext) return;
    await fetchWorkshifts(page: _currentPage! + 1);
  }

  Future<void> goToLastPage() async {
    if (_currentPage == _totalPages) return;
    await fetchWorkshifts(page: _totalPages);
  }

  Future<void> jumpToPage(int page) async {
    if (_totalPages == null || page < 1 || page > (_totalPages ?? 1)) return;
    await fetchWorkshifts(page: page);
  }

  Future<void> changePageSize(int pageSize) async {
    if (_pageSize == pageSize) return;
    _pageSize = pageSize;
    notifyListeners();
    await fetchWorkshifts(page: 1);
  }

  // ── List CRUD ─────────────────────────────────────────────────────────────

  Future<void> fetchWorkshifts({int? page}) async {
    final restoredPage = _takeRestoredPage();
    if (page == null && restoredPage != null && restoredPage != 1) {
      await fetchWorkshifts(page: restoredPage);
      // The data may have shrunk since the page was left.
      if (_listStatus == DataUiStatus.error) await fetchWorkshifts(page: 1);
      return;
    }
    if (_listStatus == DataUiStatus.loading) return;
    _listStatus = DataUiStatus.loading;
    _listError = null;
    notifyListeners();

    try {
      final response = await _repository.fetchWorkshifts(
        companyId: _selectedCompanyId,
        locationId: _selectedLocationId,
        departmentId: _selectedDepartmentId,
        search: _searchQuery,
        page: page,
        pageSize: _pageSize,
      );
      _workshifts = response.results;
      _currentPage = response.currentPage;
      _totalPages = response.totalPages;
      _listStatus = response.results.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _listStatus = DataUiStatus.error;
      _listError = e.message ?? 'Failed to load workshifts';
      notifyListeners();
    } catch (_) {
      _listStatus = DataUiStatus.error;
      _listError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<bool> createWorkshift(Map<String, dynamic> data) async {
    bool success = false;
    try {
      await _repository.createWorkshift(data);
      CustomToast.showToast(
        'Workshift created successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to create workshift',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    if (success) await fetchWorkshifts();
    return success;
  }

  Future<bool> updateWorkshift(int id, Map<String, dynamic> data) async {
    bool success = false;
    try {
      await _repository.updateWorkshift(id, data);
      CustomToast.showToast(
        'Workshift updated successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to update workshift',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    if (success) await fetchWorkshifts();
    return success;
  }

  Future<bool> deleteWorkshift(int id) async {
    bool success = false;
    try {
      final message = await _repository.deleteWorkshift(id);
      CustomToast.showToast(
        message ?? 'Workshift deleted successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to delete workshift',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    if (success) await fetchWorkshifts();
    return success;
  }

  Future<WorkshiftDetailModel> fetchWorkshiftDetail(int id) =>
      _repository.fetchWorkshiftDetail(id);

  // ── History ───────────────────────────────────────────────────────────────

  Future<void> fetchHistoryById({required int id, bool force = false}) async {
    if (!force &&
        (_historyByIdStatus == DataUiStatus.loading ||
            (_historyByIdStatus == DataUiStatus.loaded &&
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
      _historyByIdError =
          'Network error. Please check your connection and try again.';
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
      'location': _selectedLocationId,
      'department': _selectedDepartmentId,
      'search': _searchQuery,
    };
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _selectedCompanyId = state['company'] as int?;
    _selectedLocationId = state['location'] as int?;
    _selectedDepartmentId = state['department'] as int?;
    _searchQuery = state['search'] as String?;
    _restoredPage = state['page'] as int?;
    notifyListeners();
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  void resetDataAndState() {
    _restoredPage = null;
    _utilsStatus = DataUiStatus.initial;
    _listStatus = DataUiStatus.initial;
    _historyByIdStatus = DataUiStatus.initial;
    _utilsError = null;
    _listError = null;
    _historyByIdError = null;

    _companies = const [];
    _selectedCompanyId = null;

    _filterLocationsPage = UtilsPaginatedList.initial();
    _filterLocationsLoadingMore = false;
    _filterLocationSearch = '';
    _selectedLocationId = null;

    _filterDepartmentsPage = UtilsPaginatedList.initial();
    _filterDepartmentsLoadingMore = false;
    _filterDepartmentSearch = '';
    _selectedDepartmentId = null;

    _formLocationsPage = UtilsPaginatedList.initial();
    _formLocationsLoading = false;
    _formLocationsLoadingMore = false;
    _formLocationSearch = '';

    _formDepartmentsPage = UtilsPaginatedList.initial();
    _formDepartmentsLoading = false;
    _formDepartmentsLoadingMore = false;
    _formDepartmentSearch = '';

    _workshifts = const [];
    _searchQuery = null;
    _currentPage = null;
    _totalPages = null;

    _historyById = null;
    _lastHistoryByIdId = null;

    _hasViewPermission = false;
    _hasCreatePermission = false;
    _hasUpdatePermission = false;
    _hasDeletePermission = false;
    _hasAuditViewPermission = false;
    _hasAuditViewModelPermission = false;

    notifyListeners();
  }
}
