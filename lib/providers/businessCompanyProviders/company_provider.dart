import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/businessCompany/company_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/businessCompanyRepositories/company_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/geo_data.dart';
import '../../utils/pagination_utils.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import '../../routes/navigation_restorable.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// The company list: search, two filters (company type, status), pagination,
/// create and per-record history. Editing lives on the details page
/// ([CompanyDetailsProvider]); there is no delete (the API has none).
class CompanyProvider extends SafeChangeNotifier implements NavigationRestorable {
  final CompanyRepository _repository;
  final GeoData _geo;

  CompanyProvider({required CompanyRepository repository, GeoData? geo})
    : _repository = repository,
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
          PermissionCheckRequest(PermissionFeature.company, action),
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

  // ── Filters ───────────────────────────────────────────────────────────────

  List<CompanyChoice> _companyTypes = const [];
  List<CompanyChoice> _statuses = const [];
  String? _selectedCompanyType;
  String? _selectedStatus;
  String? _searchQuery;

  List<CompanyChoice> get companyTypes => _companyTypes;
  List<CompanyChoice> get statuses => _statuses;
  String? get selectedCompanyType => _selectedCompanyType;
  String? get selectedStatus => _selectedStatus;

  bool get hasActiveFilters =>
      _selectedCompanyType != null ||
      _selectedStatus != null ||
      _searchQuery != null;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount =>
      (_selectedCompanyType != null ? 1 : 0) +
      (_selectedStatus != null ? 1 : 0);

  // ── Utils ─────────────────────────────────────────────────────────────────

