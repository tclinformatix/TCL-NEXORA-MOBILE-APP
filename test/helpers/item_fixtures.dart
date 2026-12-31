import 'package:nexora/utils/api_endpoints.dart';

import 'item_sub_category_fixtures.dart';
import 'uom_conversion_fixtures.dart' show FakeUomConversionApi;
import 'uom_fixtures.dart' show FakeUomApi;

export 'item_sub_category_fixtures.dart';

const itemId = 'item-1';
const supplierLinkId = 'link-1';

/// The units the item utils offer.
const itemUnitRows = [
  {'id': 'uom-pc', 'name': 'Piece', 'symbol': 'pc'},
  {'id': 'uom-box', 'name': 'Box', 'symbol': 'bx'},
  {'id': 'uom-kg', 'name': 'Kilogram', 'symbol': 'kg'},
];

const itemSupplierChoices = [
  {'id': 'sup-1', 'supplier_name': 'Acme Traders'},
  {'id': 'sup-2', 'supplier_name': 'Delta Supplies'},
];

/// An item as the list sends it.
Map<String, dynamic> itemRowJson({
  String id = itemId,
  String sku = 'IC-001-IS-001-001',
  String name = 'Office laptop',
  bool active = true,
  String brand = 'Lenovo',
  String manufacturer = 'Lenovo Group',
  String category = categoryId,
}) => {
  ...itemJson(id: id, sku: sku, name: name),
  'category_id': category,
  'category_name': 'Electronics',
  'sub_category': subCategoryId,
  'brand': brand,
  'manufacturer': manufacturer,
  'is_active': active,
};

Map<String, dynamic> itemSupplierJson({
  String id = supplierLinkId,
  String supplier = 'sup-1',
  String name = 'Acme Traders',
  bool preferred = true,
}) => {
  'id': id,
  'item': itemId,
  'item_sku': 'IC-001-IS-001-001',
  'supplier': supplier,
  'supplier_name': name,
  'supplier_sku': 'AC-77',
  'last_purchase_price': '1250.5000',
  'lead_time_days': 7,
  'is_preferred': preferred,
};

/// An item as its details send it: a stock item and a tool, followed by serial
/// number.
Map<String, dynamic> itemRecordJson({
  String name = 'Office laptop',
  bool active = true,
  bool stock = true,
  bool batch = false,
  bool serial = true,
}) => {
  'id': itemId,
  'sku': 'IC-001-IS-001-001',
  'name': name,
  'company': ownCompanyId,
  'company_name': 'Tanvir Ltd',
  'category': {'id': categoryId, 'code': 'IC-001', 'name': 'Electronics'},
  'sub_category': subCategoryId,
  'sub_category_detail': {'id': subCategoryId, 'name': 'Notebooks'},
  'base_uom': 'uom-pc',
  'base_uom_detail': {'id': 'uom-pc', 'name': 'Piece', 'symbol': 'pc'},
  'purchase_uom': 'uom-box',
  'purchase_uom_detail': {'id': 'uom-box', 'name': 'Box', 'symbol': 'bx'},
  'sale_uom': 'uom-pc',
  'sale_uom_detail': {'id': 'uom-pc', 'name': 'Piece', 'symbol': 'pc'},
  'is_stock_item': stock,
  'is_service': !stock,
  'is_producible': false,
  'is_tool': true,
  'min_stock_level': '5.000',
  'reorder_qty': '10.000',
  'is_batch_tracked': batch,
  'is_serial_tracked': serial,
  'is_active': active,
  'barcode': '880608',
  'brand': 'Lenovo',
  'manufacturer': 'Lenovo Group',
  'description': 'A laptop for the office.',
  'specification': null,
  'weight': '1.500',
  'weight_uom': 'uom-kg',
  'length': '32.000',
  'width': '22.000',
  'height': null,
  'hs_code': '84713000',
  'default_tax_code': null,
  'image_url': null,
  'default_warehouse': 'wh-1',
  'valuation_method_override': 'FIFO',
  'preferred_supplier': itemSupplierJson(),
  'inventory_account': {
    'account_id': inventoryAccountId,
    'account_name': 'Stock on hand',
    'account_code': '1100',
  },
  'cogs_account': {
    'account_id': inventoryAccountId,
    'account_name': 'Cost of goods',
    'account_code': '5100',
  },
  'adjustment_account': null,
};

