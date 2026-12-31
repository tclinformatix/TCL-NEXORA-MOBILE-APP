import '../../models/inventoryManagement/inventory_item_models.dart';
import '../../models/inventoryManagement/item_sub_category_models.dart';
import '../../utils/api_endpoints.dart';
import '../common/catalogue_analytics_reader.dart';
import '../common/erp_api_repository.dart';

export '../common/erp_api_repository.dart';

/// The finer groups inside a category of items.
class ItemSubCategoryRepository extends ErpApiRepository
    with CatalogueAnalyticsReader {
  ItemSubCategoryRepository({required super.apiService, super.backend});

  Future<ErpPage<ItemSubCategory>> fetchSubCategories({
    required String companyId,
    String? categoryId,
    String? search,
    int? page,
    int? pageSize,
    CancelToken? cancelToken,
  }) async => ErpPage.fromJson(
    await getJson(ApiEndpoints.itemSubCategoryList, {
      'company_id': companyId,
      'category_id': ?categoryId,
      'search': ?search,
      'page': ?page,
      'page_size': ?pageSize,
    }, cancelToken),
    ItemSubCategory.fromJson,
  );

  Future<ItemSubCategory> fetchSubCategory(String id) async =>
      ItemSubCategory.fromJson(
        await getJson(ApiEndpoints.itemSubCategoryDetails(id)),
      );

  /// The new sub-category, as the server saved it.
  Future<ItemSubCategory> create({
    required String categoryId,
    required String name,
  }) async => ItemSubCategory.fromJson(
    await postJson(ApiEndpoints.itemSubCategoryCreate, {
      'category': categoryId,
      'name': name.trim(),
    }),
  );

  /// Only the name can change; the category and the code are fixed.
  Future<void> rename(String id, String name) =>
      patchJson(ApiEndpoints.itemSubCategoryUpdate(id), {'name': name.trim()});

  Future<void> deleteSubCategory(String id) =>
      deleteAt(ApiEndpoints.itemSubCategoryDelete(id));

  Future<ErpPage<InventoryItem>> fetchItems({
    required String companyId,
    required String subCategoryId,
    String? search,
    int? page,
    int? pageSize,
    CancelToken? cancelToken,
  }) async => ErpPage.fromJson(
    await getJson(ApiEndpoints.itemSubCategoryItems, {
      'company_id': companyId,
      'sub_category_id': subCategoryId,
      'search': ?search,
      'page': ?page,
      'page_size': ?pageSize,
    }, cancelToken),
    InventoryItem.fromJson,
  );
}