  /// The company types and statuses, for the two filters. The list does not
  /// wait for them (nothing in it is scoped by a utils value), so a failure
  /// here costs the filter drawer, not the list. (The create / edit form loads
  /// its own options, groups and industries included.)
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
      final utils = await _repository.fetchUtils(staticData: true);
      _companyTypes = utils.companyTypes;
      _statuses = utils.statuses;
      if (_selectedCompanyType != null &&
          !_companyTypes.any((t) => t.value == _selectedCompanyType)) {
        _selectedCompanyType = null;
      }
      if (_selectedStatus != null &&
          !_statuses.any((s) => s.value == _selectedStatus)) {
        _selectedStatus = null;
      }
      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = e.message ?? 'Failed to load company filters';
      notifyListeners();
    } catch (_) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = _networkError;
      notifyListeners();
    }
  }

  Future<void> selectCompanyType(String? value) async {
    final next = (value == null || value.isEmpty) ? null : value;
    if (next == _selectedCompanyType) return;
    _selectedCompanyType = next;
    notifyListeners();
    await fetchCompanies(page: 1);
  }

  Future<void> selectStatus(String? value) async {
    final next = (value == null || value.isEmpty) ? null : value;
    if (next == _selectedStatus) return;
    _selectedStatus = next;
    notifyListeners();
    await fetchCompanies(page: 1);
  }

  /// Clears both filters and the search.
  Future<void> resetFilters() async {
    _selectedCompanyType = null;
    _selectedStatus = null;
    _searchQuery = null;
    clearHistoryById();
    notifyListeners();
    await fetchCompanies(page: 1);
  }

  // ── Search ────────────────────────────────────────────────────────────────

  Future<void> handleSearch(String query) async {
    final next = query.isEmpty ? null : query;
    if (next == _searchQuery) return;
    _searchQuery = next;
    await fetchCompanies(page: 1);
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

  List<CompanyModel> _companies = const [];
  int? _currentPage;
  int? _totalPages;
  int _pageSize = PaginationUtils.defaultPageSize;

  /// Bumped per list request (and on reset): only the latest one may land, so
  /// a slow answer to an earlier filter can never overwrite a newer one.
  int _listToken = 0;

  List<CompanyModel> get companies => _companies;
  int? get currentPage => _currentPage;
  int? get totalPages => _totalPages;
  int get pageSize => _pageSize;

  bool get canGoPrevious => _currentPage != null && _currentPage! > 1;
  bool get canGoNext =>
      _currentPage != null &&
      _totalPages != null &&
      _currentPage! < _totalPages!;

  Future<void> goToFirstPage() async {
    if (_currentPage == 1) return;
    await fetchCompanies(page: 1);
  }

  Future<void> goToPreviousPage() async {
    if (!canGoPrevious) return;
    await fetchCompanies(page: _currentPage! - 1);
  }

  Future<void> goToNextPage() async {
    if (!canGoNext) return;
    await fetchCompanies(page: _currentPage! + 1);
  }

  Future<void> goToLastPage() async {
    if (_currentPage == _totalPages) return;
    await fetchCompanies(page: _totalPages);
  }

  Future<void> jumpToPage(int page) async {
    if (_totalPages == null || page < 1 || page > (_totalPages ?? 1)) return;
    await fetchCompanies(page: page);
  }

  Future<void> changePageSize(int pageSize) async {
    if (_pageSize == pageSize) return;
    _pageSize = pageSize;
    notifyListeners();
    await fetchCompanies(page: 1);
  }

  Future<void> fetchCompanies({int? page}) async {
    final restoredPage = _takeRestoredPage();
    if (page == null && restoredPage != null && restoredPage != 1) {
      await fetchCompanies(page: restoredPage);
      // The data may have shrunk since the page was left.
      if (_listStatus == DataUiStatus.error) await fetchCompanies(page: 1);
      return;
    }
    final token = ++_listToken;
    _listStatus = DataUiStatus.loading;
    _listError = null;
    notifyListeners();

    try {
      final response = await _repository.fetchCompanies(
        companyType: _selectedCompanyType,
        status: _selectedStatus,
        search: _searchQuery,
        page: page,
        pageSize: _pageSize,
      );
      if (token != _listToken) return;
      _companies = response.results;
      _currentPage = response.currentPage;
      _totalPages = response.totalPages;
      _listStatus = response.results.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      if (token != _listToken) return;
      _listStatus = DataUiStatus.error;
      _listError = e.message ?? 'Failed to load companies';
      notifyListeners();
    } catch (_) {
      if (token != _listToken) return;
      _listStatus = DataUiStatus.error;
      _listError = _networkError;
      notifyListeners();
    }
  }

  /// Re-fetches the current page. The details provider shares no state with
  /// this one, so its screen calls this after an edit.
  Future<void> refreshList() => fetchCompanies(page: _currentPage ?? 1);

  // ── Create ────────────────────────────────────────────────────────────────

  /// The new company is the newest record, so the list goes back to its first
  /// page to show it (unless a filter hides it, which the user set).
  Future<bool> createCompany(CompanyFormData data) async {
    bool success = false;
    try {
      await _repository.createCompany(data);
      CustomToast.showToast(
        'Company created successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to create company',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    if (success) await fetchCompanies(page: 1);
    return success;
  }

  // ── History ───────────────────────────────────────────────────────────────

  AuditHistoryByIdResponse<CompanyHistoryByIdData>? _historyById;
  int? _lastHistoryByIdId;

  AuditHistoryByIdResponse<CompanyHistoryByIdData>? get historyById =>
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
      'companyType': _selectedCompanyType,
      'status': _selectedStatus,
      'search': _searchQuery,
    };
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _selectedCompanyType = state['companyType'] as String?;
    _selectedStatus = state['status'] as String?;
    _searchQuery = state['search'] as String?;
    _restoredPage = state['page'] as int?;
    notifyListeners();
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  void resetDataAndState() {
    _restoredPage = null;
    _listToken++;

    _permissionStatus = DataUiStatus.initial;
    _utilsStatus = DataUiStatus.initial;
    _listStatus = DataUiStatus.initial;
    _historyByIdStatus = DataUiStatus.initial;
    _utilsError = null;
    _listError = null;
    _historyByIdError = null;

    _companyTypes = const [];
    _statuses = const [];
    _selectedCompanyType = null;
    _selectedStatus = null;
    _searchQuery = null;

    _companies = const [];
    _currentPage = null;
    _totalPages = null;

    _historyById = null;
    _lastHistoryByIdId = null;

    _hasViewPermission = false;
    _hasCreatePermission = false;
    _hasAuditViewPermission = false;
    _hasAuditViewModelPermission = false;

    notifyListeners();
  }
}
