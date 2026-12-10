import '../../models/assetManagement/asset_setup_models.dart';
import '../../models/audit_history_models.dart';
import '../../models/requisitionManagement/requisition_utils_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import '../../utils/permission_registry.dart';

/// Categories and sub categories are listed, shown and edited the same way;
/// this is what differs between them.
enum AssetClassKind {
  category('Asset Category', 'Asset Categories'),
  subCategory('Asset Sub Category', 'Asset Sub Categories');

  final String label;
  final String plural;

  const AssetClassKind(this.label, this.plural);

  bool get isCategory => this == category;

  String get feature => isCategory
      ? PermissionFeature.assetCategory
      : PermissionFeature.assetSubCategory;

  String get utilsEndpoint => isCategory
      ? ApiEndpoints.assetCategoryUtils
      : ApiEndpoints.assetSubCategoryUtils;

  String get modelHistoryEndpoint => isCategory
      ? ApiEndpoints.assetCategoryHistory
      : ApiEndpoints.assetSubCategoryHistory;
}

/// One page of a list.
class AssetPage<T> {
  final List<T> results;
  final int currentPage;
  final int totalPages;

  const AssetPage({
    required this.results,
    this.currentPage = 1,
    this.totalPages = 1,
  });
}

class AssetSetupRepository {
  final ApiService _apiService;
  final BackendSource backend;

  AssetSetupRepository({
    required ApiService apiService,
    this.backend = BackendSource.erp,
  }) : _apiService = apiService;

  /// The decoded body of a 2xx response; anything else throws.
  dynamic _decode(dynamic response) {
    final decoded = _apiService.safeDecode(response.data);
    final status = response.statusCode as int?;
    if (status != null && status >= 200 && status < 300) return decoded;
    throw ApiException(
      statusCode: status,
      message: _apiService.extractMessage(decoded),
      details: decoded,
    );
  }

  static Map<String, dynamic> _map(dynamic value) =>
      value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

  Future<Map<String, dynamic>> _get(
    String endpoint, [
    Map<String, dynamic>? params,
  ]) async => _map(
    _decode(
      await _apiService.get(
        endpoint,
        queryParams: params,
        requiresAuth: true,
        backend: backend,
      ),
    ),
  );

  Future<void> _post(String endpoint, Map<String, dynamic> data) async {
    _decode(
      await _apiService.post(
        endpoint,
        data: data,
        requiresAuth: true,
        backend: backend,
      ),
    );
  }

  Future<void> _patch(String endpoint, Map<String, dynamic> data) async {
    _decode(
      await _apiService.patch(
        endpoint,
        data: data,
        requiresAuth: true,
        backend: backend,
      ),
    );
  }

  Future<void> _delete(String endpoint) async {
    _decode(
      await _apiService.delete(endpoint, requiresAuth: true, backend: backend),
    );
  }

  // ── Utils ─────────────────────────────────────────────────────────────────

  Future<AssetSetupStatic> fetchStatic(String utilsEndpoint) async =>
      AssetSetupStatic.fromJson(await _get(utilsEndpoint, {'static': 'true'}));

  /// One page of one utils list (`categories`, `sub_categories` or
  /// `employees`).
  Future<UtilsPaginatedList<T>> fetchUtilsPage<T>({
    required String endpoint,
    required String key,
    required String companyId,
    required T Function(Map<String, dynamic>) parse,
    required String Function(T) searchText,
    String? search,
    Map<String, dynamic>? pageParams,
    Map<String, dynamic> params = const {},
  }) async {
    final decoded = await _get(endpoint, {
      'company_id': companyId,
      ...params,
      key: 'true',
      '${key}_search': ?search,
      ...?pageParams,
    });
    final page = requisitionUtilsPage(decoded[key], parse);
    if (decoded[key] is! List || search == null) return page;

    // An ERP without the utils refactor ignores the search and sends the
    // whole list, so it is narrowed here.
    final needle = search.toLowerCase();
    final matches = page.results
        .where((item) => searchText(item).toLowerCase().contains(needle))
        .toList(growable: false);
    return UtilsPaginatedList<T>(
      count: matches.length,
      next: null,
      results: matches,
    );
  }

  // ── Categories and sub categories ─────────────────────────────────────────

  Future<AssetPage<AssetClassRow>> fetchClasses(
    AssetClassKind kind, {
    required String companyId,
    String? categoryId,
    String? search,
    int? page,
    int? pageSize,
  }) async {
    final decoded = await _get(
      kind.isCategory
          ? ApiEndpoints.assetCategoryFetch
          : ApiEndpoints.assetSubCategoryFetch,
      {
        'company_id': companyId,
        'category_id': ?categoryId,
        'search': ?search,
        'page': ?page,
        'page_size': ?pageSize,
      },
    );
    return AssetPage(
      results: UtilsPaginatedList.fromJson(
        decoded,
        AssetClassRow.fromJson,
      ).results,
      currentPage: decoded['current_page'] as int? ?? 1,
      totalPages: decoded['total_pages'] as int? ?? 1,
    );
  }

