import '../../models/assetManagement/asset_setup_models.dart';
import '../../models/permission_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/assetManagementRepositories/asset_setup_repository.dart';
import '../../routes/navigation_restorable.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import '../common/paged_list.dart';
import '../common/erp_feature_provider.dart';
import '../../models/common/erp_utils_models.dart';

/// The category list or the sub category list, as [kind] says.
class AssetClassListProvider extends ErpCompanyProvider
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

  final categoryOptions = PagedOptionList<ErpOption>();
  String? categoryId;

  Future<UtilsPaginatedList<ErpOption>?> fetchCategoryOptions(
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
        parse: ErpOption.fromJson,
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
    await fetch();
  }

  Future<void> selectCategory(String? id) {
    categoryId = id;
    return fetch();
  }

  Future<void> search(String query) async {
    final next = query.trim().isEmpty ? null : query.trim();
    if (next == searchQuery) return;
    searchQuery = next;
    await fetch();
  }

  Future<void> resetFilters() {
    categoryId = null;
    searchQuery = null;
    return fetch();
  }

  // ── List ──────────────────────────────────────────────────────────────────

  late final list = PagedList<AssetClassRow>(
    fetch: _fetchPage,
    idOf: (row) => row.id,
    notify: notifyListeners,
    failure: 'Failed to load ${kind.plural.toLowerCase()}',
  );

  DataUiStatus get listStatus => list.status;
  String? get listError => list.error;
  List<AssetClassRow> get rows => list.items;

  /// Reads the list from the start, with the filters in force. [silent] keeps
  /// the rows and the place on screen: for after a change to one of them.
  Future<void> fetch({bool silent = false}) async {
    if (companyId == null) return;
    await list.refresh(silent: silent);
  }

  Future<PageResult<AssetClassRow>> _fetchPage(
    int page,
    int pageSize,
    CancelToken cancel,
  ) async {
    final result = await repository.fetchClasses(
      kind,
      companyId: companyId!,
      categoryId: categoryId,
      search: searchQuery,
      page: page,
      pageSize: pageSize,
      cancelToken: cancel,
    );
    return (
      items: result.results,
      count: result.count,
      totalPages: result.totalPages,
    );
  }

  @override
  void dispose() {
    list.reset();
    super.dispose();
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
    if (saved) await fetch(silent: true);
    return saved;
  }

  Future<bool> update(String id, Map<String, dynamic> data) async {
    final saved = await save(
      () => repository.updateClass(kind, id, data),
      done: '${kind.label} updated',
      failed: 'Failed to update the ${kind.label.toLowerCase()}',
    );
    if (saved) await fetch(silent: true);
    return saved;
  }

  Future<bool> delete(String id) async {
    final deleted = await save(
      () => repository.deleteClass(kind, id),
      done: '${kind.label} deleted',
      failed: 'Failed to delete the ${kind.label.toLowerCase()}',
    );
    if (deleted) await fetch(silent: true);
    return deleted;
  }

  // ── Back navigation ───────────────────────────────────────────────────────

  @override
  Map<String, Object?>? captureNavigationState() => {
    'company': companyId,
    'category': categoryId,
    'search': searchQuery,
  };

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    companyId = state['company'] as String?;
    categoryId = state['category'] as String?;
    searchQuery = state['search'] as String?;
  }
}
