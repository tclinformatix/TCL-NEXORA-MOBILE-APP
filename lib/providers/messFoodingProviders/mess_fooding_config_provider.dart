import 'package:material_ui/material_ui.dart';

import '../../models/audit_history_models.dart';
import '../../models/messFooding/mess_fooding_common_models.dart';
import '../../models/messFooding/mess_fooding_config_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/messFoodingRepositories/mess_fooding_config_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/pagination_utils.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import 'mess_fooding_history_mixin.dart';
import 'mess_fooding_messages.dart';
import 'mess_fooding_permissions_mixin.dart';
import '../../routes/navigation_restorable.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// Mess Fooding Config: the company + location pairs a mess is set up for. A
/// paginated list filtered by company (always one) and location, with create,
/// delete and the audit history.
class MessFoodingConfigProvider extends SafeChangeNotifier
    with MessFoodingPermissionsMixin, MessFoodingHistoryMixin
    implements NavigationRestorable {
  final MessFoodingConfigRepository _repository;

  MessFoodingConfigProvider({required MessFoodingConfigRepository repository})
    : _repository = repository;

  // ── Permissions ───────────────────────────────────────────────────────────

  static const String _feature = PermissionFeature.messFoodingConfig;

  bool get hasViewPermission => hasPermission(_feature, PermissionAction.view);
  bool get hasCreatePermission =>
      hasPermission(_feature, PermissionAction.create);
  bool get hasDeletePermission =>
      hasPermission(_feature, PermissionAction.delete);
  bool get hasAuditViewPermission =>
      hasPermission(_feature, PermissionAction.auditView);
  bool get hasAuditViewModelPermission =>
      hasPermission(_feature, PermissionAction.auditViewModel);

  Future<void> checkActionPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) {
    return loadPermissions(
      context: context,
      requests: messFoodingStandardRequests(_feature),
      forceRefresh: forceRefresh,
    );
  }

  // ── Statuses / errors ─────────────────────────────────────────────────────

  DataUiStatus _utilsStatus = DataUiStatus.initial;
  DataUiStatus _listStatus = DataUiStatus.initial;
  String? _utilsError;
  String? _listError;

  DataUiStatus get utilsStatus => _utilsStatus;
  DataUiStatus get listStatus => _listStatus;
  String? get utilsError => _utilsError;
  String? get listError => _listError;

  // ── Filters ───────────────────────────────────────────────────────────────

  List<MessFoodingCompanyModel> _companies = const [];
  int? _selectedCompanyId;
  int? _selectedLocationId;
  String? _searchQuery;
  final PagedOptionList<MessFoodingLocationOption> _filterLocations =
      PagedOptionList<MessFoodingLocationOption>();

  List<MessFoodingCompanyModel> get filterCompanies => _companies;
  int? get selectedCompanyId => _selectedCompanyId;
  int? get selectedLocationId => _selectedLocationId;

  MessFoodingCompanyModel? get selectedCompany {
    final id = _selectedCompanyId;
    if (id == null) return null;
    for (final c in _companies) {
      if (c.id == id) return c;
    }
    return null;
  }

  List<MessFoodingLocationOption> get filterLocations => _filterLocations.items;
  bool get filterLocationsHasMore => _filterLocations.hasMore;
  bool get filterLocationsLoadingMore => _filterLocations.isLoadingMore;

  /// Whether the list is narrowed by anything but the company.
  bool get hasActiveFilters =>
      _selectedLocationId != null || _searchQuery != null;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount => (_selectedLocationId != null ? 1 : 0);

  // ── List data ─────────────────────────────────────────────────────────────

  List<MessFoodingConfigModel> _configs = const [];
  int? _currentPage;
  int? _totalPages;
  int _pageSize = PaginationUtils.defaultPageSize;

  /// Bumped per list request (and on reset): only the latest one may land, so
  /// a slow answer to an earlier filter can never overwrite a newer one.
  int _listToken = 0;

  List<MessFoodingConfigModel> get configs => _configs;
  int? get currentPage => _currentPage;
  int? get totalPages => _totalPages;
  int get pageSize => _pageSize;

  bool get canGoPrevious => _currentPage != null && _currentPage! > 1;
  bool get canGoNext =>
      _currentPage != null &&
      _totalPages != null &&
      _currentPage! < _totalPages!;

  // ── Utils / company selection ─────────────────────────────────────────────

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
      final utils = await _repository.fetchCompanies();
      _companies = utils.companies;

      if (_companies.isNotEmpty &&
          !_companies.any((c) => c.id == _selectedCompanyId)) {
        _selectedCompanyId = _companies.first.id;
      }

      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();

      if (_selectedCompanyId != null) {
        await Future.wait([_loadFilterLocations(), fetchConfigs()]);
      }
    } on ApiException catch (e) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = e.message ?? 'Failed to load companies';
      notifyListeners();
    } catch (_) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = messFoodingNetworkError;
      notifyListeners();
    }
  }

  Future<void> selectCompany(int? id) async {
    if (id == _selectedCompanyId) return;

    _selectedCompanyId = id;
    // A location belongs to one company, so the pick does not survive a change.
    _selectedLocationId = null;
    _filterLocations.reset();
    clearHistoryById();
    notifyListeners();

    if (id != null) {
      await Future.wait([_loadFilterLocations(), fetchConfigs()]);
    } else {
      _listToken++;
      _configs = const [];
      _listStatus = DataUiStatus.initial;
      notifyListeners();
    }
  }

  Future<void> selectLocation(int? id) async {
    if (id == _selectedLocationId) return;
    _selectedLocationId = id;
    notifyListeners();
    await fetchConfigs();
  }

  /// Clears every filter and the search, back to the first company.
  Future<void> resetFilters() async {
    _selectedLocationId = null;
    _searchQuery = null;
    _selectedCompanyId = _companies.firstOrNull?.id;
    _filterLocations.reset();
    clearHistoryById();
    notifyListeners();

    if (_selectedCompanyId != null) {
      await Future.wait([_loadFilterLocations(), fetchConfigs()]);
    }
  }

  // ── Filter locations (paged, server-searched) ─────────────────────────────

  Future<UtilsPaginatedList<MessFoodingLocationOption>?> _fetchLocations(
    String? search,
    Map<String, dynamic>? pageParams,
  ) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return null;
    try {
      final response = await _repository.fetchLocations(
        companyId: companyId,
        search: search,
        pageParams: pageParams,
      );
      return response.locations ??
          UtilsPaginatedList<MessFoodingLocationOption>.initial();
    } catch (_) {
      // A failed search / "Load More" leaves what is shown untouched.
      return null;
    }
  }

  Future<void> _loadFilterLocations() async {
    final page = await _fetchLocations(null, null);
    _filterLocations.setPage(page);
    notifyListeners();
  }

  Future<void> searchFilterLocations(String query) =>
      _filterLocations.search(query, _fetchLocations, notifyListeners);

  Future<void> loadMoreFilterLocations() =>
      _filterLocations.loadMore(_fetchLocations, notifyListeners);

  // ── Search ────────────────────────────────────────────────────────────────

  Future<void> handleSearch(String query) async {
    final next = query.isEmpty ? null : query;
    if (next == _searchQuery) return;
    _searchQuery = next;
    await fetchConfigs();
  }

  Future<void> clearSearch() => handleSearch('');

  // ── Pagination ────────────────────────────────────────────────────────────

  Future<void> goToFirstPage() async {
    if (_currentPage == 1) return;
    await fetchConfigs(page: 1);
  }

  Future<void> goToPreviousPage() async {
    if (!canGoPrevious) return;
    await fetchConfigs(page: _currentPage! - 1);
  }

  Future<void> goToNextPage() async {
    if (!canGoNext) return;
    await fetchConfigs(page: _currentPage! + 1);
  }

  Future<void> goToLastPage() async {
    if (_currentPage == _totalPages) return;
    await fetchConfigs(page: _totalPages);
  }

  Future<void> jumpToPage(int page) async {
    if (_totalPages == null || page < 1 || page > (_totalPages ?? 1)) return;
    await fetchConfigs(page: page);
  }

  Future<void> changePageSize(int pageSize) async {
    if (_pageSize == pageSize) return;
    _pageSize = pageSize;
    notifyListeners();
    await fetchConfigs(page: 1);
  }

  // ── List ──────────────────────────────────────────────────────────────────

  Future<void> fetchConfigs({int? page}) async {
    final restoredPage = _takeRestoredPage();
    if (page == null && restoredPage != null && restoredPage != 1) {
      await fetchConfigs(page: restoredPage);
      // The data may have shrunk since the page was left.
      if (_listStatus == DataUiStatus.error) await fetchConfigs(page: 1);
      return;
    }
    final companyId = _selectedCompanyId;
    if (companyId == null) return;

    final token = ++_listToken;
    _listStatus = DataUiStatus.loading;
    _listError = null;
    notifyListeners();

    try {
      final response = await _repository.fetchConfigs(
        companyId: companyId,
        locationId: _selectedLocationId,
        search: _searchQuery,
        page: page,
        pageSize: _pageSize,
      );
      if (token != _listToken) return;
      _configs = response.results;
      _currentPage = response.page.currentPage;
      _totalPages = response.page.totalPages;
      _listStatus = response.results.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      if (token != _listToken) return;
      _listStatus = DataUiStatus.error;
      _listError = e.message ?? 'Failed to load mess fooding configs';
      notifyListeners();
    } catch (_) {
      if (token != _listToken) return;
      _listStatus = DataUiStatus.error;
      _listError = messFoodingNetworkError;
      notifyListeners();
    }
  }

  // ── Create / delete ───────────────────────────────────────────────────────

  Future<bool> createConfig(Map<String, dynamic> data) async {
    bool success = false;
    try {
      await _repository.createConfig(data);
      CustomToast.showToast(
        'Mess fooding config created successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to create mess fooding config',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(messFoodingNetworkError, type: ToastType.error);
    }
    // The newest config sorts first.
    if (success) await fetchConfigs(page: 1);
    return success;
  }

  Future<bool> deleteConfig(int id) async {
    bool success = false;
    try {
      await _repository.deleteConfig(id);
      CustomToast.showToast(
        'Mess fooding config deleted successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to delete mess fooding config',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(messFoodingNetworkError, type: ToastType.error);
    }
    if (success) {
      // Deleting a page's only row would leave the current page past the end
      // (the backend answers 404 for it): step back one page.
      final page = _currentPage ?? 1;
      final emptiesPage = _configs.length == 1 && page > 1;
      await fetchConfigs(page: emptiesPage ? page - 1 : page);
    }
    return success;
  }

  // ── History ───────────────────────────────────────────────────────────────

  @override
  Future<AuditHistoryByIdResponse<MessFoodingHistoryByIdData>>
  requestHistoryById(int id) => _repository.fetchHistoryById(id);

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
      'search': _searchQuery,
    };
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _selectedCompanyId = state['company'] as int?;
    _selectedLocationId = state['location'] as int?;
    _searchQuery = state['search'] as String?;
    _restoredPage = state['page'] as int?;
    notifyListeners();
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  void resetDataAndState() {
    _restoredPage = null;
    _listToken++;
    resetPermissions();
    clearHistoryById();

    _utilsStatus = DataUiStatus.initial;
    _listStatus = DataUiStatus.initial;
    _utilsError = null;
    _listError = null;

    _companies = const [];
    _selectedCompanyId = null;
    _selectedLocationId = null;
    _searchQuery = null;
    _filterLocations.reset();

    _configs = const [];
    _currentPage = null;
    _totalPages = null;

    notifyListeners();
  }
}
