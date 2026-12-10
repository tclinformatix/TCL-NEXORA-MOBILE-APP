import '../../models/assetManagement/asset_setup_models.dart';
import '../../models/permission_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/assetManagementRepositories/asset_setup_repository.dart';
import '../../routes/navigation_restorable.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/common_primitives.dart';
import '../../utils/pagination_utils.dart';
import '../../utils/permission_registry.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import 'asset_setup_provider.dart';

/// The category list or the sub category list, as [kind] says.
class AssetClassListProvider extends AssetCompanyProvider
    implements NavigationRestorable {
  final AssetClassKind kind;

  AssetClassListProvider({
    required AssetSetupRepository repository,
    required this.kind,
  }) : super(repository);

  @override
  AssetSetupRepository get repository =>
      super.repository as AssetSetupRepository;

  @override
  String get utilsEndpoint => kind.utilsEndpoint;

  @override
  List<PermissionCheckRequest> get permissionRequests => [
    for (final action in const [
      PermissionAction.view,
      PermissionAction.create,
      PermissionAction.update,
      PermissionAction.delete,
      PermissionAction.auditView,
      PermissionAction.auditViewModel,
    ])
      PermissionCheckRequest(kind.feature, action),
  ];

  bool get canView => can(kind.feature, PermissionAction.view);
  bool get canCreate => can(kind.feature, PermissionAction.create);
  bool get canUpdate => can(kind.feature, PermissionAction.update);
  bool get canDelete => can(kind.feature, PermissionAction.delete);
  bool get canViewHistory => can(kind.feature, PermissionAction.auditView);
  bool get canViewAllHistory =>
      can(kind.feature, PermissionAction.auditViewModel);

  // ── The category filter (sub categories only) ─────────────────────────────

  final categoryOptions = PagedOptionList<AssetOption>();
  String? categoryId;

  Future<UtilsPaginatedList<AssetOption>?> fetchCategoryOptions(
    String? search,
    Map<String, dynamic>? pageParams,
  ) async {
    final company = companyId;
    if (company == null) return null;
    try {
      return await repository.fetchUtilsPage(
        endpoint: ApiEndpoints.assetSubCategoryUtils,
        key: 'categories',
        companyId: company,
        parse: AssetOption.fromJson,
        searchText: (o) => o.label,
        search: search,
        pageParams: pageParams,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> searchCategories(String query) =>
      categoryOptions.search(query, fetchCategoryOptions, notifyListeners);

  Future<void> loadMoreCategories() =>
      categoryOptions.loadMore(fetchCategoryOptions, notifyListeners);

  @override
  Future<void> loadCompanyOptions() async {
    if (kind.isCategory) return;
    categoryOptions.setPage(await fetchCategoryOptions(null, null));
  }

  // ── Filters ───────────────────────────────────────────────────────────────

  String? searchQuery;

  bool get hasActiveFilters => categoryId != null || searchQuery != null;

  Future<void> selectCompany(String? id) async {
    if (id == null || id == companyId) return;
    companyId = id;
    categoryId = null;
    categoryOptions.reset();
    notifyListeners();
    await loadCompanyOptions();
    await fetch(page: 1);
  }

  Future<void> selectCategory(String? id) {
    categoryId = id;
    return fetch(page: 1);
  }

  Future<void> search(String query) async {
    final next = query.trim().isEmpty ? null : query.trim();
    if (next == searchQuery) return;
    searchQuery = next;
    await fetch(page: 1);
  }

  Future<void> resetFilters() {
    categoryId = null;
    searchQuery = null;
    return fetch(page: 1);
  }

  // ── List ──────────────────────────────────────────────────────────────────

  DataUiStatus listStatus = DataUiStatus.initial;
  String? listError;
  List<AssetClassRow> rows = const [];
  int currentPage = 1;
  int totalPages = 1;
  int pageSize = PaginationUtils.defaultPageSize;
  int? _restoredPage;

  /// Only the latest list request may land.
  int _token = 0;

  bool get canGoPrevious => currentPage > 1;
  bool get canGoNext => currentPage < totalPages;

  Future<void> jumpToPage(int page) async {
    if (page < 1 || page > totalPages) return;
    await fetch(page: page);
  }

  Future<void> changePageSize(int size) async {
    if (size == pageSize) return;
    pageSize = size;
    await fetch(page: 1);
  }

  Future<void> fetch({int? page}) async {
    final company = companyId;
    if (company == null) return;
    final restored = _restoredPage;
    _restoredPage = null;
    final wanted = page ?? restored ?? currentPage;
    final token = ++_token;
    listStatus = DataUiStatus.loading;
    listError = null;
    notifyListeners();

    try {
      final result = await repository.fetchClasses(
        kind,
        companyId: company,
        categoryId: categoryId,
        search: searchQuery,
        page: wanted,
        pageSize: pageSize,
      );
      if (token != _token) return;
      rows = result.results;
      currentPage = result.currentPage;
      totalPages = result.totalPages < 1 ? 1 : result.totalPages;
      listStatus = rows.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
    } catch (e) {
      if (token != _token) return;
      // The page asked for may no longer exist.
      if (wanted > 1) return fetch(page: 1);
      listStatus = DataUiStatus.error;
      listError = assetErrorText(
        e,
        'Failed to load ${kind.plural.toLowerCase()}',
      );
    }
    notifyListeners();
  }

  // ── Writes ────────────────────────────────────────────────────────────────

  Future<bool> create(Map<String, dynamic> data) async {
    final saved = await save(
      () => repository.createClass(kind, {
        // The two endpoints name the company differently.
        kind.isCategory ? 'company' : 'company_id': companyId,
        ...data,
      }),
      done: '${kind.label} created',
      failed: 'Failed to create the ${kind.label.toLowerCase()}',
    );
    if (saved) await fetch(page: 1);
    return saved;
  }

  Future<bool> update(String id, Map<String, dynamic> data) async {
    final saved = await save(
      () => repository.updateClass(kind, id, data),
      done: '${kind.label} updated',
      failed: 'Failed to update the ${kind.label.toLowerCase()}',
    );
    if (saved) await fetch();
    return saved;
  }

  Future<bool> delete(String id) async {
    final deleted = await save(
      () => repository.deleteClass(kind, id),
      done: '${kind.label} deleted',
      failed: 'Failed to delete the ${kind.label.toLowerCase()}',
    );
    if (deleted) await fetch();
    return deleted;
  }

  // ── Back navigation ───────────────────────────────────────────────────────

  @override
  Map<String, Object?>? captureNavigationState() => {
    'company': companyId,
    'category': categoryId,
    'search': searchQuery,
    'page': currentPage,
  };

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    companyId = state['company'] as String?;
    categoryId = state['category'] as String?;
    searchQuery = state['search'] as String?;
    _restoredPage = state['page'] as int?;
  }
}
