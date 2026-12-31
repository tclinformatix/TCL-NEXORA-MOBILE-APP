import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/common/erp_utils_models.dart';
import 'package:nexora/models/inventoryManagement/inventory_item_models.dart';
import 'package:nexora/models/inventoryManagement/item_category_models.dart';
import 'package:nexora/models/inventoryManagement/item_sub_category_models.dart';
import 'package:nexora/repositories/inventoryManagementRepositories/item_category_repository.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:nexora/utils/api_exception.dart';

import '../../helpers/fake_server.dart';
import '../../helpers/item_category_fixtures.dart';
import '../../helpers/repository_harness.dart';

const _draft = ItemCategoryDraft(
  name: 'Tools',
  parentId: 'P',
  valuationMethod: 'FIFO',
  accounts: {CategoryAccount.inventory: 'I'},
  priority: 5,
);

const _body = {
  'name': 'Tools',
  'parent': 'P',
  'valuation_method': 'FIFO',
  'inventory_account': 'I',
  'cogs_account': null,
  'adjustment_account': null,
  'wip_account': null,
  'direct_cost_account': null,
  'is_active': true,
  'category_priority': 5,
};

Map<String, Object?> _page(Map<String, dynamic> row) => {
  'count': 11,
  'total_pages': 2,
  'results': [row],
};

