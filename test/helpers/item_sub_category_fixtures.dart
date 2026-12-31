import 'package:nexora/utils/api_endpoints.dart';

import 'item_category_fixtures.dart';

export 'item_category_fixtures.dart';

const subCategoryId = 'sub-1';

/// A sub-category as the list sends it.
Map<String, dynamic> subCategoryRowJson({
  String id = subCategoryId,
  String code = 'IC-001-IS-001',
  String name = 'Notebooks',
  String category = categoryId,
  String categoryName = 'Electronics',
  String categoryCode = 'IC-001',
  int items = 3,
}) => {
  'id': id,
  'code': code,
  'name': name,
  'category': category,
  'category_name': categoryName,
  'category_code': categoryCode,
  'company_name': 'Tanvir Ltd',
  'item_count': items,
};

/// The same record as its details send it.
Map<String, dynamic> subCategoryRecordJson({String name = 'Notebooks'}) =>
    subCategoryRowJson(name: name)
      ..remove('item_count')
      ..addAll({'company': ownCompanyId, 'items_count': 3});

/// The ERP's item sub-category endpoints, in memory, beside the categories'.
class FakeItemSubCategoryApi extends FakeItemCategoryApi {
  List<Map<String, dynamic>> subRows = [
    subCategoryRowJson(),
    subCategoryRowJson(
      id: 'sub-2',
      code: 'IC-002-IS-001',
      name: 'Chairs',
      category: 'cat-3',
      categoryName: 'Furniture',
      categoryCode: 'IC-002',
      items: 0,
    ),
  ];
  Map<String, dynamic> subRecord = subCategoryRecordJson();

  @override
  dynamic answer(String endpoint, Map<String, dynamic> query) {
    if (endpoint == ApiEndpoints.itemSubCategoryUtils &&
        query['static'] == 'true') {
      return super.answer(ApiEndpoints.itemCategoryUtils, query);
    }
    if (endpoint == ApiEndpoints.itemSubCategoryList) {
      return FakeItemCategoryApi.paged([
        for (final row in subRows)
          if (query['company_id'] == ownCompanyId &&
              (query['category_id'] == null ||
                  row['category'] == query['category_id']) &&
              FakeItemCategoryApi.matches(query['search'], [
                row['name'],
                row['code'],
              ]))
            row,
      ], query);
    }
    if (endpoint == ApiEndpoints.itemSubCategoryItems) {
      return super.answer(ApiEndpoints.itemCategoryItems, query);
    }
    if (endpoint.startsWith(ApiEndpoints.itemSubCategoryBaseUrl) &&
        endpoint.endsWith('/details/')) {
      return subRecord;
    }
    if (endpoint == '${ApiEndpoints.itemSubCategoryBulkBaseUrl}/options/') {
      return {
        'data': [
          {
            'key': 'item-subcategory',
            'label': 'Item Sub-Category',
            'instructions': ['One row per sub-category.'],
          },
        ],
      };
    }
    if (endpoint == '${ApiEndpoints.itemSubCategoryBulkBaseUrl}/history/') {
      return super.answer(
        '${ApiEndpoints.itemCategoryBulkBaseUrl}/history/',
        query,
      );
    }
    return super.answer(endpoint, query);
  }
}
