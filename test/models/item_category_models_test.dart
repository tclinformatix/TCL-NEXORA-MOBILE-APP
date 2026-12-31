import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/common/catalogue_analytics.dart';
import 'package:nexora/models/inventoryManagement/inventory_item_models.dart';
import 'package:nexora/models/inventoryManagement/item_category_models.dart';
import 'package:nexora/models/inventoryManagement/item_sub_category_models.dart';

import '../helpers/item_category_fixtures.dart';

void main() {
  group('ItemCategory', () {
    test('reads a row, keeping only the accounts that are set', () {
      final category = ItemCategory.fromJson(categoryJson());

      expect(category.id, categoryId);
      expect(category.code, 'IC-001');
      expect(category.companyId, ownCompanyId);
      expect(category.parentId, isNull);
      expect(category.valuationLabel, 'Weighted Average');
      expect(category.priority, 20);
      expect(category.childrenCount, 1);
      expect(category.accounts.keys, [
        CategoryAccount.inventory,
        CategoryAccount.cogs,
      ]);
      expect(category.accountName(CategoryAccount.inventory), 'Stock on hand');
      expect(category.accountName(CategoryAccount.wip), '');
    });

    test('reads a child\'s parent', () {
      final category = ItemCategory.fromJson(childCategoryJson());

      expect(category.parentId, categoryId);
      expect(category.parentName, 'Electronics');
      expect(category.parentCode, 'IC-001');
      expect(category.isActive, isFalse);
      expect(category.accounts, isEmpty);
    });

    test('names the method itself when the server does not', () {
      final category = ItemCategory.fromJson(const {
        'id': 'c',
        'valuation_method': 'LIFO',
      });

      expect(category.valuationLabel, 'LIFO');
      expect(category.isActive, isTrue);
    });
  });

  group('ItemCategoryDraft', () {
    const draft = ItemCategoryDraft(
      name: '  Tools ',
      valuationMethod: 'FIFO',
      accounts: {CategoryAccount.wip: 'w', CategoryAccount.directCost: null},
      priority: 3,
    );

    test('sends every field, so a cleared one is cleared', () {
      expect(draft.toBody(), {
        'name': 'Tools',
        'parent': null,
        'valuation_method': 'FIFO',
        'inventory_account': null,
        'cogs_account': null,
        'adjustment_account': null,
        'wip_account': 'w',
        'direct_cost_account': null,
        'is_active': true,
        'category_priority': 3,
      });
    });

    test('names the company only when creating', () {
      expect(draft.toCreateBody('C1')['company'], 'C1');
      expect(draft.toBody(), isNot(contains('company')));
    });
  });

  group('CatalogueAnalytics', () {
    test('puts the fullest category first', () {
      final analytics = CatalogueAnalytics.from(
        summary: const [
          {'category_name': 'Few', 'total_items': 1},
          {'category_name': 'Many', 'total_items': '9'},
        ],
        distribution: const {
          'total_items': 7,
          'stock_items': 5,
          'service_items': 2,
          'producible_items': 1,
          'tool_items': 3,
        },
      );

      expect(analytics.categories.map((c) => c.name), ['Many', 'Few']);
      expect(analytics.totalItems, 7);
      expect(analytics.stockItems, 5);
      expect(analytics.serviceItems, 2);
      expect(analytics.producibleItems, 1);
      expect(analytics.toolItems, 3);
    });

    test('adds up the categories when there is no count of items', () {
      final analytics = CatalogueAnalytics.from(
        summary: const [
          {'category_name': 'A', 'total_items': 2},
          {'category_name': 'B', 'total_items': 3},
        ],
        distribution: const {},
      );

      expect(analytics.totalItems, 5);
      expect(analytics.stockItems, 0);
    });
  });

  test('ItemSubCategory reads a row', () {
    final sub = ItemSubCategory.fromJson(subCategoryJson(4));

    expect(sub.code, 'IC-001-IS-004');
    expect(sub.name, 'Sub category 4');
    expect(sub.itemCount, 4);
  });

  group('InventoryItem', () {
    test('says what sort it is and how it is followed', () {
      final item = InventoryItem.fromJson(itemJson());

      expect(item.kinds, ['Stock', 'Tool']);
      expect(item.tracking, ['Serial']);
      expect(item.baseUom, 'Piece (pc)');
      expect(item.minStockLevel, 5);
      expect(item.reorderQty, 10);
    });

    test('copes with a unit that lacks a name or a symbol', () {
      expect(const InventoryItem(id: 'i', baseUomName: 'Box').baseUom, 'Box');
      expect(const InventoryItem(id: 'i', baseUomSymbol: 'bx').baseUom, 'bx');
      expect(const InventoryItem(id: 'i').baseUom, '');
    });
  });
}
