import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/inventoryManagement/inventory_item_models.dart';
import 'package:nexora/models/inventoryManagement/item_sub_category_models.dart';
import 'package:nexora/repositories/inventoryManagementRepositories/item_sub_category_repository.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:nexora/utils/api_exception.dart';

import '../../helpers/fake_server.dart';
import '../../helpers/item_sub_category_fixtures.dart';
import '../../helpers/repository_harness.dart';

Map<String, Object?> _page(Map<String, dynamic> row) => {
  'count': 11,
  'total_pages': 2,
  'results': [row],
};

/// A request to the ERP's item sub-category endpoints.
ApiCase<ItemSubCategoryRepository> _case(
  String name,
  Future<Object?> Function(ItemSubCategoryRepository repo) call,
  String method,
  String path, {
  Map<String, Object?>? query,
  Object? body,
  Object? ok = const <String, dynamic>{},
  void Function(Object? result)? expect,
}) => ApiCase<ItemSubCategoryRepository>(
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
  group('ItemSubCategoryRepository', () {
    testRepository<ItemSubCategoryRepository>(
      (api) => ItemSubCategoryRepository(apiService: api),
      [
        _case(
          'fetchSubCategories',
          (r) => r.fetchSubCategories(
            companyId: 'C1',
            categoryId: categoryId,
            search: 'note',
            page: 2,
            pageSize: 10,
          ),
          'GET',
          ApiEndpoints.itemSubCategoryList,
          query: {
            'company_id': 'C1',
            'category_id': categoryId,
            'search': 'note',
            'page': 2,
            'page_size': 10,
          },
          ok: _page(subCategoryRowJson()),
          expect: (result) {
            final page = result! as ErpPage<ItemSubCategory>;
            expect(page.count, 11);
            expect(page.results.single.code, 'IC-001-IS-001');
          },
        ),
        _case(
          'fetchSubCategory',
          (r) => r.fetchSubCategory(subCategoryId),
          'GET',
          ApiEndpoints.itemSubCategoryDetails(subCategoryId),
          ok: subCategoryRecordJson(),
          expect: (r) =>
              expect((r! as ItemSubCategory).companyId, ownCompanyId),
        ),
        _case(
          'create',
          (r) => r.create(categoryId: categoryId, name: ' Tablets '),
          'POST',
          ApiEndpoints.itemSubCategoryCreate,
          body: {'category': categoryId, 'name': 'Tablets'},
          ok: subCategoryRowJson(id: 'sub-9'),
          expect: (r) => expect((r! as ItemSubCategory).id, 'sub-9'),
        ),
        _case(
          'rename',
          (r) => r.rename(subCategoryId, ' Ultrabooks '),
          'PATCH',
          ApiEndpoints.itemSubCategoryUpdate(subCategoryId),
          body: {'name': 'Ultrabooks'},
        ),
        _case(
          'deleteSubCategory',
          (r) => r.deleteSubCategory(subCategoryId),
          'DELETE',
          ApiEndpoints.itemSubCategoryDelete(subCategoryId),
        ),
        _case(
          'fetchItems',
          (r) => r.fetchItems(companyId: 'C1', subCategoryId: subCategoryId),
          'GET',
          ApiEndpoints.itemSubCategoryItems,
          query: {'company_id': 'C1', 'sub_category_id': subCategoryId},
          ok: _page(itemJson()),
          expect: (r) => expect(
            (r! as ErpPage<InventoryItem>).results.single.sku,
            'SKU-001',
          ),
        ),
        _case(
          'fetchHistory of one sub-category',
          (r) => r.fetchHistory(
            ApiEndpoints.itemSubCategoryHistoryById(subCategoryId),
          ),
          'GET',
          ApiEndpoints.itemSubCategoryHistoryById(subCategoryId),
          ok: historyOk,
        ),
        _case(
          'fetchHistory of every sub-category',
          (r) => r.fetchHistory(ApiEndpoints.itemSubCategoryHistory),
          'GET',
          ApiEndpoints.itemSubCategoryHistory,
          ok: historyOk,
        ),
      ],
    );

    test('a list without filters sends only the company', () async {
      final harness = RepositoryHarness();
      addTearDown(harness.dispose);
      harness.reply = const FakeResponse(200, emptyPage);

      await ItemSubCategoryRepository(
        apiService: harness.api,
      ).fetchSubCategories(companyId: 'C1');

      expect(harness.last.uri.queryParameters, {'company_id': 'C1'});
    });

    test('a taken name is reported in the server\'s own words', () async {
      final harness = RepositoryHarness();
      addTearDown(harness.dispose);
      const message =
          'Validation error: name: Sub-category with name \'Tablets\' already '
          'exists in this category.';
      harness.reply = const FakeResponse(400, {'error': message});

      await expectLater(
        ItemSubCategoryRepository(
          apiService: harness.api,
        ).create(categoryId: categoryId, name: 'Tablets'),
        throwsA(
          isA<ApiException>().having((e) => e.message, 'message', message),
        ),
      );
    });
  });
}
