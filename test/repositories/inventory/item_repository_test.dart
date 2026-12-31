import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/inventoryManagement/inventory_item_models.dart';
import 'package:nexora/models/inventoryManagement/item_models.dart';
import 'package:nexora/repositories/inventoryManagementRepositories/item_bulk_repository.dart';
import 'package:nexora/repositories/inventoryManagementRepositories/item_repository.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:nexora/utils/api_exception.dart';

import '../../helpers/fake_server.dart';
import '../../helpers/item_fixtures.dart';
import '../../helpers/repository_harness.dart';
import '../../helpers/requisition_fixtures.dart' show FakeDownloadManager;

Map<String, Object?> _page(Map<String, dynamic> row) => {
  'count': 11,
  'total_pages': 2,
  'results': [row],
};

const _draft = ItemDraft(
  name: ' Dock ',
  subCategoryId: subCategoryId,
  baseUomId: 'uom-pc',
  purchaseUomId: 'uom-box',
  saleUomId: 'uom-pc',
  kind: ItemKind.stock,
  isActive: false,
);

/// A request to the ERP's item endpoints.
ApiCase<ItemRepository> _case(
  String name,
  Future<Object?> Function(ItemRepository repo) call,
  String method,
  String path, {
  Map<String, Object?>? query,
  Object? body,
  Object? ok = const <String, dynamic>{},
  void Function(Object? result)? expect,
}) => ApiCase<ItemRepository>(
  name,
  call,
  method: method,
  path: path,
  query: query,
  body: body,
  backend: BackendSource.erp,
  ok: ok,
  expect: expect,
);

