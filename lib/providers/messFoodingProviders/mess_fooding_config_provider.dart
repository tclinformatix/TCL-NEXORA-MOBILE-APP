import 'package:dio/dio.dart' show CancelToken;
import 'package:material_ui/material_ui.dart';

import '../../models/audit_history_models.dart';
import '../../models/messFooding/mess_fooding_common_models.dart';
import '../../models/messFooding/mess_fooding_config_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/messFoodingRepositories/mess_fooding_config_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import 'mess_fooding_history_mixin.dart';
import 'mess_fooding_messages.dart';
import 'mess_fooding_permissions_mixin.dart';
import '../../routes/navigation_restorable.dart';
import '../common/paged_list.dart';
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
  String? _utilsError;

  DataUiStatus get utilsStatus => _utilsStatus;
  DataUiStatus get listStatus => list.status;
  String? get utilsError => _utilsError;
  String? get listError => list.error;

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

  late final list = PagedList<MessFoodingConfigModel>(
    fetch: _fetchPage,
    idOf: (item) => item.id,
    notify: notifyListeners,
    failure: 'Failed to load mess fooding configs',
  );

  List<MessFoodingConfigModel> get configs => list.items;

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
      list.reset();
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

  // ── List ──────────────────────────────────────────────────────────────────

  /// Reads the list from the start, with the filters in force. [silent] keeps
  /// the rows and the place on screen: for after a change to one of them.
  Future<void> fetchConfigs({bool silent = false}) async {
    if (_selectedCompanyId == null) return;
    await list.refresh(silent: silent);
  }

  Future<PageResult<MessFoodingConfigModel>> _fetchPage(
    int page,
    int pageSize,
    CancelToken cancel,
  ) async {
    final response = await _repository.fetchConfigs(
      companyId: _selectedCompanyId!,
      locationId: _selectedLocationId,
      search: _searchQuery,
      page: page,
      pageSize: pageSize,
      cancelToken: cancel,
    );
    return (
      items: response.results,
      count: response.page.count,
      totalPages: response.page.totalPages,
    );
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
    if (success) await fetchConfigs();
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
      await fetchConfigs(silent: true);
    }
    return success;
  }

  // ── History ───────────────────────────────────────────────────────────────

  @override
  Future<AuditHistoryByIdResponse<MessFoodingHistoryByIdData>>
  requestHistoryById(int id) => _repository.fetchHistoryById(id);

  // ── Back navigation ───────────────────────────────────────────────────────

  @override
  Map<String, Object?>? captureNavigationState() {
    return {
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
    notifyListeners();
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  void resetDataAndState() {
    resetPermissions();
    clearHistoryById();

    _utilsStatus = DataUiStatus.initial;
    _utilsError = null;

    _companies = const [];
    _selectedCompanyId = null;
    _selectedLocationId = null;
    _searchQuery = null;
    _filterLocations.reset();

    list.reset();

    notifyListeners();
  }
}
