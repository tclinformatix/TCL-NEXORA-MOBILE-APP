import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/inventoryManagement/item_details_screen.dart';
import 'package:nexora/screens/inventoryManagement/item_screen.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:nexora/widgets/cards/inventory_item_card.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/selection_mode_widgets.dart';

import '../helpers/collapsing_header.dart';
import '../helpers/item_fixtures.dart';
import '../helpers/requisition_fixtures.dart' show ApiCall, FakeDownloadManager;
import '../helpers/requisition_test_app.dart'
    show openTab, settleToasts, tap, tapFabAction;
import '../helpers/uom_fixtures.dart' show openUomPage;

Finder _field(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (w) => w is CustomTextFormField && w.label == label,
  ),
  matching: find.byType(EditableText),
);

Finder _searchBox(String hint) => find.descendant(
  of: find.byWidgetPredicate((w) => w is CustomTextFormField && w.hint == hint),
  matching: find.byType(EditableText),
);

Finder _button(String label) => find.widgetWithText(ElevatedButton, label);

Finder _rich(String text) => find.textContaining(text, findRichText: true);

Iterable<ApiCall> _reads(FakeItemApi api, String endpoint) =>
    api.calls.where((c) => c.method == 'GET' && c.endpoint == endpoint);

/// Types into a search box and waits out its debounce.
Future<void> _search(WidgetTester tester, Finder box, String text) async {
  await tester.enterText(box, text);
  await tester.pump(const Duration(milliseconds: 900));
  await tester.pumpAndSettle();
}

/// Opens the dropdown showing [hint] and picks [option].
Future<void> _choose(WidgetTester tester, String hint, String option) async {
  await tester.ensureVisible(find.text(hint).first);
  await tap(tester, find.text(hint).first);
  await tap(tester, find.text(option).last);
}

