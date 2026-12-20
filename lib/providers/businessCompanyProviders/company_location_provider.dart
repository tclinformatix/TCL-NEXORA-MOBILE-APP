import 'package:dio/dio.dart' show CancelToken;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/businessCompany/company_location_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/businessCompanyRepositories/company_location_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/geo_data.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import '../../routes/navigation_restorable.dart';
import '../common/paged_list.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// The company location list: scoped to one company, with search, a location
/// type filter, paging, create and per-record history. Editing and deleting
/// live on the details page ([CompanyLocationDetailsProvider]).
class CompanyLocationProvider extends SafeChangeNotifier
    implements NavigationRestorable {
  final CompanyLocationRepository _repository;
  final GeoData _geo;

  CompanyLocationProvider({
    required CompanyLocationRepository repository,
    GeoData? geo,
  }) : _repository = repository,
       _geo = geo ?? GeoData.instance;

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
          PermissionCheckRequest(PermissionFeature.companyLocation, action),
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
  DataUiStatus _historyByIdStatus = DataUiStatus.initial;

  String? _utilsError;
  String? _historyByIdError;

  DataUiStatus get utilsStatus => _utilsStatus;
  DataUiStatus get listStatus => list.status;
  DataUiStatus get historyByIdStatus => _historyByIdStatus;

  String? get utilsError => _utilsError;
  String? get listError => list.error;
  String? get historyByIdError => _historyByIdError;

  // ── Company scope and filters ─────────────────────────────────────────────

  List<CompanyLocationCompany> _companies = const [];
  List<CompanyLocationChoice> _locationTypes = const [];
  int? _selectedCompanyId;
  String? _selectedLocationType;
  String? _searchQuery;

  List<CompanyLocationCompany> get companies => _companies;
  List<CompanyLocationChoice> get locationTypes => _locationTypes;
  int? get selectedCompanyId => _selectedCompanyId;

  /// The company the list is scoped to (shown as the app bar's subtitle).
  CompanyLocationCompany? get selectedCompany =>
      _companies.where((c) => c.id == _selectedCompanyId).firstOrNull;
  String? get selectedLocationType => _selectedLocationType;

  /// What the list is scoped to; the company is the scope, not a filter, so it
  /// is not counted in [hasActiveFilters].
  bool get hasActiveFilters =>
      _selectedLocationType != null || _searchQuery != null;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount => (_selectedLocationType != null ? 1 : 0);

  // ── Utils ─────────────────────────────────────────────────────────────────

  /// The companies and location types. The list needs a company, so the first
  /// one is selected when none is yet; the screen then fetches the list. A
  /// failure here leaves the list unscoped, which is its error state.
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
      final utils = await _repository.fetchUtils();
      _companies = utils.companies;
      _locationTypes = utils.locationTypes;
      if (_selectedCompanyId == null ||
          !_companies.any((c) => c.id == _selectedCompanyId)) {
        _selectedCompanyId = _companies.firstOrNull?.id;
      }
      if (_selectedLocationType != null &&
          !_locationTypes.any((t) => t.value == _selectedLocationType)) {
        _selectedLocationType = null;
      }
      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = e.message ?? 'Failed to load company location filters';
      notifyListeners();
    } catch (_) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = _networkError;
      notifyListeners();
    }
  }

  Future<void> selectCompany(int? id) async {
    if (id == null || id == _selectedCompanyId) return;
    _selectedCompanyId = id;
    clearHistoryById();
    notifyListeners();
    await fetchLocations();
  }

  Future<void> selectLocationType(String? value) async {
    final next = (value == null || value.isEmpty) ? null : value;
    if (next == _selectedLocationType) return;
    _selectedLocationType = next;
    notifyListeners();
    await fetchLocations();
  }

  /// Clears the location type and the search; the company stays.
  Future<void> resetFilters() async {
    _selectedLocationType = null;
    _searchQuery = null;
    clearHistoryById();
    notifyListeners();
    await fetchLocations();
  }

  // ── Search ────────────────────────────────────────────────────────────────

  Future<void> handleSearch(String query) async {
    final next = query.isEmpty ? null : query;
    if (next == _searchQuery) return;
    _searchQuery = next;
    await fetchLocations();
  }

  Future<void> clearSearch() => handleSearch('');

  // ── Display helpers ───────────────────────────────────────────────────────

  /// Loads the offline country list so the cards can show a country's name
  /// instead of its code. Best effort: until it lands (or if it never does)
  /// the code is shown.
  Future<void> loadCountries() async {
    if (_geo.isLoaded) return;
    try {
      await _geo.countries();
      notifyListeners();
    } catch (_) {
      // The cards keep showing the stored ISO code.
    }
  }

  /// The country's display name (its code until the list has loaded).
  String countryName(String code) => _geo.countryName(code);

  /// The country / city source, handed to the form so it reads the same one.
  GeoData get geo => _geo;

  // ── List data ─────────────────────────────────────────────────────────────

  late final list = PagedList<CompanyLocationListItem>(
    fetch: _fetchPage,
    idOf: (item) => item.id,
    notify: notifyListeners,
    failure: 'Failed to load company locations',
  );

  List<CompanyLocationListItem> get locations => list.items;

  /// Reads the list from the start, with the filters in force. [silent] keeps
  /// the rows and the place on screen: for after a change to one of them.
  Future<void> fetchLocations({bool silent = false}) async {
    if (_selectedCompanyId == null) return;
    await list.refresh(silent: silent);
  }

  Future<PageResult<CompanyLocationListItem>> _fetchPage(
    int page,
    int pageSize,
    CancelToken cancel,
  ) async {
    final response = await _repository.fetchLocations(
      companyId: _selectedCompanyId!,
      locationType: _selectedLocationType,
      search: _searchQuery,
      page: page,
      pageSize: pageSize,
      cancelToken: cancel,
    );
    return (
      items: response.results,
      count: response.count,
      totalPages: response.totalPages,
    );
  }

  /// Reads the loaded rows again and keeps the place on screen. The details
  /// provider shares no state with this one, so its screen calls this after a
  /// change there.
  Future<void> refreshList() {
    return fetchLocations(silent: true);
  }

  // ── Create ────────────────────────────────────────────────────────────────

  /// The new location is the newest record, so the list goes back to its first
  /// page to show it (when it belongs to the company the list shows).
  Future<bool> createLocation(CompanyLocationFormData data) async {
    bool success = false;
    try {
      await _repository.createLocation(data);
      CustomToast.showToast(
        'Company location created successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to create company location',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    if (success) await fetchLocations();
    return success;
  }

  // ── History ───────────────────────────────────────────────────────────────

  AuditHistoryByIdResponse<CompanyLocationHistoryByIdData>? _historyById;
  int? _lastHistoryByIdId;

  AuditHistoryByIdResponse<CompanyLocationHistoryByIdData>? get historyById =>
      _historyById;

  Future<void> fetchHistoryById({required int id, bool force = false}) async {
    if (!force &&
        (_historyByIdStatus == DataUiStatus.loading ||
            ((_historyByIdStatus == DataUiStatus.loaded ||
                    _historyByIdStatus == DataUiStatus.empty) &&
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
      _historyByIdError = _networkError;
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

  @override
  Map<String, Object?>? captureNavigationState() {
    return {
      'company': _selectedCompanyId,
      'locationType': _selectedLocationType,
      'search': _searchQuery,
    };
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _selectedCompanyId = state['company'] as int?;
    _selectedLocationType = state['locationType'] as String?;
    _searchQuery = state['search'] as String?;
    notifyListeners();
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  void resetDataAndState() {
    _permissionStatus = DataUiStatus.initial;
    _utilsStatus = DataUiStatus.initial;
    _historyByIdStatus = DataUiStatus.initial;
    _utilsError = null;
    _historyByIdError = null;

    _companies = const [];
    _locationTypes = const [];
    _selectedCompanyId = null;
    _selectedLocationType = null;
    _searchQuery = null;

    list.reset();

    _historyById = null;
    _lastHistoryByIdId = null;

    _hasViewPermission = false;
    _hasCreatePermission = false;
    _hasAuditViewPermission = false;
    _hasAuditViewModelPermission = false;

    notifyListeners();
  }
}
