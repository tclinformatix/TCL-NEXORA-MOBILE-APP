import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/businessCompany/company_group_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/businessCompanyRepositories/company_group_repository.dart';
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

/// The company group list: search, pagination, create, delete and per-record
/// history. Editing lives on the details page ([CompanyGroupDetailsProvider]).
class CompanyGroupProvider extends SafeChangeNotifier
    implements NavigationRestorable {
  final CompanyGroupRepository _repository;
  final GeoData _geo;

  CompanyGroupProvider({
    required CompanyGroupRepository repository,
    GeoData? geo,
  }) : _repository = repository,
       _geo = geo ?? GeoData.instance;

  static const String _networkError =
      'Network error. Please check your connection and try again.';

  // ── Permissions ───────────────────────────────────────────────────────────

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  bool _hasViewPermission = false;
  bool _hasCreatePermission = false;
  bool _hasDeletePermission = false;
  bool _hasAuditViewPermission = false;
  bool _hasAuditViewModelPermission = false;

  /// `loading` until the (forced) permission check has answered, so the screen
  /// shows a spinner instead of flashing the no-permission view.
  DataUiStatus get permissionStatus => _permissionStatus;
  bool get hasViewPermission => _hasViewPermission;
  bool get hasCreatePermission => _hasCreatePermission;
  bool get hasDeletePermission => _hasDeletePermission;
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
          PermissionAction.delete,
          PermissionAction.auditView,
          PermissionAction.auditViewModel,
        ])
          PermissionCheckRequest(PermissionFeature.companyGroup, action),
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
    _permissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  // ── Statuses / errors ─────────────────────────────────────────────────────

  DataUiStatus _listStatus = DataUiStatus.initial;
  DataUiStatus _historyByIdStatus = DataUiStatus.initial;

  String? _listError;
  String? _historyByIdError;

  DataUiStatus get listStatus => _listStatus;
  DataUiStatus get historyByIdStatus => _historyByIdStatus;

  String? get listError => _listError;
  String? get historyByIdError => _historyByIdError;

  // ── Search ────────────────────────────────────────────────────────────────

  String? _searchQuery;

  /// There are no filters (and no utils endpoint): search is the only way to
  /// narrow the list.
  bool get hasActiveFilters => _searchQuery != null;

  Future<void> handleSearch(String query) async {
    final next = query.isEmpty ? null : query;
    if (next == _searchQuery) return;
    _searchQuery = next;
    await fetchCompanyGroups();
  }

  Future<void> clearSearch() => handleSearch('');

  // ── Countries (for the cards' "City, Country") ────────────────────────────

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

  List<CompanyGroupModel> _companyGroups = const [];
  int? _currentPage;
  int? _totalPages;
  int _pageSize = PaginationUtils.defaultPageSize;

  /// Bumped per list request (and on reset): only the latest one may land, so
  /// a slow answer to an earlier search can never overwrite a newer one.
  int _listToken = 0;

  List<CompanyGroupModel> get companyGroups => _companyGroups;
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
    await fetchCompanyGroups(page: 1);
  }

  Future<void> goToPreviousPage() async {
    if (!canGoPrevious) return;
    await fetchCompanyGroups(page: _currentPage! - 1);
  }

  Future<void> goToNextPage() async {
    if (!canGoNext) return;
    await fetchCompanyGroups(page: _currentPage! + 1);
  }

  Future<void> goToLastPage() async {
    if (_currentPage == _totalPages) return;
    await fetchCompanyGroups(page: _totalPages);
  }

  Future<void> jumpToPage(int page) async {
    if (_totalPages == null || page < 1 || page > (_totalPages ?? 1)) return;
    await fetchCompanyGroups(page: page);
  }

  Future<void> changePageSize(int pageSize) async {
    if (_pageSize == pageSize) return;
    _pageSize = pageSize;
    notifyListeners();
    await fetchCompanyGroups(page: 1);
  }

  Future<void> fetchCompanyGroups({int? page}) async {
    final restoredPage = _takeRestoredPage();
    if (page == null && restoredPage != null && restoredPage != 1) {
      await fetchCompanyGroups(page: restoredPage);
      // The data may have shrunk since the page was left.
      if (_listStatus == DataUiStatus.error) await fetchCompanyGroups(page: 1);
      return;
    }
    final token = ++_listToken;
    _listStatus = DataUiStatus.loading;
    _listError = null;
    notifyListeners();

    try {
      final response = await _repository.fetchCompanyGroups(
        search: _searchQuery,
        page: page,
        pageSize: _pageSize,
      );
      if (token != _listToken) return;
      _companyGroups = response.results;
      _currentPage = response.currentPage;
      _totalPages = response.totalPages;
      _listStatus = response.results.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      if (token != _listToken) return;
      _listStatus = DataUiStatus.error;
      _listError = e.message ?? 'Failed to load company groups';
      notifyListeners();
    } catch (_) {
      if (token != _listToken) return;
      _listStatus = DataUiStatus.error;
      _listError = _networkError;
      notifyListeners();
    }
  }

  /// Re-fetches the current page. The details provider shares no state with
  /// this one, so its screen calls this after an edit or a delete;
  /// [afterDelete] steps back a page when the deleted row was the only one on
  /// it (the backend answers 404 for a page past the end).
  Future<void> refreshList({bool afterDelete = false}) {
    final page = _currentPage ?? 1;
    final emptiesPage = afterDelete && _companyGroups.length == 1 && page > 1;
    return fetchCompanyGroups(page: emptiesPage ? page - 1 : page);
  }

  // ── Create / delete ───────────────────────────────────────────────────────

  /// The new group is the newest record, so the list goes back to its first
  /// page to show it.
  Future<bool> createCompanyGroup(CompanyGroupFormData data) async {
    bool success = false;
    try {
      await _repository.createCompanyGroup(data);
      CustomToast.showToast(
        'Company group created successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to create company group',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    if (success) await fetchCompanyGroups(page: 1);
    return success;
  }

  Future<bool> deleteCompanyGroup(int id) async {
    bool success = false;
    try {
      await _repository.deleteCompanyGroup(id);
      CustomToast.showToast(
        'Company group deleted successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to delete company group',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    if (success) await refreshList(afterDelete: true);
    return success;
  }

  // ── History ───────────────────────────────────────────────────────────────

  AuditHistoryByIdResponse<CompanyGroupHistoryByIdData>? _historyById;
  int? _lastHistoryByIdId;

  AuditHistoryByIdResponse<CompanyGroupHistoryByIdData>? get historyById =>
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
    return {'page': _currentPage ?? _restoredPage, 'search': _searchQuery};
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _searchQuery = state['search'] as String?;
    _restoredPage = state['page'] as int?;
    notifyListeners();
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  void resetDataAndState() {
    _restoredPage = null;
    _listToken++;

    _permissionStatus = DataUiStatus.initial;
    _listStatus = DataUiStatus.initial;
    _historyByIdStatus = DataUiStatus.initial;
    _listError = null;
    _historyByIdError = null;

    _searchQuery = null;

    _companyGroups = const [];
    _currentPage = null;
    _totalPages = null;

    _historyById = null;
    _lastHistoryByIdId = null;

    _hasViewPermission = false;
    _hasCreatePermission = false;
    _hasDeletePermission = false;
    _hasAuditViewPermission = false;
    _hasAuditViewModelPermission = false;

    notifyListeners();
  }
}
