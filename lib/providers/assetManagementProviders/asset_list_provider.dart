import 'dart:async';

import '../../models/assetManagement/asset_record_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/assetManagementRepositories/asset_repository.dart';
import '../../routes/navigation_restorable.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/common_primitives.dart';
import '../../utils/pagination_utils.dart';
import '../../utils/permission_registry.dart';
import 'asset_pickers.dart';
import 'asset_setup_provider.dart';

/// The asset list and its filters.
class AssetListProvider extends AssetCompanyProvider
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
    return fetch(page: 1);
  }

  Future<void> selectCompany(String? id) async {
    if (id == null || id == companyId) return;
    companyId = id;
    _filters.clear();
    unawaited(options.useCompany(id));
    await fetch(page: 1);
  }

  Future<void> search(String query) async {
    final next = query.trim().isEmpty ? null : query.trim();
    if (next == searchQuery) return;
    searchQuery = next;
    await fetch(page: 1);
  }

  Future<void> resetFilters() {
    _filters.clear();
    searchQuery = null;
    unawaited(options.useCategory(null));
    return fetch(page: 1);
  }

  // ── List ──────────────────────────────────────────────────────────────────

  DataUiStatus listStatus = DataUiStatus.initial;
  String? listError;
  List<AssetRow> rows = const [];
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
      final result = await repository.fetchAssets(
        companyId: company,
        filters: Map.of(_filters),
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
      listError = assetErrorText(e, 'Failed to load assets');
    }
    notifyListeners();
  }

  Future<bool> delete(String id) async {
    final deleted = await save(
      () => repository.deleteAsset(id),
      done: 'Asset deleted',
      failed: 'Failed to delete the asset',
    );
    if (deleted) await fetch();
    return deleted;
  }

  // ── Back navigation ───────────────────────────────────────────────────────

  @override
  Map<String, Object?>? captureNavigationState() => {
    'company': companyId,
    'filters': Map<String, String>.of(_filters),
    'search': searchQuery,
    'page': currentPage,
  };

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    companyId = state['company'] as String?;
    _filters
      ..clear()
      ..addAll(state['filters'] as Map<String, String>? ?? const {});
    searchQuery = state['search'] as String?;
    _restoredPage = state['page'] as int?;
  }
}