Map<String, dynamic> stockBalanceJson({
  String id = 'bal-1',
  String warehouse = 'Central Store',
  String status = 'AVAILABLE',
  String quantity = '12.000',
  String reserved = '2.000',
  String value = '15000.000',
}) => {
  'id': id,
  'item': itemId,
  'warehouse': 'wh-1',
  'warehouse_name': warehouse,
  'warehouse_code': 'WH-01',
  'bin_code': 'A2',
  'batch_number': null,
  'stock_status': status,
  'quantity': quantity,
  'reserved_quantity': reserved,
  'available_to_promise': '10.000',
  'total_value': value,
};

Map<String, dynamic> stockAlertJson() => {
  'item_id': itemId,
  'sku': 'IC-001-IS-001-001',
  'name': 'Office laptop',
  'base_uom_symbol': 'pc',
  'available_qty': '2.000',
  'min_stock_level': '5.000',
  'reorder_qty': '10.000',
  'shortfall': '3.000',
  'suggested_order_qty': '10.000',
};

/// The ERP's item endpoints, in memory, beside the categories', the
/// sub-categories' and the units'.
class FakeItemApi extends FakeItemSubCategoryApi {
  final units = FakeUomApi();
  final rules = FakeUomConversionApi();

  List<Map<String, dynamic>> itemRows = [
    itemRowJson(),
    itemRowJson(
      id: 'item-2',
      sku: 'IC-001-IS-001-002',
      name: 'Old monitor',
      active: false,
      brand: '',
      manufacturer: '',
    ),
  ];
  Map<String, dynamic> itemRecord = itemRecordJson();
  List<Map<String, dynamic>> suppliers = [
    itemSupplierJson(),
    itemSupplierJson(
      id: 'link-2',
      supplier: 'sup-2',
      name: 'Delta Supplies',
      preferred: false,
    ),
  ];
  List<Map<String, dynamic>> balances = [
    stockBalanceJson(),
    stockBalanceJson(
      id: 'bal-2',
      warehouse: 'Site Store',
      status: 'QUARANTINE',
      quantity: '3.000',
      reserved: '0.000',
      value: '3000.000',
    ),
  ];
  List<Map<String, dynamic>> alerts = [stockAlertJson()];

  static const _valuation = {
    'WEIGHTED_AVG': 'Weighted Average',
    'FIFO': 'FIFO',
  };

  Map<String, dynamic> _itemUtils(Map<String, dynamic> query) {
    Map<String, dynamic> list(
      String key,
      List<Map<String, dynamic>> rows, [
      List<String> fields = const ['name', 'code'],
    ]) {
      final found = [
        for (final row in rows)
          if (FakeItemCategoryApi.matches(query['${key}_search'], [
            for (final field in fields) row[field],
          ]))
            row,
      ];
      return {
        key: {'count': found.length, 'next': null, 'results': found},
      };
    }

    if (query['categories'] == 'true') return list('categories', parentRows);
    if (query['sub_categories'] == 'true') {
      return list('sub_categories', [
        for (final row in subRows)
          if (row['category'] == query['category_id']) row,
      ]);
    }
    if (query['uom'] == 'true') {
      return list('uom', itemUnitRows, ['name', 'symbol']);
    }
    if (query['tax_codes'] == 'true') {
      return list('tax_codes', [
        {'id': 'tax-1', 'code': 'VAT15', 'name': 'VAT 15%'},
      ]);
    }
    if (query['warehouse'] == 'true') {
      return list('warehouse', [
        {'id': 'wh-1', 'code': 'WH-01', 'name': 'Central Store'},
      ]);
    }
    if (query['supplier'] == 'true') {
      return list('supplier', itemSupplierChoices, ['supplier_name']);
    }
    return {
      'valuation_method': _valuation,
      'companies': [
        {'id': otherCompanyId, 'reference_id': '6', 'company_name': 'Other'},
        {'id': ownCompanyId, 'reference_id': '7', 'company_name': 'Tanvir'},
      ],
    };
  }

