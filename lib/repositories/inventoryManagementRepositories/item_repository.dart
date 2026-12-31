import '../../models/inventoryManagement/inventory_item_models.dart';
import '../../models/inventoryManagement/item_models.dart';
import '../../utils/api_endpoints.dart';
import '../common/erp_api_repository.dart';

export '../common/erp_api_repository.dart';

/// The things a company buys, keeps, makes and sells.
class ItemRepository extends ErpApiRepository {
  ItemRepository({required super.apiService, super.backend});

  /// [filters] are the list's, keyed by their query parameters.
  Future<ErpPage<InventoryItem>> fetchItems({
    required String companyId,
    Map<String, String> filters = const {},
    String? search,
    int? page,
    int? pageSize,
    CancelToken? cancelToken,
  }) async => ErpPage.fromJson(
    await getJson(ApiEndpoints.itemList, {
      'company_id': companyId,
      ...filters,
      'search': ?search,
      'page': ?page,
      'page_size': ?pageSize,
    }, cancelToken),
    InventoryItem.fromJson,
  );

  Future<ItemDetail> fetchItem(String id) async =>
      ItemDetail.fromJson(await getJson(ApiEndpoints.itemDetails(id)));

  /// The new item, as the server saved it, with the SKU it gave it.
  Future<ItemDetail> create({
    required String companyId,
    required ItemDraft draft,
  }) async => ItemDetail.fromJson(
    await postJson(ApiEndpoints.itemCreate, {
      'company': companyId,
      ...draft.toJson(),
    }),
  );

  Future<void> update(String id, ItemDraft draft) => patchJson(
    ApiEndpoints.itemUpdate(id),
    {...draft.toJson(), 'is_active': draft.isActive},
  );

  /// The server keeps the item and marks it inactive.
  Future<void> deactivate(String id) => deleteAt(ApiEndpoints.itemDelete(id));

  /// A copy under a new SKU. With no [name] the server calls it
  /// `<name> (Copy)`.
  Future<void> clone(String id, String name) async {
    await postJson(ApiEndpoints.itemClone(id), {
      if (name.trim().isNotEmpty) 'new_name': name.trim(),
    });
  }

  Future<void> bulkActivate(List<String> ids) async {
    await postJson(ApiEndpoints.itemBulkActivate, {'item_ids': ids});
  }

  Future<void> bulkDeactivate(List<String> ids) async {
    await postJson(ApiEndpoints.itemBulkDeactivate, {'item_ids': ids});
  }

  // ── Suppliers ─────────────────────────────────────────────────────────────

  Future<ErpPage<ItemSupplier>> fetchSuppliers({
    required String itemId,
    String? search,
    int? page,
    int? pageSize,
    CancelToken? cancelToken,
  }) async => ErpPage.fromJson(
    await getJson(ApiEndpoints.itemSuppliers(itemId), {
      'search': ?search,
      'page': ?page,
      'page_size': ?pageSize,
    }, cancelToken),
    ItemSupplier.fromJson,
  );

  Future<void> addSupplier({
    required String itemId,
    required String supplierId,
    required ItemSupplierDraft draft,
  }) async {
    await postJson(ApiEndpoints.itemAddSupplier(itemId), {
      'item': itemId,
      'supplier': supplierId,
      ...draft.toJson(),
    });
  }

  Future<void> updateSupplier({
    required String itemId,
    required String linkId,
    required ItemSupplierDraft draft,
  }) => patchJson(ApiEndpoints.itemUpdateSupplier(itemId), {
    'link_id': linkId,
    ...draft.toJson(),
  });

  Future<void> setPreferredSupplier({
    required String itemId,
    required String linkId,
  }) async {
    await postJson(ApiEndpoints.itemPreferSupplier(itemId), {
      'link_id': linkId,
    });
  }

  /// The link goes in the address: the request is a DELETE.
  Future<void> removeSupplier({
    required String itemId,
    required String linkId,
  }) => deleteAt(
    '${ApiEndpoints.itemRemoveSupplier(itemId)}'
    '?link_id=${Uri.encodeQueryComponent(linkId)}',
  );

  // ── Stock and summary ─────────────────────────────────────────────────────

  /// Everywhere the item is held. As the web does, one answer of up to 200.
  Future<ItemStockPosition> fetchStock({
    required String companyId,
    required String itemId,
  }) async => ItemStockPosition(
    ErpPage.fromJson(
      await getJson(ApiEndpoints.stockBalanceList, {
        'company_id': companyId,
        'item': itemId,
        'page': 1,
        'page_size': 200,
      }),
      ItemStockBalance.fromJson,
    ).results,
  );

  /// The four analytics behind the list's summary. As on the web, one the
  /// server refuses leaves its figures at nothing.
  Future<ItemSummary> fetchSummary(String companyId) async {
    final query = {'company_id': companyId};
    Future<List<Map<String, dynamic>>> rows(String endpoint) => getRows(
      endpoint,
      query,
    ).catchError((Object _) => <Map<String, dynamic>>[]);
    final (distribution, categories, lowStock, reorders) = await (
      getJson(
        ApiEndpoints.itemTypeDistribution,
        query,
      ).catchError((Object _) => <String, dynamic>{}),
      rows(ApiEndpoints.itemCategorySummary),
      rows(ApiEndpoints.itemLowStock),
      rows(ApiEndpoints.itemReorderSuggestions),
    ).wait;
    return ItemSummary.from(
      distribution: distribution,
      categories: categories,
      lowStock: lowStock,
      reorders: reorders,
    );
  }
}