void main() {
  group('ItemRepository', () {
    testRepository<ItemRepository>((api) => ItemRepository(apiService: api), [
      _case(
        'fetchItems',
        (r) => r.fetchItems(
          companyId: 'C1',
          filters: {'category_id': categoryId, 'is_active': 'true'},
          search: 'lap',
          page: 2,
          pageSize: 10,
        ),
        'GET',
        ApiEndpoints.itemList,
        query: {
          'company_id': 'C1',
          'category_id': categoryId,
          'is_active': 'true',
          'search': 'lap',
          'page': 2,
          'page_size': 10,
        },
        ok: _page(itemRowJson()),
        expect: (result) {
          final page = result! as ErpPage<InventoryItem>;
          expect(page.count, 11);
          expect(page.results.single.categoryName, 'Electronics');
        },
      ),
      _case(
        'fetchItem',
        (r) => r.fetchItem(itemId),
        'GET',
        ApiEndpoints.itemDetails(itemId),
        ok: itemRecordJson(),
        expect: (r) => expect((r! as ItemDetail).companyId, ownCompanyId),
      ),
      _case(
        'create',
        (r) => r.create(companyId: 'C1', draft: _draft),
        'POST',
        ApiEndpoints.itemCreate,
        body: {'company': 'C1', ..._draft.toJson()},
        ok: itemRecordJson(),
        expect: (r) => expect((r! as ItemDetail).id, itemId),
      ),
      _case(
        'update',
        (r) => r.update(itemId, _draft),
        'PATCH',
        ApiEndpoints.itemUpdate(itemId),
        body: {..._draft.toJson(), 'is_active': false},
      ),
      _case(
        'deactivate',
        (r) => r.deactivate(itemId),
        'DELETE',
        ApiEndpoints.itemDelete(itemId),
      ),
      _case(
        'clone under a name',
        (r) => r.clone(itemId, ' Spare '),
        'POST',
        ApiEndpoints.itemClone(itemId),
        body: {'new_name': 'Spare'},
      ),
      _case(
        'clone and let the server name it',
        (r) => r.clone(itemId, '  '),
        'POST',
        ApiEndpoints.itemClone(itemId),
        body: <String, Object?>{},
      ),
      _case(
        'bulkActivate',
        (r) => r.bulkActivate(['a', 'b']),
        'POST',
        ApiEndpoints.itemBulkActivate,
        body: {
          'item_ids': ['a', 'b'],
        },
      ),
      _case(
        'bulkDeactivate',
        (r) => r.bulkDeactivate(['a']),
        'POST',
        ApiEndpoints.itemBulkDeactivate,
        body: {
          'item_ids': ['a'],
        },
      ),
      _case(
        'fetchSuppliers',
        (r) => r.fetchSuppliers(
          itemId: itemId,
          search: 'ac',
          page: 1,
          pageSize: 10,
        ),
        'GET',
        ApiEndpoints.itemSuppliers(itemId),
        query: {'search': 'ac', 'page': 1, 'page_size': 10},
        ok: _page(itemSupplierJson()),
        expect: (r) => expect(
          (r! as ErpPage<ItemSupplier>).results.single.supplierName,
          'Acme Traders',
        ),
      ),
      _case(
        'addSupplier',
        (r) => r.addSupplier(
          itemId: itemId,
          supplierId: 'sup-2',
          draft: const ItemSupplierDraft(isPreferred: true),
        ),
        'POST',
        ApiEndpoints.itemAddSupplier(itemId),
        body: {
          'item': itemId,
          'supplier': 'sup-2',
          'supplier_sku': null,
          'last_purchase_price': null,
          'lead_time_days': null,
          'is_preferred': true,
        },
      ),
      _case(
        'updateSupplier',
        (r) => r.updateSupplier(
          itemId: itemId,
          linkId: supplierLinkId,
          draft: const ItemSupplierDraft(lastPurchasePrice: '10'),
        ),
        'PATCH',
        ApiEndpoints.itemUpdateSupplier(itemId),
        body: {
          'link_id': supplierLinkId,
          'supplier_sku': null,
          'last_purchase_price': '10',
          'lead_time_days': null,
          'is_preferred': false,
        },
      ),
      _case(
        'setPreferredSupplier',
        (r) => r.setPreferredSupplier(itemId: itemId, linkId: supplierLinkId),
        'POST',
        ApiEndpoints.itemPreferSupplier(itemId),
        body: {'link_id': supplierLinkId},
      ),
      _case(
        'removeSupplier',
        (r) => r.removeSupplier(itemId: itemId, linkId: supplierLinkId),
        'DELETE',
        ApiEndpoints.itemRemoveSupplier(itemId),
        query: {'link_id': supplierLinkId},
      ),
      _case(
        'fetchStock',
        (r) => r.fetchStock(companyId: 'C1', itemId: itemId),
        'GET',
        ApiEndpoints.stockBalanceList,
        query: {
          'company_id': 'C1',
          'item': itemId,
          'page': 1,
          'page_size': 200,
        },
        ok: _page(stockBalanceJson()),
        expect: (r) => expect((r! as ItemStockPosition).onHand, 12),
      ),
      _case(
        'fetchHistory of one item',
        (r) => r.fetchHistory(ApiEndpoints.itemHistoryById(itemId)),
        'GET',
        ApiEndpoints.itemHistoryById(itemId),
        ok: historyOk,
      ),
      _case(
        'fetchHistory of every item',
        (r) => r.fetchHistory(ApiEndpoints.itemHistory),
        'GET',
        ApiEndpoints.itemHistory,
        ok: historyOk,
      ),
    ]);

    test('the summary reads the company\'s four figures', () async {
      final harness = RepositoryHarness();
      addTearDown(harness.dispose);
      harness.reply = const FakeResponse(200, <Object>[]);

      final summary = await ItemRepository(
        apiService: harness.api,
      ).fetchSummary('C1');

      expect(summary.total, 0);
      expect({
        for (final request in harness.server.requests) request.uri.path,
      }, hasLength(4));
      for (final request in harness.server.requests) {
        expect(request.uri.queryParameters, {'company_id': 'C1'});
      }
    });

    test('the summary stands when the server refuses every part', () async {
      final harness = RepositoryHarness();
      addTearDown(harness.dispose);
      harness.reply = const FakeResponse(403, {'error': 'No.'});

      final summary = await ItemRepository(
        apiService: harness.api,
      ).fetchSummary('C1');

      expect(summary.total, 0);
      expect(summary.categories, isEmpty);
      expect(summary.lowStock, isEmpty);
    });

    test('a refusal is reported in the server\'s own words', () async {
      final harness = RepositoryHarness();
      addTearDown(harness.dispose);
      const message = 'This supplier is already linked to the item.';
      harness.reply = const FakeResponse(400, {'error': message});

      await expectLater(
        ItemRepository(apiService: harness.api).addSupplier(
          itemId: itemId,
          supplierId: 'sup-1',
          draft: const ItemSupplierDraft(),
        ),
        throwsA(
          isA<ApiException>().having((e) => e.message, 'message', message),
        ),
      );
    });
  });

  test('bulk upload goes to the item endpoints', () {
    final harness = RepositoryHarness();
    addTearDown(harness.dispose);

    final repository = ItemBulkRepository(
      apiService: harness.api,
      downloadManager: FakeDownloadManager(),
    );

    expect(
      repository.endpoints.options,
      '${ApiEndpoints.itemBulkBaseUrl}/options/',
    );
  });
}