/// Taps and pumps only while the toast it raises is still up.
Future<void> _tapForToast(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// The confirmation dialog's own button, not one behind it.
Finder _confirm(String label) => find
    .descendant(of: find.byType(AlertDialog), matching: find.text(label))
    .last;

/// Brings [finder] into view and taps it.
Future<void> _press(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tap(tester, finder);
}

/// Picks [label] from the app bar's menu: with more than three actions all but
/// the summary fold into it.
Future<void> _appBar(WidgetTester tester, String label) async {
  await tap(tester, find.byTooltip('More actions'));
  await tap(tester, find.text(label));
}

/// Shuts the filter drawer.
Future<void> _closeDrawer(WidgetTester tester) async {
  await tester.tapAt(const Offset(5, 500));
  await tester.pumpAndSettle();
}

/// Fills what the first tab of a new item needs.
Future<void> _fillBasics(WidgetTester tester) async {
  await _choose(tester, 'Select category', 'Electronics (IC-001)');
  await _choose(tester, 'Select sub category', 'Notebooks (IC-001-IS-001)');
  await tester.enterText(_field('Item Name'), '  Docking station  ');
  await _choose(tester, 'Select base UoM', 'Piece (pc)');
}

void main() {
  late FakeItemApi api;

  setUp(() => api = FakeItemApi());

  Future<void> openList(
    WidgetTester tester, {
    Set<String> denied = const {},
    FakeDownloadManager? downloads,
  }) => openUomPage(
    tester,
    api,
    const ItemScreen(),
    denied: denied,
    downloads: downloads,
  );

  Future<void> openDetails(
    WidgetTester tester, {
    Set<String> denied = const {},
  }) => openUomPage(
    tester,
    api,
    const ItemDetailsScreen(id: itemId),
    denied: denied,
  );

  Map<String, dynamic> lastListQuery() =>
      _reads(api, ApiEndpoints.itemList).last.query;

  group('the list', () {
    testWidgets('shows the own company\'s items', (tester) async {
      await openList(tester);

      expect(find.text('Office laptop'), findsOneWidget);
      expect(find.text('Old monitor'), findsOneWidget);
      expect(find.text('IC-001-IS-001-001'), findsOneWidget);
      expect(find.text('Electronics › Notebooks'), findsNWidgets(2));
      // Only the item with a brand shows one.
      expect(_rich('Lenovo Group'), findsOneWidget);
      expect(find.text('Active'), findsOneWidget);
      expect(find.text('Inactive'), findsOneWidget);
      expect(lastListQuery()['company_id'], ownCompanyId);
      expect(lastListQuery()['page'], 1);
    });

    testWidgets('searches by name or SKU', (tester) async {
      await openList(tester);
      final box = _searchBox('Search by name or SKU...');

      await _search(tester, box, 'monit');

      expect(lastListQuery()['search'], 'monit');
      expect(find.text('Old monitor'), findsOneWidget);
      expect(find.text('Office laptop'), findsNothing);

      await _search(tester, box, 'zzz');
      expect(find.text('No items match this search.'), findsOneWidget);
    });

    testWidgets('filters by category and then its sub-category', (
      tester,
    ) async {
      await openList(tester);
      await tap(tester, find.byTooltip('Filters'));

      // Nothing to choose until a category is.
      expect(find.text('Choose a category first'), findsOneWidget);
      await _choose(tester, 'All Categories', 'Electronics (IC-001)');
      expect(lastListQuery()['category_id'], categoryId);

      await _choose(tester, 'All Sub Categories', 'Notebooks (IC-001-IS-001)');
      expect(lastListQuery()['sub_category_id'], subCategoryId);

      // Another category drops the sub-category of the last one.
      await _choose(tester, 'Electronics (IC-001)', 'Furniture (IC-002)');
      expect(lastListQuery()['category_id'], 'cat-3');
      expect(lastListQuery().keys, isNot(contains('sub_category_id')));

      await tap(tester, find.text('Reset Filters'));
      expect(lastListQuery().keys, isNot(contains('category_id')));
    });

    testWidgets('filters by status and type', (tester) async {
      await openList(tester);
      await tap(tester, find.byTooltip('Filters'));

      await _choose(tester, 'All Statuses', 'Inactive');
      expect(lastListQuery()['is_active'], 'false');
      expect(find.text('Office laptop'), findsNothing);
      expect(find.text('Old monitor'), findsOneWidget);

      await tap(tester, find.text('All').first);
      await tap(tester, find.text('Yes').last);
      expect(lastListQuery()['is_stock_item'], 'true');
    });

    testWidgets('says when the company has none', (tester) async {
      api.itemRows = [];
      await openList(tester);

      expect(find.text('No Items Found.'), findsOneWidget);
    });

    testWidgets('shows the server\'s refusal and reads again on retry', (
      tester,
    ) async {
      api.failures[ApiEndpoints.itemList] = 'Items are down.';
      await openList(tester);

      expect(find.text('Items are down.'), findsOneWidget);

      api.failures.clear();
      await tap(tester, find.text('Retry'));
      expect(find.text('Office laptop'), findsOneWidget);
    });

    testWidgets('a card opens the item, and the list reads again', (
      tester,
    ) async {
      await openList(tester);

      await tap(tester, find.text('Office laptop'));
      expect(
        find.text('opened ${AppRoutes.itemDetails} $itemId'),
        findsOneWidget,
      );

      api.itemRows = [itemRowJson(name: 'New laptop')];
      AppRoutes.navigatorKey.currentState!.pop();
      await tester.pumpAndSettle();
      expect(find.text('New laptop'), findsOneWidget);
    });

    testWidgets('a user who may not view sees nothing and no actions', (
      tester,
    ) async {
      await openList(tester, denied: {'item:view'});

      expect(find.text('Office laptop'), findsNothing);
      for (final tooltip in const [
        'Item Summary',
        'More actions',
        'Export',
        'Open Actions',
      ]) {
        expect(find.byTooltip(tooltip), findsNothing, reason: tooltip);
      }
      expect(_reads(api, ApiEndpoints.itemList), isEmpty);
    });

    testWidgets('offers only what the user may do', (tester) async {
      await openList(
        tester,
        denied: {
          'item:create',
          'item:update',
          'item:delete',
          'item:audit-view',
          'item:audit-view-model',
        },
      );

      // Three actions are left, so they stay icons.
      expect(find.byTooltip('More actions'), findsNothing);
      expect(find.byTooltip('Item Summary'), findsOneWidget);
      expect(find.byTooltip('Select Items'), findsNothing);
      expect(find.byTooltip('Create Item'), findsNothing);
      expect(find.byTooltip('View All History'), findsNothing);
      await tap(tester, find.byTooltip('Actions for Office laptop'));
      expect(find.text('View Sub Category'), findsOneWidget);
      for (final action in const ['View History', 'Clone', 'Delete']) {
        expect(find.text(action), findsNothing, reason: action);
      }
    });

    testWidgets('an inactive item is not offered for deleting', (tester) async {
      await openList(tester);

      await tap(tester, find.byTooltip('Actions for Old monitor'));

      expect(find.text('Clone'), findsOneWidget);
      expect(find.text('Delete'), findsNothing);
    });

    testWidgets('deletes from the card menu after asking', (tester) async {
      await openList(tester);

      await tap(tester, find.byTooltip('Actions for Office laptop'));
      await tap(tester, find.text('Delete'));
      expect(_rich('It is kept, marked inactive.'), findsOneWidget);
      await tap(tester, _confirm('Cancel'));
      expect(api.writes, isEmpty);

      await tap(tester, find.byTooltip('Actions for Office laptop'));
      await tap(tester, find.text('Delete'));
      await _tapForToast(tester, _confirm('Delete'));

      final write = api.writes.single;
      expect(write.method, 'DELETE');
      expect(write.endpoint, ApiEndpoints.itemDelete(itemId));
      expect(find.text('Item deleted successfully.'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('clones under the name given', (tester) async {
      await openList(tester);

      await tap(tester, find.byTooltip('Actions for Office laptop'));
      await tap(tester, find.text('Clone'));
      expect(find.text('Office laptop (Copy)'), findsOneWidget);
      await tester.enterText(_field('New Name (Optional)'), 'Spare laptop');
      await _tapForToast(tester, _button('Clone Item'));

      final write = api.writes.single;
      expect(write.endpoint, ApiEndpoints.itemClone(itemId));
      expect(write.data, {'new_name': 'Spare laptop'});
      expect(find.text('Item cloned successfully.'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('leads to the item\'s sub-category', (tester) async {
      await openList(tester);

      await tap(tester, find.byTooltip('Actions for Office laptop'));
      await tap(tester, find.text('View Sub Category'));

      expect(
        find.text('opened ${AppRoutes.itemSubCategoryDetails} $subCategoryId'),
        findsOneWidget,
      );
    });

    testWidgets('opens one item\'s history, and all of them', (tester) async {
      await openList(tester);

      await tap(tester, find.byTooltip('Actions for Office laptop'));
      await tap(tester, find.text('View History'));
      expect(find.text('Item History'), findsOneWidget);
      expect(_reads(api, ApiEndpoints.itemHistoryById(itemId)), hasLength(1));
      await tap(tester, find.byTooltip('Close').first);

      await tapFabAction(tester, 'View All History');
      expect(_reads(api, ApiEndpoints.itemHistory), hasLength(1));
    });
  });

  testWidgets('the summary keeps its own icon beside the menu', (tester) async {
    await openList(tester);

    expect(find.byTooltip('Item Summary'), findsOneWidget);
    await tap(tester, find.byTooltip('More actions'));
    expect(find.text('Select Items'), findsOneWidget);
    expect(find.text('Item Summary'), findsNothing);
  });

  group('selecting', () {
    Iterable<InventoryItemCard> cards(WidgetTester tester) =>
        tester.widgetList<InventoryItemCard>(find.byType(InventoryItemCard));

    Finder bulk(String label) => find.widgetWithText(ElevatedButton, label);

    bool enabled(WidgetTester tester, String label) =>
        tester.widget<ElevatedButton>(bulk(label)).onPressed != null;

    Future<void> select(WidgetTester tester) async {
      await openList(tester);
      await _appBar(tester, 'Select Items');
    }

    testWidgets('the count takes the title and its actions', (tester) async {
      await openList(tester);
      expect(find.text('Item'), findsOneWidget);

      await _appBar(tester, 'Select Items');

      expect(find.text('0 Selected'), findsOneWidget);
      expect(find.text('Item'), findsNothing);
      expect(find.text('Tanvir'), findsNothing);
      expect(find.byTooltip('More actions'), findsNothing);
      expect(find.byTooltip('Open Actions'), findsNothing);
      expect(enabled(tester, 'Activate (0)'), isFalse);
      expect(enabled(tester, 'Deactivate (0)'), isFalse);
    });

    testWidgets('the select-all box sits over the rows\' own', (tester) async {
      await select(tester);

      final boxes = find.byType(Checkbox);
      expect(boxes, findsNWidgets(3));
      expect(
        {for (var i = 0; i < 3; i++) tester.getTopLeft(boxes.at(i)).dx},
        {selectionModeLeadingInset},
      );
    });

    testWidgets('activates the ticked items after asking', (tester) async {
      await select(tester);

      await tap(tester, find.text('Old monitor'));
      expect(find.text('1 Selected'), findsOneWidget);
      // A ticked row has no menu of its own.
      expect(cards(tester).every((c) => c.actions.isEmpty), isTrue);

      await tap(tester, bulk('Activate (1)'));
      expect(
        find.text('Are you sure you want to activate 1 item?'),
        findsOneWidget,
      );
      await _tapForToast(tester, _confirm('Activate'));

      final write = api.writes.single;
      expect(write.endpoint, ApiEndpoints.itemBulkActivate);
      expect(write.data, {
        'item_ids': ['item-2'],
      });
      expect(find.text('1 items activated successfully.'), findsOneWidget);
      expect(find.byType(Checkbox), findsNothing);
      await settleToasts(tester);
    });

    testWidgets('a long press starts it, and all can be ticked', (
      tester,
    ) async {
      await openList(tester);

      await tester.longPress(find.text('Office laptop'));
      await tester.pumpAndSettle();
      expect(find.text('1 Selected'), findsOneWidget);

      await tap(tester, find.text('Select All'));
      expect(find.text('2 Selected'), findsOneWidget);
      await tap(tester, bulk('Deactivate (2)'));
      await _tapForToast(tester, _confirm('Deactivate'));

      expect(api.writes.single.endpoint, ApiEndpoints.itemBulkDeactivate);
      expect(api.writes.single.data!['item_ids'], [itemId, 'item-2']);
      await settleToasts(tester);
    });

    testWidgets('a shift-click ticks every row up to it', (tester) async {
      api.itemRows.add(
        itemRowJson(id: 'item-3', sku: 'IC-001-IS-001-003', name: 'Dock'),
      );
      await openList(tester);
      await tester.longPress(find.text('Office laptop'));
      await tester.pumpAndSettle();

      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tap(tester, find.text('Dock'));
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);

      expect(find.text('3 Selected'), findsOneWidget);
    });

    testWidgets('keeps the ticks when the server refuses', (tester) async {
      api.failures[ApiEndpoints.itemBulkDeactivate] = 'Some are in use.';
      await openList(tester);
      await tester.longPress(find.text('Office laptop'));
      await tester.pumpAndSettle();

      await tap(tester, bulk('Deactivate (1)'));
      await _tapForToast(tester, _confirm('Deactivate'));

      expect(find.text('Some are in use.'), findsOneWidget);
      expect(find.text('1 Selected'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('fits once the title has scrolled away', (tester) async {
      api.itemRows = [
        for (var i = 1; i <= 8; i++) itemRowJson(id: 'item-$i', name: 'No. $i'),
      ];
      await select(tester);
      tester.view.physicalSize = const Size(420, 500);
      await tester.pumpAndSettle();

      await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Select All'), findsOneWidget);
    });

    testWidgets('cancels without sending anything', (tester) async {
      await select(tester);
      await tap(tester, find.text('Office laptop'));

      await tap(tester, find.text('Cancel'));

      expect(find.byType(Checkbox), findsNothing);
      expect(find.text('Item'), findsOneWidget);
      expect(api.writes, isEmpty);
    });
  });

  group('the summary', () {
    testWidgets('shows the figures and the alerts', (tester) async {
      await openList(tester);

      await tap(tester, find.byTooltip('Item Summary'));

      expect(find.text('Total Items'), findsOneWidget);
      expect(find.text('1,500'), findsOneWidget);
      expect(find.text('Top Categories'), findsOneWidget);
      expect(find.text('Low Stock (1)'), findsOneWidget);
      expect(_rich('Shortfall'), findsOneWidget);

      await _press(tester, find.text('Reorders (1)'));
      expect(_rich('Suggested'), findsOneWidget);
      for (final endpoint in [
        ApiEndpoints.itemTypeDistribution,
        ApiEndpoints.itemCategorySummary,
        ApiEndpoints.itemLowStock,
        ApiEndpoints.itemReorderSuggestions,
      ]) {
        expect(_reads(api, endpoint).single.query, {
          'company_id': ownCompanyId,
        });
      }
    });

    testWidgets('a category narrows the list to it', (tester) async {
      await openList(tester);
      await tap(tester, find.byTooltip('Item Summary'));

      await _press(tester, find.text('Furniture'));

      expect(find.text('Total Items'), findsNothing);
      expect(lastListQuery()['category_id'], 'cat-3');
    });

    testWidgets('a refused figure is left at nothing', (tester) async {
      api.failures[ApiEndpoints.itemLowStock] = 'No.';
      await openList(tester);

      await tap(tester, find.byTooltip('Item Summary'));

      expect(find.text('Low Stock (0)'), findsOneWidget);
      expect(find.text('Nothing is low on stock.'), findsOneWidget);
    });
  });

  group('creating', () {
    Future<void> openCreate(
      WidgetTester tester, {
      Set<String> denied = const {},
    }) async {
      await openList(tester, denied: denied);
      await tapFabAction(tester, 'Create Item');
    }

    testWidgets('sends the whole item, then opens it', (tester) async {
      await openCreate(tester);
      await _fillBasics(tester);
      await openTab(tester, 'Type & Stock');
      await tap(tester, find.text('Stock Item'));
      await tap(tester, find.text('Serial Tracked'));
      await tester.enterText(_field('Min Stock Level'), '2.5');
      await openTab(tester, 'Details');
      await tester.enterText(_field('Brand'), 'Dell');
      await _press(tester, _button('Create Item'));

      final write = api.writes.single;
      expect(write.method, 'POST');
      expect(write.endpoint, ApiEndpoints.itemCreate);
      expect(write.data, {
        'company': ownCompanyId,
        'name': 'Docking station',
        'sub_category': subCategoryId,
        'base_uom': 'uom-pc',
        // Filled from the base unit.
        'purchase_uom': 'uom-pc',
        'sale_uom': 'uom-pc',
        'is_stock_item': true,
        'is_service': false,
        'is_producible': false,
        'is_tool': false,
        'min_stock_level': '2.5',
        'reorder_qty': '0.000',
        'is_batch_tracked': false,
        'is_serial_tracked': true,
        'barcode': null,
        'description': null,
        'specification': null,
        'brand': 'Dell',
        'manufacturer': null,
        'weight': null,
        'weight_uom': null,
        'length': null,
        'width': null,
        'height': null,
        'hs_code': null,
        'default_tax_code': null,
        'image_url': null,
        'default_warehouse': null,
        'valuation_method_override': null,
      });
      expect(
        find.text('opened ${AppRoutes.itemDetails} item-9'),
        findsOneWidget,
      );
      await settleToasts(tester);
    });

    testWidgets('says what is missing, one thing at a time', (tester) async {
      await openCreate(tester);

      Future<void> refused(String message) async {
        await _tapForToast(tester, _button('Create Item'));
        expect(find.text(message), findsOneWidget);
        await settleToasts(tester);
      }

      await refused('Category is required.');
      await _choose(tester, 'Select category', 'Electronics (IC-001)');
      await refused('Sub category is required.');
      await _choose(tester, 'Select sub category', 'Notebooks (IC-001-IS-001)');
      await refused('Item name is required.');
      await tester.enterText(_field('Item Name'), 'Dock');
      await refused('Base UoM is required.');
      await _choose(tester, 'Select base UoM', 'Piece (pc)');
      await refused(
        'At least one item type must be selected (stock item, service, '
        'producible, or tool).',
      );
      // The form moved to the tab that asks for it.
      expect(find.text('Item Type'), findsOneWidget);
      expect(api.writes, isEmpty);
    });

    testWidgets('starts as what the list is narrowed to', (tester) async {
      await openList(tester);
      await tap(tester, find.byTooltip('Filters'));
      await _choose(tester, 'All Categories', 'Electronics (IC-001)');
      await _choose(tester, 'All Sub Categories', 'Notebooks (IC-001-IS-001)');
      await tap(tester, find.text('All').first);
      await tap(tester, find.text('Yes').last);
      await _closeDrawer(tester);

      await tapFabAction(tester, 'Create Item');
      await tester.enterText(_field('Item Name'), 'Dock');
      await _choose(tester, 'Select base UoM', 'Piece (pc)');
      await _press(tester, _button('Create Item'));

      final data = api.writes.single.data!;
      expect(data['sub_category'], subCategoryId);
      expect(data['is_stock_item'], isTrue);
      await settleToasts(tester);
    });

    testWidgets('keeps the form open and says why the server refused', (
      tester,
    ) async {
      api.failures[ApiEndpoints.itemCreate] = 'Barcode already in use.';
      await openCreate(tester);
      await _fillBasics(tester);
      await openTab(tester, 'Type & Stock');
      await tap(tester, find.text('Tool'));
      await _tapForToast(tester, _button('Create Item'));

      expect(find.text('Barcode already in use.'), findsOneWidget);
      expect(_button('Create Item'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('makes a category and a sub-category on the way', (
      tester,
    ) async {
      await openCreate(tester);

      await tap(tester, find.text('New category'));
      await tester.enterText(_field('Name'), 'Stationery');
      await _tapForToast(tester, _button('Create Category'));
      await settleToasts(tester);
      expect(api.writes.single.endpoint, ApiEndpoints.itemCategoryCreate);
      expect(find.text('Stationery (IC-003)'), findsOneWidget);

      await tap(tester, find.text('New subcategory'));
      await tester.enterText(_field('Subcategory Name'), 'Tablets');
      await _tapForToast(tester, _button('Create Subcategory'));
      await settleToasts(tester);

      expect(api.writes.last.endpoint, ApiEndpoints.itemSubCategoryCreate);
      expect(api.writes.last.data, {'category': 'cat-9', 'name': 'Tablets'});
      expect(find.text('Tablets (IC-001-IS-009)'), findsOneWidget);
    });

    testWidgets('offers neither to a user who may make neither', (
      tester,
    ) async {
      await openCreate(
        tester,
        denied: {'item-category:create', 'item-sub-category:create'},
      );
      await _choose(tester, 'Select category', 'Electronics (IC-001)');

      expect(find.text('New category'), findsNothing);
      expect(find.text('New subcategory'), findsNothing);
    });
  });

  group('export and bulk upload', () {
    for (final (label, segment, extension) in const [
      ('Export PDF', 'pdf', 'pdf'),
      ('Export Excel', 'excel', 'xlsx'),
    ]) {
      testWidgets('$label saves the company\'s report', (tester) async {
        final downloads = FakeDownloadManager();
        await openList(tester, downloads: downloads);

        await tap(tester, find.byTooltip('More actions'));
        await _tapForToast(tester, find.text(label));

        final saved = downloads.downloads.single;
        expect(
          saved.url,
          'erp:/inventory-management/reports/item-master/$segment/'
          '?company_id=$ownCompanyId',
        );
        expect(saved.fileName, startsWith('Items_'));
        expect(saved.fileName, endsWith('.$extension'));
        await settleToasts(tester);
      });
    }

    testWidgets('the report keeps to the category filtered to', (tester) async {
      final downloads = FakeDownloadManager();
      await openList(tester, downloads: downloads);
      await tap(tester, find.byTooltip('Filters'));
      await _choose(tester, 'All Categories', 'Electronics (IC-001)');
      await _closeDrawer(tester);

      await tap(tester, find.byTooltip('More actions'));
      await _tapForToast(tester, find.text('Export PDF'));

      expect(
        downloads.downloads.single.url,
        endsWith('?company_id=$ownCompanyId&category_id=$categoryId'),
      );
      await settleToasts(tester);
    });

    testWidgets('downloads a template for the company', (tester) async {
      final downloads = FakeDownloadManager();
      await openList(tester, downloads: downloads);

      await tap(tester, find.byTooltip('More actions'));
      await tap(tester, find.text('Bulk Upload'));
      expect(find.text('Bulk Upload Item'), findsOneWidget);
      await _tapForToast(tester, find.text('Download Excel Template'));

      expect(
        downloads.downloads.single.url,
        startsWith('erp:/inventory-management/item/bulk/template/excel/?'),
      );
      expect(
        downloads.downloads.single.fileName,
        'item_bulk_upload_template.xlsx',
      );
      await settleToasts(tester);
    });

    testWidgets('each needs its own permission', (tester) async {
      await openList(
        tester,
        denied: {
          'inventory-reports:export',
          'bulk-upload-excel',
          'bulk-upload-csv',
          'bulk-upload-json',
        },
      );

      expect(find.byTooltip('Export'), findsNothing);
      await tap(tester, find.byTooltip('Bulk'));
      expect(find.text('Bulk Upload'), findsNothing);
      expect(find.text('Upload History'), findsOneWidget);
    });
  });

  group('the record page', () {
    testWidgets('shows the item', (tester) async {
      await openDetails(tester);

      expect(find.text('SKU: IC-001-IS-001-001'), findsOneWidget);
      for (final text in [
        'Stock Item, Tool, Serial Tracked',
        'Electronics',
        'Notebooks',
        'Tanvir Ltd',
        'Box (bx)',
        'FIFO',
        'Acme Traders',
        'Stock on hand (1100)',
        '880608',
        '32.000 x 22.000 x —',
        'A laptop for the office.',
      ]) {
        expect(find.text(text), findsWidgets, reason: text);
      }
    });

    testWidgets('leads to its category and sub-category', (tester) async {
      await openDetails(tester);

      await tap(tester, find.byTooltip('View Category'));
      expect(
        find.text('opened ${AppRoutes.itemCategoryDetails} $categoryId'),
        findsOneWidget,
      );
      AppRoutes.navigatorKey.currentState!.pop();
      await tester.pumpAndSettle();

      await tap(tester, find.byTooltip('View Sub Category'));
      expect(
        find.text('opened ${AppRoutes.itemSubCategoryDetails} $subCategoryId'),
        findsOneWidget,
      );
    });

    testWidgets('says the accounting reports are not there yet', (
      tester,
    ) async {
      await openDetails(tester);

      await _tapForToast(
        tester,
        find.byTooltip('Open in Financial Reports').first,
      );

      expect(
        find.text('The Financial Reports page is not in the app yet.'),
        findsOneWidget,
      );
      await settleToasts(tester);
    });

    testWidgets('folds its app bar away on scrolling', (tester) async {
      api.balances = [
        for (var i = 1; i <= 8; i++)
          stockBalanceJson(id: 'bal-$i', warehouse: 'Store $i'),
      ];
      await openDetails(tester);

      await expectAppBarCollapsesOnEveryTab(tester);
    });

    testWidgets('says why it could not load, and tries again', (tester) async {
      api.failures[ApiEndpoints.itemDetails(itemId)] = 'Item not found.';
      await openDetails(tester);

      expect(find.text('Item not found.'), findsOneWidget);

      api.failures.clear();
      await tap(tester, find.text('Retry'));
      expect(find.text('SKU: IC-001-IS-001-001'), findsOneWidget);
    });

    testWidgets('a user who may not view reads nothing', (tester) async {
      await openDetails(tester, denied: {'item:view'});

      expect(find.text('SKU: IC-001-IS-001-001'), findsNothing);
      expect(_reads(api, ApiEndpoints.itemDetails(itemId)), isEmpty);
    });

    testWidgets('offers no changes to a user who may make none', (
      tester,
    ) async {
      await openDetails(
        tester,
        denied: {'item:update', 'item:delete', 'item:audit-view'},
      );

      expect(find.byTooltip('Open Actions'), findsNothing);
      expect(find.byTooltip('Edit Item'), findsNothing);
      await openTab(tester, 'Suppliers');
      expect(find.byTooltip('Link Supplier'), findsNothing);
      expect(find.byTooltip('Actions for Acme Traders'), findsNothing);
    });

    testWidgets('leaves out the tabs that do not apply', (tester) async {
      api.itemRecord = itemRecordJson(stock: false, serial: false);
      await openDetails(
        tester,
        denied: {'unit-of-measurement:view', 'uom-conversion:view'},
      );

      Finder tab(String title) =>
          find.descendant(of: find.byType(TabBar), matching: find.text(title));
      expect(tab('Overview'), findsOneWidget);
      expect(tab('Suppliers'), findsOneWidget);
      for (final title in const [
        'Stock',
        'Units',
        'Conversions',
        'Serial Numbers',
        'Batches',
      ]) {
        expect(tab(title), findsNothing, reason: title);
      }
      expect(_reads(api, ApiEndpoints.stockBalanceList), isEmpty);
      expect(_reads(api, ApiEndpoints.uomList), isEmpty);
    });

    testWidgets('the serial and batch pages are not there yet', (tester) async {
      api.itemRecord = itemRecordJson(batch: true);
      await openDetails(tester);

      await openTab(tester, 'Serial Numbers');
      expect(
        find.text('The Serial page is not in the app yet.'),
        findsOneWidget,
      );
      await openTab(tester, 'Batches');
      expect(
        find.text('The Batch page is not in the app yet.'),
        findsOneWidget,
      );
    });

    testWidgets('edits it, after asking', (tester) async {
      await openDetails(tester);

      await tapFabAction(tester, 'Edit Item');
      expect(find.text('Electronics (IC-001)'), findsOneWidget);
      expect(find.text('Notebooks'), findsWidgets);
      expect(find.text('New category'), findsNothing);
      await tester.enterText(_field('Item Name'), 'Work laptop');
      await openTab(tester, 'Type & Stock');
      await tap(tester, find.text('Active Status'));
      await _press(tester, _button('Save Changes'));
      expect(
        find.text('Are you sure you want to save changes to this item?'),
        findsOneWidget,
      );
      await _tapForToast(tester, _confirm('Save'));

      final write = api.writes.single;
      expect(write.method, 'PATCH');
      expect(write.endpoint, ApiEndpoints.itemUpdate(itemId));
      expect(write.data!['name'], 'Work laptop');
      expect(write.data!['is_active'], isFalse);
      expect(write.data!['purchase_uom'], 'uom-box');
      // What the record names by id alone goes back unchanged.
      expect(write.data!['weight_uom'], 'uom-kg');
      expect(write.data!['default_warehouse'], 'wh-1');
      expect(write.data!.keys, isNot(contains('company')));
      expect(find.text('Item details updated successfully.'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('a change of tracking changes the tabs', (tester) async {
      await openDetails(tester);

      api.itemRecord = itemRecordJson(serial: false);
      await tapFabAction(tester, 'Edit Item');
      await _press(tester, _button('Save Changes'));
      await _tapForToast(tester, _confirm('Save'));
      await settleToasts(tester);

      expect(find.text('Serial Numbers'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('deletes it after asking, and leaves', (tester) async {
      await openDetails(tester);

      await tapFabAction(tester, 'Delete Item');
      await _tapForToast(tester, _confirm('Delete'));

      expect(api.writes.single.endpoint, ApiEndpoints.itemDelete(itemId));
      expect(find.text('Item deleted successfully.'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('an inactive item is not offered for deleting', (tester) async {
      api.itemRecord = itemRecordJson(active: false);
      await openDetails(tester);

      await tap(tester, find.byTooltip('Open Actions'));

      expect(find.byTooltip('Edit Item'), findsOneWidget);
      expect(find.byTooltip('Delete Item'), findsNothing);
    });
  });

  group('the stock tab', () {
    testWidgets('adds up what is held, and where', (tester) async {
      await openDetails(tester);

      await openTab(tester, 'Stock');

      expect(find.text('15'), findsOneWidget); // On hand.
      expect(find.text('18,000.000'), findsWidgets);
      expect(find.text('Central Store'), findsOneWidget);
      expect(find.text('WH-01 · Bin A2'), findsNWidgets(2));
      expect(find.text('Quarantine'), findsWidgets);
      expect(_reads(api, ApiEndpoints.stockBalanceList).single.query, {
        'company_id': ownCompanyId,
        'item': itemId,
        'page': 1,
        'page_size': 200,
      });
    });

    testWidgets('says the stock balance page is not there yet', (tester) async {
      await openDetails(tester);
      await openTab(tester, 'Stock');

      await _tapForToast(tester, find.text('Central Store'));

      expect(
        find.text('The Stock Balance page is not in the app yet.'),
        findsOneWidget,
      );
      await settleToasts(tester);
    });

    testWidgets('says when it is nowhere', (tester) async {
      api.balances = [];
      await openDetails(tester);

      await openTab(tester, 'Stock');

      expect(
        find.text('This item is not currently stocked in any warehouse.'),
        findsOneWidget,
      );
    });

    testWidgets('shows a refusal and reads again on retry', (tester) async {
      api.failures[ApiEndpoints.stockBalanceList] = 'You may not see stock.';
      await openDetails(tester);
      await openTab(tester, 'Stock');

      expect(find.text('You may not see stock.'), findsOneWidget);

      api.failures.clear();
      await tap(tester, find.text('Retry'));
      expect(find.text('Central Store'), findsOneWidget);
    });
  });

  group('the suppliers tab', () {
    Future<void> openSuppliers(WidgetTester tester) async {
      await openDetails(tester);
      await openTab(tester, 'Suppliers');
    }

    testWidgets('lists them and searches', (tester) async {
      await openSuppliers(tester);

      expect(find.text('Acme Traders'), findsOneWidget);
      expect(find.text('Delta Supplies'), findsOneWidget);
      expect(find.text('Preferred'), findsOneWidget);
      expect(_rich('1250.50'), findsNWidgets(2));

      await _search(
        tester,
        _searchBox('Search by supplier, item or SKU...'),
        'delta',
      );
      expect(find.text('Acme Traders'), findsNothing);
      expect(
        _reads(api, ApiEndpoints.itemSuppliers(itemId)).last.query['search'],
        'delta',
      );
    });

    testWidgets('links a supplier', (tester) async {
      await openSuppliers(tester);

      await tap(tester, find.byTooltip('Link Supplier'));
      await _tapForToast(tester, _button('Link Supplier'));
      expect(find.text('Supplier is required.'), findsOneWidget);
      await settleToasts(tester);

      await _choose(tester, 'Select a supplier', 'Delta Supplies');
      await tester.enterText(_field('Supplier SKU'), 'D-1');
      await tester.enterText(_field('Last Purchase Price'), '99.5');
      await tester.enterText(_field('Lead Time (Days)'), '4');
      await _tapForToast(tester, _button('Link Supplier'));

      final write = api.writes.single;
      expect(write.endpoint, ApiEndpoints.itemAddSupplier(itemId));
      expect(write.data, {
        'item': itemId,
        'supplier': 'sup-2',
        'supplier_sku': 'D-1',
        'last_purchase_price': '99.5',
        'lead_time_days': 4,
        'is_preferred': false,
      });
      expect(find.text('Supplier linked successfully.'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('changes a link\'s terms', (tester) async {
      await openSuppliers(tester);

      await tap(tester, find.text('Delta Supplies'));
      expect(find.text('Supplier: Delta Supplies'), findsOneWidget);
      await tester.enterText(_field('Supplier SKU'), '');
      await _tapForToast(tester, _button('Save Changes'));

      final write = api.writes.single;
      expect(write.method, 'PATCH');
      expect(write.endpoint, ApiEndpoints.itemUpdateSupplier(itemId));
      expect(write.data!['link_id'], 'link-2');
      expect(write.data!['supplier_sku'], isNull);
      await settleToasts(tester);
    });

    testWidgets('makes one preferred', (tester) async {
      await openSuppliers(tester);

      await tap(tester, find.byTooltip('Actions for Acme Traders'));
      expect(find.text('Set as Preferred'), findsNothing);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();

      await tap(tester, find.byTooltip('Actions for Delta Supplies'));
      await _tapForToast(tester, find.text('Set as Preferred'));

      final write = api.writes.single;
      expect(write.endpoint, ApiEndpoints.itemPreferSupplier(itemId));
      expect(write.data, {'link_id': 'link-2'});
      expect(
        find.text('Set Delta Supplies as preferred supplier.'),
        findsOneWidget,
      );
      await settleToasts(tester);
    });

    testWidgets('removes one after asking', (tester) async {
      await openSuppliers(tester);

      await tap(tester, find.byTooltip('Actions for Delta Supplies'));
      await tap(tester, find.text('Remove Supplier'));
      await _tapForToast(tester, _confirm('Delete'));

      final write = api.writes.single;
      expect(write.method, 'DELETE');
      expect(
        write.endpoint,
        '${ApiEndpoints.itemRemoveSupplier(itemId)}?link_id=link-2',
      );
      await settleToasts(tester);
    });
  });

  group('the unit tabs', () {
    testWidgets('list, create and delete the company\'s units', (tester) async {
      await openDetails(tester);
      await openTab(tester, 'Units');

      expect(find.text('Kilogram'), findsOneWidget);
      await tap(tester, find.byTooltip('Actions for Metre'));
      await tap(tester, find.text('Delete'));
      await _tapForToast(tester, _confirm('Delete'));
      expect(api.writes.single.endpoint, ApiEndpoints.uomDelete('uom-2'));
      await settleToasts(tester);

      await tapFabAction(tester, 'Create UOM');
      await tester.enterText(_field('UOM Name'), 'Litre');
      await tester.enterText(_field('Symbol'), 'L');
      await _tapForToast(tester, _button('Create UOM'));
      await settleToasts(tester);
      expect(api.writes.last.endpoint, ApiEndpoints.uomCreate);
      expect(api.writes.last.data!['company'], ownCompanyId);
      expect(
        find.text('opened ${AppRoutes.unitOfMeasurementDetails} uom-9'),
        findsOneWidget,
      );
    });

    testWidgets('search the units', (tester) async {
      await openDetails(tester);
      await openTab(tester, 'Units');

      await _search(tester, _searchBox('Search by name or symbol...'), 'metr');

      expect(find.text('Kilogram'), findsNothing);
      expect(find.text('Metre'), findsOneWidget);
    });

    testWidgets('list the company\'s conversions and open one', (tester) async {
      await openDetails(tester);
      await openTab(tester, 'Conversions');

      final read = _reads(api, ApiEndpoints.uomConversionList).last;
      expect(read.query['company_id'], ownCompanyId);
      expect(_rich('→'), findsWidgets);
      await tap(tester, _rich('→').first);
      expect(_rich('opened ${AppRoutes.uomConversionDetails}'), findsOneWidget);
    });
  });
}