  List<Map<String, dynamic>> _itemsFound(Map<String, dynamic> query) => [
    for (final row in itemRows)
      if (query['company_id'] == ownCompanyId &&
          (query['category_id'] == null ||
              row['category_id'] == query['category_id']) &&
          (query['sub_category_id'] == null ||
              row['sub_category'] == query['sub_category_id']) &&
          [
            'is_active',
            'is_stock_item',
            'is_service',
            'is_producible',
            'is_tool',
          ].every((f) => query[f] == null || '${row[f]}' == query[f]) &&
          FakeItemCategoryApi.matches(query['search'], [
            row['name'],
            row['sku'],
          ]))
        row,
  ];

  @override
  dynamic answer(String endpoint, Map<String, dynamic> query) {
    if (endpoint == ApiEndpoints.itemUtils) return _itemUtils(query);
    if (endpoint == ApiEndpoints.itemList) {
      return FakeItemCategoryApi.paged(_itemsFound(query), query);
    }
    if (endpoint.startsWith(ApiEndpoints.itemBaseUrl) &&
        endpoint.endsWith('/fetch-item-detail/')) {
      return itemRecord;
    }
    if (endpoint.startsWith(ApiEndpoints.itemBaseUrl) &&
        endpoint.endsWith('/suppliers/')) {
      return FakeItemCategoryApi.paged([
        for (final row in suppliers)
          if (FakeItemCategoryApi.matches(query['search'], [
            row['supplier_name'],
          ]))
            row,
      ], query);
    }
    if (endpoint == ApiEndpoints.stockBalanceList) {
      return FakeItemCategoryApi.paged(balances, query);
    }
    if (endpoint == ApiEndpoints.itemLowStock ||
        endpoint == ApiEndpoints.itemReorderSuggestions) {
      return alerts;
    }
    if (endpoint == ApiEndpoints.itemCategorySummary) {
      return [
        {
          'category_id': categoryId,
          'category_name': 'Electronics',
          'total_items': 12,
        },
        {
          'category_id': 'cat-3',
          'category_name': 'Furniture',
          'total_items': 3,
        },
      ];
    }
    if (endpoint == '${ApiEndpoints.itemBulkBaseUrl}/options/') {
      return {
        'data': [
          {
            'key': 'item',
            'label': 'Item',
            'instructions': ['One row per item.'],
          },
        ],
      };
    }
    if (endpoint == '${ApiEndpoints.itemBulkBaseUrl}/history/') {
      return super.answer(
        '${ApiEndpoints.itemCategoryBulkBaseUrl}/history/',
        query,
      );
    }
    if (endpoint.startsWith(ApiEndpoints.uomConversionBaseUrl)) {
      return rules.answer(endpoint, query);
    }
    if (endpoint.startsWith(ApiEndpoints.uomBaseUrl)) {
      return units.answer(endpoint, query);
    }
    return super.answer(endpoint, query);
  }

  @override
  dynamic written(String method, String endpoint) {
    if (endpoint == ApiEndpoints.itemCreate) {
      return {...itemRecordJson(), 'id': 'item-9'};
    }
    if (endpoint.startsWith(ApiEndpoints.uomConversionBaseUrl)) {
      return rules.written(method, endpoint);
    }
    if (endpoint.startsWith(ApiEndpoints.uomBaseUrl)) {
      return units.written(method, endpoint);
    }
    return super.written(method, endpoint);
  }
}