/// A request to the ERP's item category endpoints.
ApiCase<ItemCategoryRepository> _case(
  String name,
  Future<Object?> Function(ItemCategoryRepository repo) call,
  String method,
  String path, {
  Map<String, Object?>? query,
  Object? body,
  Object? ok = const <String, dynamic>{},
  void Function(Object? result)? expect,
}) => ApiCase<ItemCategoryRepository>(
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
  group('ItemCategoryRepository', () {
    testRepository<ItemCategoryRepository>(
      (api) => ItemCategoryRepository(apiService: api),
      [
        _case(
          'fetchCategories',
          (r) => r.fetchCategories(
            companyId: 'C1',
            parentId: 'P',
            valuationMethod: 'FIFO',
            isActive: 'true',
            search: 'too',
            page: 2,
            pageSize: 10,
          ),
          'GET',
          ApiEndpoints.itemCategoryList,
          query: {
            'company_id': 'C1',
            'parent_id': 'P',
            'valuation_method': 'FIFO',
            'is_active': 'true',
            'search': 'too',
            'page': 2,
            'page_size': 10,
          },
          ok: _page(categoryJson()),
          expect: (result) {
            final page = result! as ErpPage<ItemCategory>;
            expect(page.count, 11);
            expect(page.results.single.code, 'IC-001');
          },
        ),
        _case(
          'fetchStatic',
          (r) => r.fetchStatic(ApiEndpoints.itemCategoryUtils),
          'GET',
          ApiEndpoints.itemCategoryUtils,
          query: {'static': 'true'},
          ok: {
            'valuation_method': {
              'WEIGHTED_AVG': 'Weighted Average',
              'FIFO': 'FIFO',
            },
            'companies': [
              {'id': 'C1', 'reference_id': 7, 'company_name': 'Tanvir Ltd'},
            ],
          },
          expect: (r) => expect(
            (r! as ErpStatic).choice('valuation_method'),
            hasLength(2),
          ),
        ),
        _case(
          'fetchCategory',
          (r) => r.fetchCategory(categoryId),
          'GET',
          ApiEndpoints.itemCategoryDetails(categoryId),
          ok: childCategoryJson(),
          expect: (r) => expect((r! as ItemCategory).parentName, 'Electronics'),
        ),
        _case(
          'create',
          (r) => r.create(companyId: 'C1', draft: _draft),
          'POST',
          ApiEndpoints.itemCategoryCreate,
          body: {'company': 'C1', ..._body},
          ok: categoryJson(id: 'cat-9'),
          expect: (r) => expect((r! as ItemCategory).id, 'cat-9'),
        ),
        _case(
          'update',
          (r) => r.update(categoryId, _draft),
          'PATCH',
          ApiEndpoints.itemCategoryUpdate(categoryId),
          body: _body,
        ),
        _case(
          'deleteCategory',
          (r) => r.deleteCategory(categoryId),
          'DELETE',
          ApiEndpoints.itemCategoryDelete(categoryId),
        ),
        _case(
          'fetchSubCategories',
          (r) => r.fetchSubCategories(
            companyId: 'C1',
            categoryId: categoryId,
            search: 'note',
            page: 1,
            pageSize: 30,
          ),
          'GET',
          ApiEndpoints.itemCategorySubCategories,
          query: {
            'company_id': 'C1',
            'category_id': categoryId,
            'search': 'note',
            'page': 1,
            'page_size': 30,
          },
          ok: _page(subCategoryJson(3)),
          expect: (r) => expect(
            (r! as ErpPage<ItemSubCategory>).results.single.itemCount,
            3,
          ),
        ),
        _case(
          'fetchItems',
          (r) => r.fetchItems(companyId: 'C1', categoryId: categoryId),
          'GET',
          ApiEndpoints.itemCategoryItems,
          query: {'company_id': 'C1', 'category_id': categoryId},
          ok: _page(itemJson()),
          expect: (r) => expect(
            (r! as ErpPage<InventoryItem>).results.single.sku,
            'SKU-001',
          ),
        ),
        _case(
          'fetchHistory of one category',
          (r) =>
              r.fetchHistory(ApiEndpoints.itemCategoryHistoryById(categoryId)),
          'GET',
          ApiEndpoints.itemCategoryHistoryById(categoryId),
          ok: historyOk,
        ),
        _case(
          'fetchHistory of every category',
          (r) => r.fetchHistory(ApiEndpoints.itemCategoryHistory),
          'GET',
          ApiEndpoints.itemCategoryHistory,
          ok: historyOk,
        ),
      ],
    );

    test('a list without filters sends only the company', () async {
      final harness = RepositoryHarness();
      addTearDown(harness.dispose);
      harness.reply = const FakeResponse(200, emptyPage);

      await ItemCategoryRepository(
        apiService: harness.api,
      ).fetchCategories(companyId: 'C1');

      expect(harness.last.uri.queryParameters, {'company_id': 'C1'});
    });

    test('the analytics ask both item endpoints for the company', () async {
      final harness = RepositoryHarness();
      addTearDown(harness.dispose);
      harness.server.handle(
        (request) => request.path.endsWith('category-summary/')
            ? const FakeResponse(200, [
                {'category_name': 'A', 'total_items': 4},
              ])
            : const FakeResponse(200, {'total_items': 6, 'tool_items': 2}),
      );

      final analytics = await ItemCategoryRepository(
        apiService: harness.api,
      ).fetchAnalytics('C1');

      expect(analytics.categories.single.items, 4);
      expect(analytics.totalItems, 6);
      expect(analytics.toolItems, 2);
    });

    test(
      'a refused analytics endpoint leaves its figures at nothing',
      () async {
        final harness = RepositoryHarness();
        addTearDown(harness.dispose);
        harness.reply = const FakeResponse(403, {'error': 'Not allowed.'});

        final analytics = await ItemCategoryRepository(
          apiService: harness.api,
        ).fetchAnalytics('C1');

        expect(analytics.categories, isEmpty);
        expect(analytics.totalItems, 0);
      },
    );

    test('a refused category is reported in the server\'s own words', () async {
      final harness = RepositoryHarness();
      addTearDown(harness.dispose);
      harness.reply = const FakeResponse(400, {
        'error': 'Parent category must belong to the same company.',
      });

      await expectLater(
        ItemCategoryRepository(
          apiService: harness.api,
        ).create(companyId: 'C1', draft: _draft),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            'Parent category must belong to the same company.',
          ),
        ),
      );
    });
  });
}
