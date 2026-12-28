import '../../models/assetManagement/asset_setup_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../common/erp_api_repository.dart';

export '../common/erp_api_repository.dart';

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

class AssetSetupRepository extends ErpApiRepository {
  AssetSetupRepository({required super.apiService, super.backend});

  // ── Categories and sub categories ─────────────────────────────────────────

  Future<ErpPage<AssetClassRow>> fetchClasses(
    AssetClassKind kind, {
    required String companyId,
    String? categoryId,
    String? search,
    int? page,
    int? pageSize,
    CancelToken? cancelToken,
  }) async {
    final decoded = await getJson(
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
      cancelToken,
    );
    return ErpPage.fromJson(decoded, AssetClassRow.fromJson);
  }

  Future<AssetClassDetail> fetchClass(AssetClassKind kind, String id) async =>
      AssetClassDetail.fromJson(
        await getJson(
          kind.isCategory
              ? ApiEndpoints.assetCategoryFetchById(id)
              : ApiEndpoints.assetSubCategoryFetchById(id),
        ),
      );

  Future<void> createClass(AssetClassKind kind, Map<String, dynamic> data) =>
      postJson(
        kind.isCategory
            ? ApiEndpoints.assetCategoryCreate
            : ApiEndpoints.assetSubCategoryCreate,
        data,
      );

  Future<void> updateClass(
    AssetClassKind kind,
    String id,
    Map<String, dynamic> data,
  ) => putJson(
    kind.isCategory
        ? ApiEndpoints.assetCategoryUpdate(id)
        : ApiEndpoints.assetSubCategoryUpdate(id),
    data,
  );

  Future<void> deleteClass(AssetClassKind kind, String id) => deleteAt(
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
    await getJson(ApiEndpoints.assetCategorySubCategoryFetch(categoryId), {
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
    await getJson(
      kind.isCategory
          ? ApiEndpoints.assetCategoryAssetFetch(id)
          : ApiEndpoints.assetSubCategoryAssetFetch(id),
      {'company_id': companyId, ...?pageParams},
    ),
    AssetSummary.fromJson,
  );

  // ── Field rules ───────────────────────────────────────────────────────────

  Future<void> createRule(
    AssetClassKind kind,
    String ownerId,
    Map<String, dynamic> data,
  ) => postJson(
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
  ) => patchJson(
    kind.isCategory
        ? ApiEndpoints.updateAssetCategoryFieldRequirement(ownerId, ruleId)
        : ApiEndpoints.updateAssetSubCategoryFieldRequirement(ownerId, ruleId),
    {'requirement': level},
  );

  Future<void> deleteRule(AssetClassKind kind, String ownerId, String ruleId) =>
      deleteAt(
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
    await getJson(ApiEndpoints.assetApprovalLevels, {
      'company_id': companyId,
      'category_id': categoryId,
      'sub_category_id': subCategoryId,
      'page_size': 100,
    }),
    AssetApprovalLevel.fromJson,
  ).results;

  Future<void> createApprovalLevel(Map<String, dynamic> data) =>
      postJson(ApiEndpoints.assetApprovalLevelCreate, data);

  Future<void> updateApprovalLevel(String id, Map<String, dynamic> data) =>
      patchJson(ApiEndpoints.assetApprovalLevelUpdate(id), data);

  Future<void> deleteApprovalLevel(String id) =>
      deleteAt(ApiEndpoints.assetApprovalLevelDelete(id));
}
