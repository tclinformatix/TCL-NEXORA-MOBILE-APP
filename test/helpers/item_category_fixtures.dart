import 'dart:math';

import 'package:nexora/services/api_service.dart' show BackendSource;
import 'package:nexora/utils/api_endpoints.dart';

import 'asset_setup_fixtures.dart';

export 'asset_setup_fixtures.dart' show otherCompanyId, ownCompanyId;

const categoryId = 'b1a7c2d4-5e6f-4a1b-9c8d-0e1f2a3b4c5d';
const childCategoryId = 'cat-2';

const inventoryAccountId = 'acc-1100';
const cogsAccountId = 'acc-5100';
const adjustmentAccountId = 'acc-5200';

/// The own company's parents, as the `item_categories` utils list sends them.
const parentRows = [
  {'id': categoryId, 'code': 'IC-001', 'name': 'Electronics'},
  {'id': childCategoryId, 'code': 'IC-001-001', 'name': 'Laptops'},
  {'id': 'cat-3', 'code': 'IC-002', 'name': 'Furniture'},
];

/// Its ledger accounts, as the `accounts` utils list sends them.
const accountRows = [
  {'id': inventoryAccountId, 'code': '1100', 'name': 'Stock on hand'},
  {'id': cogsAccountId, 'code': '5100', 'name': 'Cost of goods'},
  {'id': adjustmentAccountId, 'code': '5200', 'name': 'Stock adjustment'},
];

/// A top-level category with two of its accounts set.
Map<String, dynamic> categoryJson({
  String id = categoryId,
  String code = 'IC-001',
  String name = 'Electronics',
  bool active = true,
  int priority = 20,
}) => {
  'id': id,
  'code': code,
  'company': ownCompanyId,
  'company_name': 'Tanvir Ltd',
  'name': name,
  'parent': null,
  'parent_name': null,
  'valuation_method': 'WEIGHTED_AVG',
  'valuation_method_display': 'Weighted Average',
  'inventory_account': inventoryAccountId,
  'inventory_account_name': 'Stock on hand',
  'cogs_account': cogsAccountId,
  'cogs_account_name': 'Cost of goods',
  'adjustment_account': null,
  'adjustment_account_name': null,
  'wip_account': null,
  'wip_account_name': null,
  'direct_cost_account': null,
  'direct_cost_account_name': null,
  'is_active': active,
  'category_priority': priority,
  'children_count': 1,
  'subcategory_count': 1,
};

/// A category under Electronics, switched off and with no accounts.
Map<String, dynamic> childCategoryJson() => {
  ...categoryJson(
    id: childCategoryId,
    code: 'IC-001-001',
    name: 'Laptops',
    active: false,
    priority: 10,
  ),
  'parent': categoryId,
  'parent_name': 'Electronics',
  'parent_code': 'IC-001',
  'valuation_method': 'FIFO',
  'valuation_method_display': 'FIFO',
  'inventory_account': null,
  'inventory_account_name': null,
  'cogs_account': null,
  'cogs_account_name': null,
  'children_count': 0,
};

Map<String, dynamic> subCategoryJson(int number, {String? name}) => {
  'id': 'sub-$number',
  'code': 'IC-001-IS-${'$number'.padLeft(3, '0')}',
  'name': name ?? 'Sub category $number',
  'category': categoryId,
  'item_count': number,
};

Map<String, dynamic> itemJson({
  String id = 'item-1',
  String sku = 'SKU-001',
  String name = 'Office laptop',
}) => {
  'id': id,
  'sku': sku,
  'name': name,
  'sub_category_name': 'Notebooks',
  'base_uom_name': 'Piece',
  'base_uom_symbol': 'pc',
  'is_stock_item': true,
  'is_service': false,
  'is_producible': false,
  'is_tool': true,
  'min_stock_level': '5.000',
  'reorder_qty': '10.000',
  'is_batch_tracked': false,
  'is_serial_tracked': true,
  'is_active': true,
};

/// The ERP's item category endpoints, in memory.
class FakeItemCategoryApi extends FakeAssetApi {
  List<Map<String, dynamic>> rows = [categoryJson(), childCategoryJson()];
  Map<String, dynamic> record = categoryJson();
  List<Map<String, dynamic>> subs = [subCategoryJson(1, name: 'Notebooks')];
  List<Map<String, dynamic>> items = [itemJson()];

  List<Map<String, dynamic>> summary = [
    {'category_name': 'Laptops', 'total_items': 3},
    {'category_name': 'Electronics', 'total_items': 12},
  ];
  Map<String, dynamic> distribution = {
    'total_items': 1500,
    'stock_items': 14,
    'service_items': 2,
    'producible_items': 4,
    'tool_items': 1,
  };

