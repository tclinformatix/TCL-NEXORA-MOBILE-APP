import 'dart:async';

import '../../models/assetManagement/asset_record_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/assetManagementRepositories/asset_repository.dart';
import '../../routes/navigation_restorable.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../common/paged_list.dart';
import '../common/erp_feature_provider.dart';
import 'asset_options.dart';

/// The asset list and its filters.
class AssetListProvider extends ErpCompanyProvider
    implements NavigationRestorable {
  AssetListProvider(AssetRepository super.repository);

  @override
  AssetRepository get repository => super.repository as AssetRepository;

  static const feature = PermissionFeature.asset;

  @override
  String get utilsEndpoint => ApiEndpoints.assetUtils;

  @override
  List<PermissionCheckRequest> get permissionRequests => [
    for (final action in const [
      PermissionAction.view,
      PermissionAction.create,
      PermissionAction.delete,
      PermissionAction.auditView,
      PermissionAction.auditViewModel,
    ])
      PermissionCheckRequest(feature, action),
  ];

  bool get canView => can(feature, PermissionAction.view);
  bool get canCreate => can(feature, PermissionAction.create);
  bool get canDelete => can(feature, PermissionAction.delete);
  bool get canViewHistory => can(feature, PermissionAction.auditView);
  bool get canViewAllHistory => can(feature, PermissionAction.auditViewModel);

  late final options = AssetOptions(repository);

  @override
  void dispose() {
    list.reset();
    options.dispose();
    super.dispose();
  }

  @override
  Future<void> loadCompanyOptions() async {
    options
      ..companyId = companyId
      ..categoryId = filter(categoryFilter);
    // Only the filter drawer needs them, so the list does not wait.
    unawaited(options.load());
  }

  // ── Filters ───────────────────────────────────────────────────────────────

  /// The filters are keyed by the API's query parameters.
  static const categoryFilter = 'category_id';
  static const subCategoryFilter = 'sub_category_id';
  static const locationFilter = 'current_location_id';
  static const projectFilter = 'project_code';
  static const custodianFilter = 'custodian_employee_id';
  static const statusFilter = 'status';

  final Map<String, String> _filters = {};
  String? searchQuery;

  String? filter(String key) => _filters[key];
  int get activeFilterCount => _filters.length;
  bool get hasActiveFilters => _filters.isNotEmpty || searchQuery != null;

  Future<void> setFilter(String key, String? value) {
    if (value == null) {
      _filters.remove(key);
    } else {
      _filters[key] = value;
    }
    if (key == categoryFilter) {
      // A sub category belongs to one category.
      _filters.remove(subCategoryFilter);
      unawaited(options.useCategory(value));
    }
    return fetch();
  }

  Future<void> selectCompany(String? id) async {
    if (id == null || id == companyId) return;
    companyId = id;
    _filters.clear();
    unawaited(options.useCompany(id));
    await fetch();
  }

  Future<void> search(String query) async {
    final next = query.trim().isEmpty ? null : query.trim();
    if (next == searchQuery) return;
    searchQuery = next;
    await fetch();
  }

  Future<void> resetFilters() {
    _filters.clear();
    searchQuery = null;
    unawaited(options.useCategory(null));
    return fetch();
  }

  // ── List ──────────────────────────────────────────────────────────────────

  late final list = PagedList<AssetRow>(
    fetch: _fetchPage,
    idOf: (row) => row.id,
    notify: notifyListeners,
    failure: 'Failed to load assets',
  );

  DataUiStatus get listStatus => list.status;
  String? get listError => list.error;
  List<AssetRow> get rows => list.items;

  /// Reads the list from the start, with the filters in force. [silent] keeps
  /// the rows and the place on screen: for after a change to one of them.
  Future<void> fetch({bool silent = false}) async {
    if (companyId == null) return;
    await list.refresh(silent: silent);
  }

  Future<PageResult<AssetRow>> _fetchPage(
    int page,
    int pageSize,
    CancelToken cancel,
  ) async {
    final result = await repository.fetchAssets(
      companyId: companyId!,
      filters: Map.of(_filters),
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

  Future<bool> delete(String id) async {
    final deleted = await save(
      () => repository.deleteAsset(id),
      done: 'Asset deleted',
      failed: 'Failed to delete the asset',
    );
    if (deleted) await fetch(silent: true);
    return deleted;
  }

  // ── Back navigation ───────────────────────────────────────────────────────

  @override
  Map<String, Object?>? captureNavigationState() => {
    'company': companyId,
    'filters': Map<String, String>.of(_filters),
    'search': searchQuery,
  };

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    companyId = state['company'] as String?;
    _filters
      ..clear()
      ..addAll(state['filters'] as Map<String, String>? ?? const {});
    searchQuery = state['search'] as String?;
  }
}
