import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/attendance/holiday_models.dart';
import '../../models/audit_history_models.dart';
import '../../models/permission_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/attendanceRepositories/holiday_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import '../../routes/navigation_restorable.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

class CompanyHolidayProvider extends SafeChangeNotifier
    implements NavigationRestorable {
  final HolidayRepository _repository;

  CompanyHolidayProvider({required HolidayRepository repository})
    : _repository = repository;

  bool _hasViewPermission = false;
  bool _hasCreatePermission = false;
  bool _hasUpdatePermission = false;
  bool _hasDeletePermission = false;
  bool _hasAuditViewPermission = false;
  bool _hasAuditViewModelPermission = false;
  DataUiStatus _actionPermissionStatus = DataUiStatus.initial;

  bool get hasViewPermission => _hasViewPermission;
  bool get hasCreatePermission => _hasCreatePermission;
  bool get hasUpdatePermission => _hasUpdatePermission;
  bool get hasDeletePermission => _hasDeletePermission;
  bool get hasAuditViewPermission => _hasAuditViewPermission;
  bool get hasAuditViewModelPermission => _hasAuditViewModelPermission;
  DataUiStatus get actionPermissionStatus => _actionPermissionStatus;

  Future<void> checkActionPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _actionPermissionStatus = DataUiStatus.loading;
    notifyListeners();
    final permissionProvider = context.read<PermissionsProvider>();
    final results = await permissionProvider.bulkCheckPermissions(
      requests: [
        PermissionCheckRequest(
          PermissionFeature.companyHoliday,
          PermissionAction.view,
        ),
        for (final action in const [
          PermissionAction.create,
          PermissionAction.update,
          PermissionAction.delete,
        ])
          PermissionCheckRequest(PermissionFeature.company, action),
        PermissionCheckRequest(
          PermissionFeature.companyHoliday,
          PermissionAction.auditView,
        ),
        PermissionCheckRequest(
          PermissionFeature.companyHoliday,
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
        case PermissionAction.create:
          _hasCreatePermission = result.allowed;
        case PermissionAction.update:
          _hasUpdatePermission = result.allowed;
        case PermissionAction.delete:
          _hasDeletePermission = result.allowed;
        case PermissionAction.auditView:
          _hasAuditViewPermission = result.allowed;
        case PermissionAction.auditViewModel:
          _hasAuditViewModelPermission = result.allowed;
      }
    }
    _actionPermissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  DataUiStatus _utilsStatus = DataUiStatus.initial;
  DataUiStatus _listStatus = DataUiStatus.initial;
  DataUiStatus _historyStatus = DataUiStatus.initial;
  String? _utilsError;
  String? _listError;
  String? _historyError;

  DataUiStatus get utilsStatus => _utilsStatus;
  DataUiStatus get listStatus => _listStatus;
  DataUiStatus get historyStatus => _historyStatus;
  String? get utilsError => _utilsError;
  String? get listError => _listError;
  String? get historyError => _historyError;

  List<HolidayCompanyModel> _companies = const [];
  int? _selectedCompanyId;
  int? _selectedLocationId;
  UtilsPaginatedList<HolidayLocationModel> _locations =
      UtilsPaginatedList.initial();
  bool _locationsLoadingMore = false;
  String _locationSearch = '';

  List<HolidayCompanyModel> get companies => _companies;
  int? get selectedCompanyId => _selectedCompanyId;
  int? get selectedLocationId => _selectedLocationId;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount => (_selectedLocationId != null ? 1 : 0);
  List<HolidayLocationModel> get locations => _locations.results;
  bool get locationsHasMore => _locations.hasMore;
  bool get locationsLoadingMore => _locationsLoadingMore;
  HolidayCompanyModel? get selectedCompany =>
      _companies.where((item) => item.id == _selectedCompanyId).firstOrNull;

  List<CompanyHolidayListItemModel> _holidays = const [];
  String? _search;
  int? _currentPage;
  int? _totalPages;
  int _pageSize = 20;
  List<CompanyHolidayListItemModel> get holidays => _holidays;
  int? get currentPage => _currentPage;
  int? get totalPages => _totalPages;
  int get pageSize => _pageSize;
  bool get canGoPrevious => (_currentPage ?? 1) > 1;
  bool get canGoNext =>
      _currentPage != null &&
      _totalPages != null &&
      _currentPage! < _totalPages!;

  AuditHistoryByIdResponse<CompanyHolidayHistoryData>? _history;
  AuditHistoryByIdResponse<CompanyHolidayHistoryData>? get history => _history;

  UtilsPaginatedList<HolidayLocationModel> _formLocations =
      UtilsPaginatedList.initial();
  bool _formLocationsLoading = false;
  bool _formLocationsLoadingMore = false;
  String _formLocationSearch = '';
  List<HolidayLocationModel> get formLocations => _formLocations.results;
  bool get formLocationsLoading => _formLocationsLoading;
  bool get formLocationsLoadingMore => _formLocationsLoadingMore;
  bool get formLocationsHasMore => _formLocations.hasMore;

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
      final result = await _repository.fetchCompanyHolidayUtils(
        staticData: true,
      );
      _companies = result.companies;
      _selectedCompanyId ??= _companies.firstOrNull?.id;
      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();
      if (_selectedCompanyId != null) await _loadCompanyData();
    } on ApiException catch (error) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = error.message ?? 'Failed to load holiday filters';
      notifyListeners();
    } catch (_) {
      _utilsStatus = DataUiStatus.error;
      _utilsError =
          'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> _loadCompanyData() async {
    _selectedLocationId = null;
    _locationSearch = '';
    _locations = UtilsPaginatedList.initial();
    await Future.wait([_loadLocations(), fetchHolidays(force: true)]);
  }

  Future<void> _loadLocations() async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    try {
      final result = await _repository.fetchCompanyHolidayUtils(
        companyId: companyId,
        location: true,
        locationSearch: _locationSearch.isEmpty ? null : _locationSearch,
      );
      _locations = result.locations ?? UtilsPaginatedList.initial();
    } catch (_) {
      _locations = UtilsPaginatedList.initial();
    } finally {
      notifyListeners();
    }
  }

  Future<void> selectCompany(int? id) async {
    if (id == _selectedCompanyId) return;
    _selectedCompanyId = id;
    notifyListeners();
    if (id == null) {
      _locations = UtilsPaginatedList.initial();
      _holidays = const [];
      _listStatus = DataUiStatus.initial;
      notifyListeners();
      return;
    }
    await _loadCompanyData();
  }

  Future<void> selectLocation(int? id) async {
    if (id == _selectedLocationId) return;
    _selectedLocationId = id;
    notifyListeners();
    await fetchHolidays(force: true);
  }

  Future<void> searchLocations(String query) async {
    _locationSearch = query;
    await _loadLocations();
  }

  Future<void> loadMoreLocations() async {
    final companyId = _selectedCompanyId;
    if (companyId == null || _locationsLoadingMore || !_locations.hasMore) {
      return;
    }
    _locationsLoadingMore = true;
    notifyListeners();
    try {
      final result = await _repository.fetchCompanyHolidayUtils(
        companyId: companyId,
        location: true,
        locationSearch: _locationSearch.isEmpty ? null : _locationSearch,
        locationPageParams: _locations.nextPageQueryParams,
      );
      _locations = _locations.appendPage(
        result.locations ?? UtilsPaginatedList.initial(),
      );
    } catch (_) {
      // Keep the already-loaded options when an incremental page fails.
    } finally {
      _locationsLoadingMore = false;
      notifyListeners();
    }
  }

  Future<void> resetFilters() async {
    _search = null;
    _selectedCompanyId = _companies.firstOrNull?.id;
    await _loadCompanyData();
  }

  Future<void> handleSearch(String query) async {
    _search = query.trim().isEmpty ? null : query.trim();
    await fetchHolidays(force: true);
  }

  Future<void> fetchHolidays({int? page, bool force = false}) async {
    final restoredPage = _takeRestoredPage();
    if (page == null && restoredPage != null && restoredPage != 1) {
      await fetchHolidays(force: force, page: restoredPage);
      // The data may have shrunk since the page was left.
      if (_listStatus == DataUiStatus.error) {
        await fetchHolidays(force: force, page: 1);
      }
      return;
    }
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    if (!force && _listStatus == DataUiStatus.loading) return;
    _listStatus = DataUiStatus.loading;
    _listError = null;
    notifyListeners();
    try {
      final response = await _repository.fetchCompanyHolidays(
        companyId: companyId,
        locationId: _selectedLocationId,
        page: page,
        search: _search,
        pageSize: _pageSize,
      );
      _holidays = response.results;
      _currentPage = response.currentPage;
      _totalPages = response.totalPages;
      _listStatus = _holidays.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (error) {
      _listStatus = DataUiStatus.error;
      _listError = error.message ?? 'Failed to load company holidays';
      notifyListeners();
    } catch (_) {
      _listStatus = DataUiStatus.error;
      _listError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> goToFirstPage() => fetchHolidays(page: 1, force: true);
  Future<void> goToPreviousPage() =>
      fetchHolidays(page: (_currentPage ?? 2) - 1, force: true);
  Future<void> goToNextPage() =>
      fetchHolidays(page: (_currentPage ?? 0) + 1, force: true);
  Future<void> goToLastPage() => fetchHolidays(page: _totalPages, force: true);
  Future<void> jumpToPage(int page) => fetchHolidays(page: page, force: true);

  Future<void> changePageSize(int pageSize) async {
    if (_pageSize == pageSize) return;
    _pageSize = pageSize;
    notifyListeners();
    await fetchHolidays(page: 1, force: true);
  }

  Future<bool> createHoliday(Map<String, dynamic> data) async {
    return _mutate(
      () => _repository.createCompanyHoliday(data),
      success: 'Company holiday created successfully',
      failure: 'Failed to create company holiday',
    );
  }

  Future<CompanyHolidayDetailModel?> fetchDetailsForEdit(int id) async {
    try {
      return await _repository.fetchCompanyHolidayDetails(id);
    } on ApiException catch (error) {
      CustomToast.showToast(
        error.message ?? 'Failed to load company holiday details',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    return null;
  }

  Future<bool> updateHoliday(int id, Map<String, dynamic> data) async {
    return _mutate(
      () => _repository.updateCompanyHoliday(id, data),
      success: 'Company holiday updated successfully',
      failure: 'Failed to update company holiday',
    );
  }

  Future<bool> deleteHoliday(int id) async {
    return _mutate(
      () => _repository.deleteCompanyHoliday(id),
      success: 'Company holiday deleted successfully',
      failure: 'Failed to delete company holiday',
    );
  }

  Future<bool> _mutate(
    Future<Object?> Function() operation, {
    required String success,
    required String failure,
  }) async {
    try {
      await operation();
      CustomToast.showToast(success, type: ToastType.success);
      await fetchHolidays(force: true);
      return true;
    } on ApiException catch (error) {
      CustomToast.showToast(error.message ?? failure, type: ToastType.error);
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    return false;
  }

  Future<void> fetchHistory(int id, {bool force = false}) async {
    if (!force && _historyStatus == DataUiStatus.loading) return;
    _historyStatus = DataUiStatus.loading;
    _historyError = null;
    notifyListeners();
    try {
      _history = await _repository.fetchCompanyHolidayHistory(id);
      _historyStatus = _history!.history.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (error) {
      _historyStatus = DataUiStatus.error;
      _historyError = error.message ?? 'Failed to load holiday history';
    } catch (_) {
      _historyStatus = DataUiStatus.error;
      _historyError =
          'Network error. Please check your connection and try again.';
    }
    notifyListeners();
  }

  Future<void> loadFormLocations({required int companyId}) async {
    _formLocationsLoading = true;
    _formLocationSearch = '';
    _formLocations = UtilsPaginatedList.initial();
    notifyListeners();
    try {
      final result = await _repository.fetchCompanyHolidayUtils(
        companyId: companyId,
        location: true,
      );
      _formLocations = result.locations ?? UtilsPaginatedList.initial();
    } catch (_) {
      _formLocations = UtilsPaginatedList.initial();
    } finally {
      _formLocationsLoading = false;
      notifyListeners();
    }
  }

  Future<void> searchFormLocations(int companyId, String query) async {
    _formLocationSearch = query;
    _formLocationsLoading = true;
    notifyListeners();
    try {
      final result = await _repository.fetchCompanyHolidayUtils(
        companyId: companyId,
        location: true,
        locationSearch: query.isEmpty ? null : query,
      );
      _formLocations = result.locations ?? UtilsPaginatedList.initial();
    } catch (_) {
      _formLocations = UtilsPaginatedList.initial();
    } finally {
      _formLocationsLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadMoreFormLocations(int companyId) async {
    if (_formLocationsLoadingMore || !_formLocations.hasMore) return;
    _formLocationsLoadingMore = true;
    notifyListeners();
    try {
      final result = await _repository.fetchCompanyHolidayUtils(
        companyId: companyId,
        location: true,
        locationSearch: _formLocationSearch.isEmpty
            ? null
            : _formLocationSearch,
        locationPageParams: _formLocations.nextPageQueryParams,
      );
      _formLocations = _formLocations.appendPage(
        result.locations ?? UtilsPaginatedList.initial(),
      );
    } catch (_) {
      // Keep the already-loaded options when an incremental page fails.
    } finally {
      _formLocationsLoadingMore = false;
      notifyListeners();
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
      'location': _selectedLocationId,
      'search': _search,
    };
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _selectedCompanyId = state['company'] as int?;
    _selectedLocationId = state['location'] as int?;
    _search = state['search'] as String?;
    _restoredPage = state['page'] as int?;
    notifyListeners();
  }

  void resetDataAndState() {
    _restoredPage = null;
    _utilsStatus = DataUiStatus.initial;
    _listStatus = DataUiStatus.initial;
    _historyStatus = DataUiStatus.initial;
    _utilsError = null;
    _listError = null;
    _historyError = null;
    _companies = const [];
    _selectedCompanyId = null;
    _selectedLocationId = null;
    _locations = UtilsPaginatedList.initial();
    _locationSearch = '';
    _holidays = const [];
    _search = null;
    _currentPage = null;
    _totalPages = null;
    _history = null;
    _formLocations = UtilsPaginatedList.initial();
    _hasViewPermission = false;
    _hasCreatePermission = false;
    _hasUpdatePermission = false;
    _hasDeletePermission = false;
    _hasAuditViewPermission = false;
    _hasAuditViewModelPermission = false;
    _actionPermissionStatus = DataUiStatus.initial;
    notifyListeners();
  }
}
