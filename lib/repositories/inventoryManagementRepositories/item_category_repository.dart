import '../../models/inventoryManagement/inventory_item_models.dart';
import '../../models/inventoryManagement/item_category_models.dart';
import '../../models/inventoryManagement/item_sub_category_models.dart';
import '../../utils/api_endpoints.dart';
import '../common/erp_api_repository.dart';

export '../common/erp_api_repository.dart';

/// The categories a company's items are grouped into.
class ItemCategoryRepository extends ErpApiRepository {
  ItemCategoryRepository({required super.apiService, super.backend});

  Future<ErpPage<ItemCategory>> fetchCategories({
    required String companyId,
    String? parentId,
    String? valuationMethod,
    String? isActive,
    String? search,
    int? page,
    int? pageSize,
    CancelToken? cancelToken,
  }) async => ErpPage.fromJson(
    await getJson(ApiEndpoints.itemCategoryList, {
      'company_id': companyId,
      'parent_id': ?parentId,
      'valuation_method': ?valuationMethod,
      'is_active': ?isActive,
      'search': ?search,
      'page': ?page,
      'page_size': ?pageSize,
    }, cancelToken),
    ItemCategory.fromJson,
  );

  Future<ItemCategory> fetchCategory(String id) async => ItemCategory.fromJson(
    await getJson(ApiEndpoints.itemCategoryDetails(id)),
  );

  /// The new category, as the server saved it.
  Future<ItemCategory> create({
    required String companyId,
    required ItemCategoryDraft draft,
  }) async => ItemCategory.fromJson(
    await postJson(
      ApiEndpoints.itemCategoryCreate,
      draft.toCreateBody(companyId),
    ),
  );

  Future<void> update(String id, ItemCategoryDraft draft) =>
      patchJson(ApiEndpoints.itemCategoryUpdate(id), draft.toBody());

  Future<void> deleteCategory(String id) =>
      deleteAt(ApiEndpoints.itemCategoryDelete(id));

  Future<ErpPage<ItemSubCategory>> fetchSubCategories({
    required String companyId,
    required String categoryId,
    String? search,
    int? page,
    int? pageSize,
    CancelToken? cancelToken,
  }) async => ErpPage.fromJson(
    await getJson(ApiEndpoints.itemCategorySubCategories, {
      'company_id': companyId,
      'category_id': categoryId,
      'search': ?search,
      'page': ?page,
      'page_size': ?pageSize,
    }, cancelToken),
    ItemSubCategory.fromJson,
  );

  Future<ErpPage<InventoryItem>> fetchItems({
    required String companyId,
    required String categoryId,
    String? search,
    int? page,
    int? pageSize,
    CancelToken? cancelToken,
  }) async => ErpPage.fromJson(
    await getJson(ApiEndpoints.itemCategoryItems, {
      'company_id': companyId,
      'category_id': categoryId,
      'search': ?search,
      'page': ?page,
      'page_size': ?pageSize,
    }, cancelToken),
    InventoryItem.fromJson,
  );

  /// Both answers come from the item analytics, which ask for the right to see
  /// items. As on the web, one the server refuses leaves its figures at nothing.
  Future<ItemCategoryAnalytics> fetchAnalytics(String companyId) async {
    final query = {'company_id': companyId};
    final (summary, distribution) = await (
      getRows(
        ApiEndpoints.itemCategorySummary,
        query,
      ).catchError((Object _) => <Map<String, dynamic>>[]),
      getJson(
        ApiEndpoints.itemTypeDistribution,
        query,
      ).catchError((Object _) => <String, dynamic>{}),
    ).wait;
    return ItemCategoryAnalytics.from(
      summary: summary,
      distribution: distribution,
    );
  }
}
