import 'package:dio/dio.dart' show CancelToken;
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
import '../common/paged_list.dart';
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
  DataUiStatus _historyStatus = DataUiStatus.initial;
  String? _utilsError;
  String? _historyError;

  DataUiStatus get utilsStatus => _utilsStatus;
  DataUiStatus get listStatus => list.status;
  DataUiStatus get historyStatus => _historyStatus;
  String? get utilsError => _utilsError;
  String? get listError => list.error;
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

  late final list = PagedList<CompanyHolidayListItemModel>(
    fetch: _fetchPage,
    idOf: (item) => item.id,
    notify: notifyListeners,
    failure: 'Failed to load company holidays',
  );
  String? _search;
  List<CompanyHolidayListItemModel> get holidays => list.items;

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
    await Future.wait([_loadLocations(), fetchHolidays()]);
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
      list.reset();
      notifyListeners();
      return;
    }
    await _loadCompanyData();
  }

  Future<void> selectLocation(int? id) async {
    if (id == _selectedLocationId) return;
    _selectedLocationId = id;
    notifyListeners();
    await fetchHolidays();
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
    await fetchHolidays();
  }

  /// Reads the list from the start, with the filters in force. [silent] keeps
  /// the rows and the place on screen: for after a change to one of them.
  Future<void> fetchHolidays({bool silent = false}) async {
    if (_selectedCompanyId == null) return;
    await list.refresh(silent: silent);
  }

  Future<PageResult<CompanyHolidayListItemModel>> _fetchPage(
    int page,
    int pageSize,
    CancelToken cancel,
  ) async {
    final response = await _repository.fetchCompanyHolidays(
      companyId: _selectedCompanyId!,
      locationId: _selectedLocationId,
      page: page,
      search: _search,
      pageSize: pageSize,
      cancelToken: cancel,
    );
    return (
      items: response.results,
      count: response.count,
      totalPages: response.totalPages,
    );
  }

  Future<bool> createHoliday(Map<String, dynamic> data) async {
    return _mutate(
      () => _repository.createCompanyHoliday(data),
      success: 'Company holiday created successfully',
      failure: 'Failed to create company holiday',
      keepPlace: false,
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
    bool keepPlace = true,
  }) async {
    try {
      await operation();
      CustomToast.showToast(success, type: ToastType.success);
      await fetchHolidays(silent: keepPlace);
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

  @override
  Map<String, Object?>? captureNavigationState() {
    return {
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
    notifyListeners();
  }

  void resetDataAndState() {
    _utilsStatus = DataUiStatus.initial;
    _historyStatus = DataUiStatus.initial;
    _utilsError = null;
    _historyError = null;
    _companies = const [];
    _selectedCompanyId = null;
    _selectedLocationId = null;
    _locations = UtilsPaginatedList.initial();
    _locationSearch = '';
    list.reset();
    _search = null;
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
