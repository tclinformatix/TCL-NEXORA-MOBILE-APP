import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/inventoryManagement/inventory_item_models.dart';
import 'package:nexora/models/inventoryManagement/item_models.dart';

import '../helpers/item_fixtures.dart';

void main() {
  group('InventoryItem', () {
    test('reads what the item list names beside the rest', () {
      final item = InventoryItem.fromJson(itemRowJson());

      expect(item.categoryName, 'Electronics');
      expect(item.subCategoryId, subCategoryId);
      expect(item.subCategoryName, 'Notebooks');
      expect(item.brand, 'Lenovo');
      expect(item.manufacturer, 'Lenovo Group');
    });

    test('does without them on the other pages\' lists', () {
      final item = InventoryItem.fromJson(itemJson());

      expect(item.categoryName, isEmpty);
      expect(item.subCategoryId, isEmpty);
      expect(item.brand, isEmpty);
    });
  });

  group('ItemDetail', () {
    test('reads the record', () {
      final item = ItemDetail.fromJson(itemRecordJson());

      expect(item.sku, 'IC-001-IS-001-001');
      expect(item.companyId, ownCompanyId);
      expect(item.categoryLabel, 'Electronics (IC-001)');
      expect(item.subCategoryName, 'Notebooks');
      expect(item.baseUom!.label, 'Piece (pc)');
      expect(item.purchaseUom!.id, 'uom-box');
      expect(item.kind, ItemKind.stock);
      expect(item.isTool, isTrue);
      expect(item.isSerialTracked, isTrue);
      expect(item.minStockLevel, 5);
      expect(item.weight, '1.500');
      expect(item.dimensions, '32.000 x 22.000 x —');
      expect(item.weightUomId, 'uom-kg');
      expect(item.taxCodeId, isNull);
      expect(item.warehouseId, 'wh-1');
      expect(item.valuationMethod, 'FIFO');
      expect(item.preferredSupplierName, 'Acme Traders');
      expect(item.inventoryAccount!.code, '1100');
      expect(item.adjustmentAccount, isNull);
    });

    test('a service is one, and may be neither', () {
      expect(
        ItemDetail.fromJson(itemRecordJson(stock: false)).kind,
        ItemKind.service,
      );
      expect(const ItemDetail(id: 'x').kind, ItemKind.neither);
    });

    test('takes a record that says nothing', () {
      final item = ItemDetail.fromJson({'id': 'x'});

      expect(item.isActive, isTrue);
      expect(item.baseUom, isNull);
      expect(item.categoryLabel, isEmpty);
      expect(item.dimensions, isEmpty);
      expect(item.preferredSupplierName, isNull);
      expect(item.inventoryAccount, isNull);
    });
  });

  group('ItemDraft', () {
    test('trims, and sends nothing for what was left empty', () {
      final json = const ItemDraft(
        name: ' Dock ',
        subCategoryId: 's',
        baseUomId: 'b',
        purchaseUomId: 'p',
        saleUomId: 'a',
        kind: ItemKind.service,
        brand: '  ',
        barcode: ' 123 ',
      ).toJson();

      expect(json['name'], 'Dock');
      expect(json['is_service'], isTrue);
      expect(json['is_stock_item'], isFalse);
      expect(json['barcode'], '123');
      expect(json['brand'], isNull);
      expect(json['min_stock_level'], '0.000');
      expect(json['reorder_qty'], '0.000');
      // Only an edit says whether it is active, and nothing names a company.
      expect(json.keys, isNot(contains('is_active')));
      expect(json.keys, isNot(contains('company')));
    });
  });

  group('suppliers', () {
    test('reads a link', () {
      final link = ItemSupplier.fromJson(itemSupplierJson());

      expect(link.id, supplierLinkId);
      expect(link.supplierName, 'Acme Traders');
      expect(link.lastPurchasePrice, 1250.5);
      expect(link.leadTimeDays, 7);
      expect(link.isPreferred, isTrue);
    });

    test('sends the terms, with the days as a number', () {
      expect(
        const ItemSupplierDraft(
          supplierSku: ' A1 ',
          leadTimeDays: ' 3 ',
        ).toJson(),
        {
          'supplier_sku': 'A1',
          'last_purchase_price': null,
          'lead_time_days': 3,
          'is_preferred': false,
        },
      );
    });
  });

  group('stock', () {
    ItemStockPosition position() => ItemStockPosition([
      ItemStockBalance.fromJson(stockBalanceJson()),
      ItemStockBalance.fromJson(
        stockBalanceJson(
          id: 'b2',
          status: 'QUARANTINE',
          quantity: '3.000',
          reserved: '1.000',
          value: '3000.000',
        ),
      ),
    ]);

    test('adds up everywhere, and by quality status', () {
      final stock = position();

      expect(stock.onHand, 15);
      expect(stock.reserved, 3);
      expect(stock.availableToPromise, 20);
      expect(stock.value, 18000);
      expect(stock.quantityIn(ItemStockBalance.quarantine), 3);
      expect(stock.valueIn(ItemStockBalance.available), 15000);
      expect(stock.quantityIn(ItemStockBalance.rejected), 0);
    });

    test('names the status and the place', () {
      final balance = position().balances.first;

      expect(balance.statusLabel, 'Available');
      expect(balance.place, 'WH-01 · Bin A2');
      expect(
        const ItemStockBalance(
          id: 'x',
          status: 'HELD',
          batchNumber: 'B7',
        ).statusLabel,
        'HELD',
      );
      expect(
        const ItemStockBalance(id: 'x', batchNumber: 'B7').place,
        'Batch B7',
      );
    });
  });

  group('ItemSummary', () {
    test('puts the fullest category first', () {
      final summary = ItemSummary.from(
        distribution: {'total_items': 20, 'tool_items': 2},
        categories: [
          {'category_id': 'a', 'category_name': 'Small', 'total_items': 1},
          {'category_id': 'b', 'category_name': 'Big', 'total_items': 9},
        ],
        lowStock: [stockAlertJson()],
        reorders: [],
      );

      expect(summary.total, 20);
      expect(summary.toolItems, 2);
      expect(summary.stockItems, 0);
      expect([for (final c in summary.categories) c.name], ['Big', 'Small']);
      expect(summary.lowStock.single.shortfall, 3);
      expect(summary.reorders, isEmpty);
    });
  });
}