  Future<AssetClassDetail> fetchClass(AssetClassKind kind, String id) async =>
      AssetClassDetail.fromJson(
        await _get(
          kind.isCategory
              ? ApiEndpoints.assetCategoryFetchById(id)
              : ApiEndpoints.assetSubCategoryFetchById(id),
        ),
      );

  Future<void> createClass(
    AssetClassKind kind,
    Map<String, dynamic> data,
  ) async => _post(
    kind.isCategory
        ? ApiEndpoints.assetCategoryCreate
        : ApiEndpoints.assetSubCategoryCreate,
    data,
  );

  Future<void> updateClass(
    AssetClassKind kind,
    String id,
    Map<String, dynamic> data,
  ) async {
    _decode(
      await _apiService.put(
        kind.isCategory
            ? ApiEndpoints.assetCategoryUpdate(id)
            : ApiEndpoints.assetSubCategoryUpdate(id),
        data,
        requiresAuth: true,
        backend: backend,
      ),
    );
  }

  Future<void> deleteClass(AssetClassKind kind, String id) => _delete(
    kind.isCategory
        ? ApiEndpoints.assetCategoryDelete(id)
        : ApiEndpoints.assetSubCategoryDelete(id),
  );

  /// A page of a category's sub categories. The response is read as a utils
  /// page so that "Load More" can follow its `next`.
  Future<UtilsPaginatedList<AssetClassRow>> fetchSubCategoriesOf(
    String categoryId, {
    required String companyId,
    Map<String, dynamic>? pageParams,
  }) async => UtilsPaginatedList.fromJson(
    await _get(ApiEndpoints.assetCategorySubCategoryFetch(categoryId), {
      'company_id': companyId,
      ...?pageParams,
    }),
    AssetClassRow.fromJson,
  );

  Future<UtilsPaginatedList<AssetSummary>> fetchAssetsOf(
    AssetClassKind kind,
    String id, {
    required String companyId,
    Map<String, dynamic>? pageParams,
  }) async => UtilsPaginatedList.fromJson(
    await _get(
      kind.isCategory
          ? ApiEndpoints.assetCategoryAssetFetch(id)
          : ApiEndpoints.assetSubCategoryAssetFetch(id),
      {'company_id': companyId, ...?pageParams},
    ),
    AssetSummary.fromJson,
  );

  Future<AuditHistoryByIdResponse<Object>> fetchHistory(
    String endpoint,
  ) async => AuditHistoryByIdResponse<Object>.fromJson(
    json: await _get(endpoint),
    moduleDataParser: (json) => json,
  );

  // ── Field rules ───────────────────────────────────────────────────────────

  Future<void> createRule(
    AssetClassKind kind,
    String ownerId,
    Map<String, dynamic> data,
  ) => _post(
    kind.isCategory
        ? ApiEndpoints.setAssetCategoryFieldRequirement(ownerId)
        : ApiEndpoints.setAssetSubCategoryFieldRequirement(ownerId),
    data,
  );

  Future<void> updateRule(
    AssetClassKind kind,
    String ownerId,
    String ruleId,
    String level,
  ) => _patch(
    kind.isCategory
        ? ApiEndpoints.updateAssetCategoryFieldRequirement(ownerId, ruleId)
        : ApiEndpoints.updateAssetSubCategoryFieldRequirement(ownerId, ruleId),
    {'requirement': level},
  );

  Future<void> deleteRule(AssetClassKind kind, String ownerId, String ruleId) =>
      _delete(
        kind.isCategory
            ? ApiEndpoints.deleteAssetCategoryFieldRequirement(ownerId, ruleId)
            : ApiEndpoints.deleteAssetSubCategoryFieldRequirement(
                ownerId,
                ruleId,
              ),
      );

  // ── Approval levels ───────────────────────────────────────────────────────

  /// A sub category's whole chain, lowest level first.
  Future<List<AssetApprovalLevel>> fetchApprovalLevels({
    required String companyId,
    required String categoryId,
    required String subCategoryId,
  }) async => UtilsPaginatedList.fromJson(
    await _get(ApiEndpoints.assetApprovalLevels, {
      'company_id': companyId,
      'category_id': categoryId,
      'sub_category_id': subCategoryId,
      'page_size': 100,
    }),
    AssetApprovalLevel.fromJson,
  ).results;

  Future<void> createApprovalLevel(Map<String, dynamic> data) =>
      _post(ApiEndpoints.assetApprovalLevelCreate, data);

  Future<void> updateApprovalLevel(String id, Map<String, dynamic> data) =>
      _patch(ApiEndpoints.assetApprovalLevelUpdate(id), data);

  Future<void> deleteApprovalLevel(String id) =>
      _delete(ApiEndpoints.assetApprovalLevelDelete(id));
}