  /// The past bulk uploads.
  List<Map<String, dynamic>> uploads = [];

  static bool matches(Object? search, List<Object?> texts) {
    final needle = '${search ?? ''}'.toLowerCase();
    return texts.join(' ').toLowerCase().contains(needle);
  }

  static Map<String, dynamic> paged(
    List<Map<String, dynamic>> found,
    Map<String, dynamic> query,
  ) {
    final page = int.parse('${query['page'] ?? 1}');
    final size = int.parse('${query['page_size'] ?? 30}');
    final from = min((page - 1) * size, found.length);
    return {
      'count': found.length,
      'total_pages': found.isEmpty ? 1 : (found.length / size).ceil(),
      'current_page': page,
      'results': found.sublist(from, min(from + size, found.length)),
    };
  }

  static Map<String, dynamic> listOf(
    List<Map<String, String>> rows,
    Object? search,
  ) {
    final found = [
      for (final row in rows)
        if (matches(search, [row['name'], row['code']])) row,
    ];
    return {'count': found.length, 'next': null, 'results': found};
  }

  @override
  dynamic answer(String endpoint, Map<String, dynamic> query) {
    if (endpoint == ApiEndpoints.itemSubCategoryUtils &&
        query['item_categories'] == 'true') {
      return {
        'item_categories': listOf(parentRows, query['item_categories_search']),
      };
    }
    if (endpoint == ApiEndpoints.itemCategoryUtils) {
      if (query['item_categories'] == 'true') {
        return {
          'item_categories': listOf(
            parentRows,
            query['item_categories_search'],
          ),
        };
      }
      if (query['accounts'] == 'true') {
        return {'accounts': listOf(accountRows, query['account_search'])};
      }
      return {
        'valuation_method': {
          'WEIGHTED_AVG': 'Weighted Average',
          'FIFO': 'FIFO',
        },
        'companies': [
          {'id': otherCompanyId, 'reference_id': '6', 'company_name': 'Other'},
          {'id': ownCompanyId, 'reference_id': '7', 'company_name': 'Tanvir'},
        ],
      };
    }
    if (endpoint == ApiEndpoints.itemCategoryList) {
      return paged([
        for (final row in rows)
          if (query['company_id'] == ownCompanyId &&
              (query['parent_id'] == null ||
                  row['parent'] == query['parent_id']) &&
              (query['valuation_method'] == null ||
                  row['valuation_method'] == query['valuation_method']) &&
              (query['is_active'] == null ||
                  '${row['is_active']}' == query['is_active']) &&
              matches(query['search'], [row['name'], row['code']]))
            row,
      ], query);
    }
    if (endpoint == ApiEndpoints.itemCategorySubCategories) {
      return paged([
        for (final row in subs)
          if (matches(query['search'], [row['name'], row['code']])) row,
      ], query);
    }
    if (endpoint == ApiEndpoints.itemCategoryItems) {
      return paged([
        for (final row in items)
          if (matches(query['search'], [row['name'], row['sku']])) row,
      ], query);
    }
    if (endpoint == ApiEndpoints.itemCategorySummary) return summary;
    if (endpoint == ApiEndpoints.itemTypeDistribution) return distribution;
    if (endpoint.endsWith('/details/')) return record;
    if (endpoint == '${ApiEndpoints.itemCategoryBulkBaseUrl}/options/') {
      return {
        'data': [
          {
            'key': 'item-category',
            'label': 'Item Category',
            'instructions': ['One row per category.'],
          },
        ],
      };
    }
    if (endpoint == '${ApiEndpoints.itemCategoryBulkBaseUrl}/history/') {
      return {
        'data': uploads,
        'pagination': {
          'current_page': 1,
          'total_pages': 1,
          'total_count': uploads.length,
        },
      };
    }
    return <String, dynamic>{'history': <dynamic>[], 'total_changes': 0};
  }

  @override
  dynamic written(String method, String endpoint) {
    if (endpoint == ApiEndpoints.itemSubCategoryCreate) {
      return subCategoryJson(9, name: 'Tablets');
    }
    if (endpoint == ApiEndpoints.itemCategoryCreate) {
      return categoryJson(id: 'cat-9', code: 'IC-003', name: 'Stationery');
    }
    return {'message': 'ok'};
  }

  @override
  String absoluteUrl({
    required BackendSource backend,
    required String endpoint,
  }) => '${backend.name}:$endpoint';
}
