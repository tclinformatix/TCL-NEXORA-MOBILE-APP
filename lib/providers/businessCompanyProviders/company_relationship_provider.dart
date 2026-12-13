import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/businessCompany/company_relationship_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/businessCompanyRepositories/company_relationship_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/pagination_utils.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import '../../routes/navigation_restorable.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// Which tab of the list screen is showing, for the selected company.
enum CompanyRelationshipViewMode {
  /// Inter-Company Relationships: the paginated relationship cards.
  table,

  /// Corporate Hierarchy & Network: the company's hierarchy on a canvas
  /// (holders above, held companies below, sister concerns beside).
  hierarchy,
}

/// The company relationship list: scoped to one company (a relationship counts
/// when the company is either end of it), with search, a relationship type
/// filter, a validity filter, pagination, create and per-record history, plus
/// the hierarchy view of the same company. Editing and deleting live on the
/// details page ([CompanyRelationshipDetailsProvider]).
class CompanyRelationshipProvider extends SafeChangeNotifier
    implements NavigationRestorable {
  final CompanyRelationshipRepository _repository;

  CompanyRelationshipProvider({
    required CompanyRelationshipRepository repository,
  }) : _repository = repository;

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
          PermissionCheckRequest(PermissionFeature.companyRelationship, action),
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
  DataUiStatus _hierarchyStatus = DataUiStatus.initial;
  DataUiStatus _historyByIdStatus = DataUiStatus.initial;

  String? _utilsError;
  String? _listError;
  String? _hierarchyError;
  String? _historyByIdError;

  DataUiStatus get utilsStatus => _utilsStatus;
  DataUiStatus get listStatus => _listStatus;
  DataUiStatus get hierarchyStatus => _hierarchyStatus;
  DataUiStatus get historyByIdStatus => _historyByIdStatus;

  String? get utilsError => _utilsError;
  String? get listError => _listError;
  String? get hierarchyError => _hierarchyError;
  String? get historyByIdError => _historyByIdError;

  // ── Company scope and filters ─────────────────────────────────────────────

  List<CompanyRelationshipCompany> _companies = const [];
  List<CompanyRelationshipChoice> _relationshipTypes = const [];
  int? _selectedCompanyId;
  String? _selectedType;
  bool? _selectedIsActive;
  String? _searchQuery;

  List<CompanyRelationshipCompany> get companies => _companies;
  List<CompanyRelationshipChoice> get relationshipTypes => _relationshipTypes;
  int? get selectedCompanyId => _selectedCompanyId;

  /// The company the list is scoped to (shown as the app bar's subtitle).
  CompanyRelationshipCompany? get selectedCompany =>
      _companies.where((c) => c.id == _selectedCompanyId).firstOrNull;
  String? get selectedType => _selectedType;

  /// `true` keeps relationships still in force, `false` those that have ended,
  /// `null` both.
  bool? get selectedIsActive => _selectedIsActive;

  /// What narrows the list beyond its company; the company is the scope, not a
  /// filter, so it is not counted.
  bool get hasActiveFilters =>
      _selectedType != null ||
      _selectedIsActive != null ||
      _searchQuery != null;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount =>
      (_selectedType != null ? 1 : 0) + (_selectedIsActive != null ? 1 : 0);

  // ── View mode ─────────────────────────────────────────────────────────────

  CompanyRelationshipViewMode _viewMode = CompanyRelationshipViewMode.table;

  CompanyRelationshipViewMode get viewMode => _viewMode;

  /// The list and the hierarchy are fetched for whichever tab is showing; the
  /// other is marked stale and fetched when its tab is opened (the screen tells
  /// the provider through [setViewMode]).
  bool _listStale = false;
  bool _hierarchyStale = false;

  Future<void> setViewMode(CompanyRelationshipViewMode mode) async {
    if (mode == _viewMode) return;
    _viewMode = mode;
    notifyListeners();
    if (_selectedCompanyId == null) return;
    if (mode == CompanyRelationshipViewMode.table) {
      if (_listStale) await fetchRelationships(page: _currentPage);
    } else {
      if (_hierarchyStale || _hierarchyStatus == DataUiStatus.initial) {
        await fetchHierarchy();
      }
    }
  }

  /// Fetches whichever view is showing and marks the other one out of date.
  Future<void> _refreshActiveView({int? page = 1}) {
    if (_viewMode == CompanyRelationshipViewMode.hierarchy) {
      _listStale = true;
      return fetchHierarchy();
    }
    _hierarchyStale = true;
    return fetchRelationships(page: page);
  }

  // ── Utils ─────────────────────────────────────────────────────────────────

  /// The companies and relationship types. The list is scoped to a company, so
  /// the first one is selected when none is yet; the screen then fetches the
  /// list. A failure here leaves the list unscoped, which is its error state.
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
      _relationshipTypes = utils.relationshipTypes;
      if (_selectedCompanyId == null ||
          !_companies.any((c) => c.id == _selectedCompanyId)) {
        _selectedCompanyId = _companies.firstOrNull?.id;
      }
      if (_selectedType != null &&
          !_relationshipTypes.any((t) => t.value == _selectedType)) {
        _selectedType = null;
      }
      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = e.message ?? 'Failed to load company relationship filters';
      notifyListeners();
    } catch (_) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = _networkError;
      notifyListeners();
    }
  }

  Future<void> selectCompany(int? id) async {
    if (id == null || id == _selectedCompanyId) return;
    // A hierarchy can name a company the user has no access to.
    if (!_companies.any((c) => c.id == id)) return;
    _selectedCompanyId = id;
    clearHistoryById();
    notifyListeners();
    await _refreshActiveView();
  }

  Future<void> selectRelationshipType(String? value) async {
    final next = (value == null || value.isEmpty) ? null : value;
    if (next == _selectedType) return;
    _selectedType = next;
    notifyListeners();
    await fetchRelationships(page: 1);
  }

  Future<void> selectIsActive(bool? value) async {
    if (value == _selectedIsActive) return;
    _selectedIsActive = value;
    notifyListeners();
    await fetchRelationships(page: 1);
  }

  /// Clears the type, the validity filter and the search; the company stays.
  Future<void> resetFilters() async {
    _selectedType = null;
    _selectedIsActive = null;
    _searchQuery = null;
    clearHistoryById();
    notifyListeners();
    await fetchRelationships(page: 1);
  }

  // ── Search ────────────────────────────────────────────────────────────────

  Future<void> handleSearch(String query) async {
    final next = query.isEmpty ? null : query;
    if (next == _searchQuery) return;
    _searchQuery = next;
    await fetchRelationships(page: 1);
  }

  Future<void> clearSearch() => handleSearch('');

  // ── List data ─────────────────────────────────────────────────────────────

  List<CompanyRelationshipListItem> _relationships = const [];
  int? _currentPage;
  int? _totalPages;
  int _pageSize = PaginationUtils.defaultPageSize;

  /// Bumped per list request (and on reset): only the latest one may land, so
  /// a slow answer to an earlier company or filter can never overwrite a newer
  /// one.
  int _listToken = 0;

  List<CompanyRelationshipListItem> get relationships => _relationships;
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
    await fetchRelationships(page: 1);
  }

  Future<void> goToPreviousPage() async {
    if (!canGoPrevious) return;
    await fetchRelationships(page: _currentPage! - 1);
  }

  Future<void> goToNextPage() async {
    if (!canGoNext) return;
    await fetchRelationships(page: _currentPage! + 1);
  }

  Future<void> goToLastPage() async {
    if (_currentPage == _totalPages) return;
    await fetchRelationships(page: _totalPages);
  }

  Future<void> jumpToPage(int page) async {
    if (_totalPages == null || page < 1 || page > (_totalPages ?? 1)) return;
    await fetchRelationships(page: page);
  }

  Future<void> changePageSize(int pageSize) async {
    if (_pageSize == pageSize) return;
    _pageSize = pageSize;
    notifyListeners();
    await fetchRelationships(page: 1);
  }

  /// Fetches a page for the selected company. Without one (the user has no
  /// company, or utils failed) there is nothing to ask for.
  Future<void> fetchRelationships({int? page}) async {
    final restoredPage = _takeRestoredPage();
    if (page == null && restoredPage != null && restoredPage != 1) {
      await fetchRelationships(page: restoredPage);
      // The data may have shrunk since the page was left.
      if (_listStatus == DataUiStatus.error) await fetchRelationships(page: 1);
      return;
    }
    final companyId = _selectedCompanyId;
    if (companyId == null) return;

    final token = ++_listToken;
    _listStale = false;
    _listStatus = DataUiStatus.loading;
    _listError = null;
    notifyListeners();

    try {
      final response = await _repository.fetchRelationships(
        companyId: companyId,
        relationshipType: _selectedType,
        isActive: _selectedIsActive,
        search: _searchQuery,
        page: page,
        pageSize: _pageSize,
      );
      if (token != _listToken) return;
      _relationships = response.results;
      _currentPage = response.currentPage;
      _totalPages = response.totalPages;
      _listStatus = response.results.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      if (token != _listToken) return;
      _listStatus = DataUiStatus.error;
      _listError = e.message ?? 'Failed to load company relationships';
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
  /// it (the backend answers 404 for a page past the end). The hierarchy may
  /// have changed too, so it is refetched when it is the view showing and
  /// otherwise on the next switch to it.
  Future<void> refreshList({bool afterDelete = false}) {
    final page = _currentPage ?? 1;
    final emptiesPage = afterDelete && _relationships.length == 1 && page > 1;
    _hierarchyStale = true;
    if (_viewMode == CompanyRelationshipViewMode.hierarchy) {
      _listStale = true;
      return fetchHierarchy();
    }
    return fetchRelationships(page: emptiesPage ? page - 1 : page);
  }

  // ── Hierarchy ─────────────────────────────────────────────────────────────

  CompanyHierarchy? _hierarchy;
  int _hierarchyToken = 0;

  /// The hierarchy of [selectedCompanyId], once fetched.
  CompanyHierarchy? get hierarchy => _hierarchy;

  Future<void> fetchHierarchy() async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;

    final token = ++_hierarchyToken;
    _hierarchyStale = false;
    _hierarchyStatus = DataUiStatus.loading;
    _hierarchyError = null;
    notifyListeners();

    try {
      final result = await _repository.fetchHierarchy(companyId);
      if (token != _hierarchyToken) return;
      _hierarchy = result;
      _hierarchyStatus = DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      if (token != _hierarchyToken) return;
      _hierarchy = null;
      _hierarchyStatus = DataUiStatus.error;
      _hierarchyError = e.message ?? 'Failed to load the corporate hierarchy';
      notifyListeners();
    } catch (_) {
      if (token != _hierarchyToken) return;
      _hierarchy = null;
      _hierarchyStatus = DataUiStatus.error;
      _hierarchyError = _networkError;
      notifyListeners();
    }
  }

  // ── Create ────────────────────────────────────────────────────────────────

  /// The new relationship is the newest record, so the list goes back to its
  /// first page to show it. A relationship belongs to both its companies; when
  /// the list's company is neither, the list moves to the `from` company so the
  /// new row is there to be seen.
  Future<bool> createRelationship(CompanyRelationshipFormData data) async {
    bool success = false;
    try {
      await _repository.createRelationship(data);
      CustomToast.showToast(
        'Company relationship created successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to create company relationship',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    if (success) {
      final selected = _selectedCompanyId;
      if (selected != data.fromCompanyId &&
          selected != data.toCompanyId &&
          _companies.any((c) => c.id == data.fromCompanyId)) {
        _selectedCompanyId = data.fromCompanyId;
        notifyListeners();
      }
      await _refreshActiveView();
    }
    return success;
  }

  // ── History ───────────────────────────────────────────────────────────────

  AuditHistoryByIdResponse<CompanyRelationshipHistoryByIdData>? _historyById;
  int? _lastHistoryByIdId;

  AuditHistoryByIdResponse<CompanyRelationshipHistoryByIdData>?
  get historyById => _historyById;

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
      'company': _selectedCompanyId,
      'type': _selectedType,
      'isActive': _selectedIsActive,
      'search': _searchQuery,
    };
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _selectedCompanyId = state['company'] as int?;
    _selectedType = state['type'] as String?;
    _selectedIsActive = state['isActive'] as bool?;
    _searchQuery = state['search'] as String?;
    _restoredPage = state['page'] as int?;
    notifyListeners();
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  void resetDataAndState() {
    _restoredPage = null;
    _listToken++;
    _hierarchyToken++;

    _permissionStatus = DataUiStatus.initial;
    _utilsStatus = DataUiStatus.initial;
    _listStatus = DataUiStatus.initial;
    _hierarchyStatus = DataUiStatus.initial;
    _historyByIdStatus = DataUiStatus.initial;
    _utilsError = null;
    _listError = null;
    _hierarchyError = null;
    _historyByIdError = null;

    _companies = const [];
    _relationshipTypes = const [];
    _selectedCompanyId = null;
    _selectedType = null;
    _selectedIsActive = null;
    _searchQuery = null;
    _viewMode = CompanyRelationshipViewMode.table;
    _listStale = false;
    _hierarchyStale = false;

    _relationships = const [];
    _currentPage = null;
    _totalPages = null;
    _hierarchy = null;

    _historyById = null;
    _lastHistoryByIdId = null;

    _hasViewPermission = false;
    _hasCreatePermission = false;
    _hasAuditViewPermission = false;
    _hasAuditViewModelPermission = false;

    notifyListeners();
  }
}
