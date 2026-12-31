import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/inventoryManagement/item_category_details_screen.dart';
import 'package:nexora/screens/inventoryManagement/item_category_screen.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';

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

Iterable<ApiCall> _reads(FakeItemCategoryApi api, String endpoint) =>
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

/// Brings [finder] into view in the form sheet and taps it.
Future<void> _press(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tap(tester, finder);
}

void main() {
  late FakeItemCategoryApi api;

  setUp(() => api = FakeItemCategoryApi());

  Future<void> openList(
    WidgetTester tester, {
    Set<String> denied = const {},
    FakeDownloadManager? downloads,
  }) => openUomPage(
    tester,
    api,
    const ItemCategoryScreen(),
    denied: denied,
    downloads: downloads,
  );

  Future<void> openDetails(
    WidgetTester tester, {
    String id = categoryId,
    Set<String> denied = const {},
  }) => openUomPage(
    tester,
    api,
    ItemCategoryDetailsScreen(id: id),
    denied: denied,
  );

  Map<String, dynamic> lastListQuery() =>
      _reads(api, ApiEndpoints.itemCategoryList).last.query;

  group('the list', () {
    testWidgets('shows the own company\'s categories with their accounts', (
      tester,
    ) async {
      await openList(tester);

      expect(find.text('Item Category'), findsOneWidget);
      expect(find.text('IC-001'), findsOneWidget);
      expect(find.text('Electronics'), findsOneWidget);
      expect(find.text('IC-001-001'), findsOneWidget);
      expect(find.text('Laptops'), findsOneWidget);
      expect(find.text('Active'), findsOneWidget);
      expect(find.text('Inactive'), findsOneWidget);
      expect(_rich('Weighted Average'), findsOneWidget);
      expect(_rich('Stock on hand'), findsOneWidget);
      expect(_rich('Cost of goods'), findsOneWidget);
      expect(_rich('20'), findsOneWidget);
      expect(lastListQuery()['company_id'], ownCompanyId);
      expect(lastListQuery()['page'], 1);
    });

    testWidgets('searches by name or code', (tester) async {
      await openList(tester);

      await _search(tester, _searchBox('Search by name or code...'), 'lapt');

      expect(lastListQuery()['search'], 'lapt');
      expect(find.text('Laptops'), findsOneWidget);
      expect(find.text('Electronics'), findsNothing);

      await _search(tester, _searchBox('Search by name or code...'), 'zzz');
      expect(find.text('No categories match this search.'), findsOneWidget);
    });

    testWidgets('filters by parent, method and status, and resets', (
      tester,
    ) async {
      await openList(tester);
      await tap(tester, find.byTooltip('Filters'));

      await _choose(tester, 'All Parents', 'Electronics (IC-001)');
      expect(lastListQuery()['parent_id'], categoryId);
      expect(find.text('Laptops'), findsOneWidget);

      await _choose(tester, 'All Methods', 'FIFO');
      expect(lastListQuery()['valuation_method'], 'FIFO');

      await _choose(tester, 'All Statuses', 'Active');
      expect(lastListQuery()['is_active'], 'true');
      expect(find.text('Laptops'), findsNothing);

      await tap(tester, find.text('Reset Filters'));
      expect(
        lastListQuery().keys,
        isNot(
          anyOf(
            contains('parent_id'),
            contains('valuation_method'),
            contains('is_active'),
          ),
        ),
      );
      expect(find.text('Laptops'), findsOneWidget);
    });

    testWidgets('says when the company has no categories', (tester) async {
      api.rows = [];
      await openList(tester);

      expect(find.text('No Item Categories Found.'), findsOneWidget);
    });

    testWidgets('shows the server\'s refusal and reads again on retry', (
      tester,
    ) async {
      api.failures[ApiEndpoints.itemCategoryList] = 'Categories are down.';
      await openList(tester);

      expect(find.text('Categories are down.'), findsOneWidget);

      api.failures.clear();
      await tap(tester, find.text('Retry'));
      expect(find.text('Electronics'), findsOneWidget);
    });

    testWidgets('a card opens the category, and the list reads again after', (
      tester,
    ) async {
      await openList(tester);

      await tap(tester, find.text('Electronics'));
      expect(
        find.text('opened ${AppRoutes.itemCategoryDetails} $categoryId'),
        findsOneWidget,
      );

      api.rows = [categoryJson(name: 'Electrical')];
      AppRoutes.navigatorKey.currentState!.pop();
      await tester.pumpAndSettle();
      expect(find.text('Electrical'), findsOneWidget);
    });

    testWidgets('a user who may not view sees nothing and no actions', (
      tester,
    ) async {
      await openList(tester, denied: {'view'});

      expect(find.text('Electronics'), findsNothing);
      expect(find.byTooltip('Category Analytics'), findsNothing);
      expect(find.byTooltip('Export'), findsNothing);
      expect(find.byTooltip('Bulk'), findsNothing);
      expect(find.byTooltip('Open Actions'), findsNothing);
      expect(_reads(api, ApiEndpoints.itemCategoryList), isEmpty);
    });

    testWidgets('offers only what the user may do', (tester) async {
      await openList(
        tester,
        denied: {'create', 'delete', 'audit-view', 'audit-view-model'},
      );

      expect(find.text('Electronics'), findsOneWidget);
      expect(find.byTooltip('Actions for Electronics'), findsNothing);
      expect(find.byTooltip('Open Actions'), findsNothing);
      expect(find.byTooltip('Create Category'), findsNothing);
      expect(find.byTooltip('View All History'), findsNothing);
    });

    testWidgets('deletes from the card menu after asking', (tester) async {
      await openList(tester);

      await tap(tester, find.byTooltip('Actions for Laptops'));
      await tap(tester, find.text('Delete'));
      expect(
        find.text('Are you sure you want to delete "Laptops"?'),
        findsOneWidget,
      );
      await tap(tester, find.text('Cancel'));
      expect(api.writes, isEmpty);

      await tap(tester, find.byTooltip('Actions for Laptops'));
      await tap(tester, find.text('Delete'));
      api.rows = [categoryJson()];
      await _tapForToast(tester, _confirm('Delete'));

      expect(
        api.writes.single.endpoint,
        ApiEndpoints.itemCategoryDelete(childCategoryId),
      );
      expect(find.text('Item Category deleted successfully.'), findsOneWidget);
      expect(find.text('Laptops'), findsNothing);
      await settleToasts(tester);
    });

    testWidgets('a category in use stays, with the reason', (tester) async {
      api.failures[ApiEndpoints.itemCategoryDelete(categoryId)] =
          "Cannot delete category 'Electronics'. It has child categories.";
      await openList(tester);

      await tap(tester, find.byTooltip('Actions for Electronics'));
      await tap(tester, find.text('Delete'));
      await _tapForToast(tester, _confirm('Delete'));

      expect(find.textContaining('has child categories'), findsOneWidget);
      expect(find.text('Electronics'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('opens one category\'s history, and all of them', (
      tester,
    ) async {
      await openList(tester);

      await tap(tester, find.byTooltip('Actions for Electronics'));
      await tap(tester, find.text('View History'));
      expect(find.text('Item Category History'), findsOneWidget);
      expect(
        _reads(api, ApiEndpoints.itemCategoryHistoryById(categoryId)),
        hasLength(1),
      );
      await tap(tester, find.byTooltip('Close').first);

      await tapFabAction(tester, 'View All History');
      expect(_reads(api, ApiEndpoints.itemCategoryHistory), hasLength(1));
    });
  });

  group('the analytics', () {
    testWidgets('shows the counts and the fullest categories first', (
      tester,
    ) async {
      await openList(tester);

      await tap(tester, find.byTooltip('Category Analytics'));

      expect(find.text('Category Analytics'), findsOneWidget);
      for (final text in [
        'Total Categories',
        'Total Active Items',
        '1,500',
        'Stock Items',
        '14',
        '2 service',
        'Producible / Tools',
        '4 / 1',
        'Items per Category',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      expect(
        tester.getTopLeft(find.text('Electronics').last).dy,
        lessThan(tester.getTopLeft(find.text('Laptops').last).dy),
      );
      final bars = tester
          .widgetList<LinearProgressIndicator>(
            find.byType(LinearProgressIndicator),
          )
          .map((bar) => bar.value);
      expect(bars, [1.0, 0.25]);
      for (final endpoint in [
        ApiEndpoints.itemCategorySummary,
        ApiEndpoints.itemTypeDistribution,
      ]) {
        expect(_reads(api, endpoint).single.query['company_id'], ownCompanyId);
      }
    });

    testWidgets('shows nothing counted when items may not be read', (
      tester,
    ) async {
      api.failures[ApiEndpoints.itemCategorySummary] = 'Not allowed.';
      api.failures[ApiEndpoints.itemTypeDistribution] = 'Not allowed.';
      await openList(tester);

      await tap(tester, find.byTooltip('Category Analytics'));

      expect(find.text('Nothing to chart yet.'), findsOneWidget);
      expect(find.text('0 service'), findsOneWidget);
      expect(find.text('Not allowed.'), findsNothing);
    });

    testWidgets('totals the categories when only the item counts are refused', (
      tester,
    ) async {
      api.failures[ApiEndpoints.itemTypeDistribution] = 'Not allowed.';
      await openList(tester);

      await tap(tester, find.byTooltip('Category Analytics'));

      expect(find.text('15'), findsOneWidget);
    });
  });

  group('creating', () {
    Future<void> openCreate(WidgetTester tester) async {
      await openList(tester);
      await tapFabAction(tester, 'Create Category');
    }

    testWidgets('sends every field, then opens the category', (tester) async {
      await openCreate(tester);

      await tester.enterText(_field('Name'), '  Stationery  ');
      await _choose(tester, 'No parent category', 'Furniture (IC-002)');
      await _choose(tester, 'Not set', 'Stock on hand (1100)');
      await tester.enterText(_field('Category Priority'), '35');
      await _press(tester, _button('Create Category'));

      final write = api.writes.single;
      expect(write.method, 'POST');
      expect(write.endpoint, ApiEndpoints.itemCategoryCreate);
      expect(write.data, {
        'company': ownCompanyId,
        'name': 'Stationery',
        'parent': 'cat-3',
        'valuation_method': 'WEIGHTED_AVG',
        'inventory_account': inventoryAccountId,
        'cogs_account': null,
        'adjustment_account': null,
        'wip_account': null,
        'direct_cost_account': null,
        'is_active': true,
        'category_priority': 35,
      });
      expect(
        find.text('opened ${AppRoutes.itemCategoryDetails} cat-9'),
        findsOneWidget,
      );
      await settleToasts(tester);
    });

    testWidgets('reads the accounts only when one is opened, and searches '
        'them by the server\'s own parameter', (tester) async {
      await openCreate(tester);
      Iterable<ApiCall> accountReads() => _reads(
        api,
        ApiEndpoints.itemCategoryUtils,
      ).where((c) => c.query['accounts'] == 'true');
      expect(accountReads(), isEmpty);

      await _press(tester, find.text('Not set').first);
      expect(accountReads(), hasLength(1));
      expect(accountReads().single.query['company_id'], ownCompanyId);

      await tester.enterText(
        find.descendant(
          of: find.byWidgetPredicate(
            (w) =>
                w is TextField &&
                w.decoration?.hintText == 'Search inventory account',
          ),
          matching: find.byType(EditableText),
        ),
        'goods',
      );
      await tester.pump(const Duration(milliseconds: 900));
      await tester.pumpAndSettle();
      expect(accountReads().last.query['account_search'], 'goods');
    });

    testWidgets('starts from the list\'s filters, at priority 10', (
      tester,
    ) async {
      await openList(tester);
      await tap(tester, find.byTooltip('Filters'));
      await _choose(tester, 'All Parents', 'Electronics (IC-001)');
      await _choose(tester, 'All Methods', 'FIFO');
      await _choose(tester, 'All Statuses', 'Inactive');
      // Close the drawer.
      await tester.tapAt(const Offset(5, 500));
      await tester.pumpAndSettle();

      await tapFabAction(tester, 'Create Category');
      await tester.enterText(_field('Name'), 'Tablets');
      await _press(tester, _button('Create Category'));

      final body = api.writes.single.data!;
      expect(body['parent'], categoryId);
      expect(body['valuation_method'], 'FIFO');
      expect(body['is_active'], isFalse);
      expect(body['category_priority'], 10);
      await settleToasts(tester);
    });

    testWidgets('needs a name', (tester) async {
      await openCreate(tester);
      await tester.enterText(_field('Name'), '   ');
      await _tapForToast(tester, _button('Create Category'));

      expect(find.text('Name is required.'), findsOneWidget);
      expect(api.writes, isEmpty);
      await settleToasts(tester);
    });

    testWidgets('picks the valuation method on a segmented control', (
      tester,
    ) async {
      await openCreate(tester);
      await tester.enterText(_field('Name'), 'Tablets');
      await _press(tester, find.text('FIFO'));
      await _press(tester, _button('Create Category'));

      expect(api.writes.single.data!['valuation_method'], 'FIFO');
      await settleToasts(tester);
    });

    testWidgets('keeps the form open and says why the server refused', (
      tester,
    ) async {
      api.failures[ApiEndpoints.itemCategoryCreate] =
          'Validation error: parent: Parent category must belong to the same '
          'company.';
      await openCreate(tester);
      await tester.enterText(_field('Name'), 'Tablets');
      await _tapForToast(tester, _button('Create Category'));

      expect(find.textContaining('must belong to the same'), findsOneWidget);
      expect(_button('Create Category'), findsOneWidget);
      await settleToasts(tester);
    });
  });

  group('export', () {
    for (final (label, segment, extension) in const [
      ('Export PDF', 'pdf', 'pdf'),
      ('Export Excel', 'excel', 'xlsx'),
    ]) {
      testWidgets('$label saves the company\'s report', (tester) async {
        final downloads = FakeDownloadManager();
        await openList(tester, downloads: downloads);

        await tap(tester, find.byTooltip('Export'));
        await _tapForToast(tester, find.text(label));

        final saved = downloads.downloads.single;
        expect(
          saved.url,
          'erp:/inventory-management/reports/item-category/$segment/'
          '?company_id=$ownCompanyId',
        );
        expect(saved.fileName, startsWith('ItemCategories_'));
        expect(saved.fileName, endsWith('.$extension'));
        await settleToasts(tester);
      });
    }

    testWidgets('needs the inventory reports export permission', (
      tester,
    ) async {
      await openList(tester, denied: {'inventory-reports:export'});

      expect(find.byTooltip('Export'), findsNothing);
      expect(find.byTooltip('Bulk'), findsOneWidget);
    });
  });

  group('bulk upload', () {
    testWidgets('downloads a template for the company', (tester) async {
      final downloads = FakeDownloadManager();
      await openList(tester, downloads: downloads);

      await tap(tester, find.byTooltip('Bulk'));
      await tap(tester, find.text('Bulk Upload'));

      expect(find.text('Bulk Upload Item Category'), findsOneWidget);
      expect(_rich('Create item categories for Tanvir'), findsOneWidget);
      expect(find.text('One row per category.'), findsOneWidget);

      await _tapForToast(tester, find.text('Download Excel Template'));
      expect(
        downloads.downloads.single.url,
        startsWith(
          'erp:/inventory-management/item-category/bulk/template/excel/?',
        ),
      );
      expect(
        downloads.downloads.single.fileName,
        'item_category_bulk_upload_template.xlsx',
      );
      await settleToasts(tester);
    });

    testWidgets('without any upload permission only the history is offered', (
      tester,
    ) async {
      await openList(
        tester,
        denied: {'bulk-upload-excel', 'bulk-upload-csv', 'bulk-upload-json'},
      );

      await tap(tester, find.byTooltip('Bulk'));
      expect(find.text('Bulk Upload'), findsNothing);
      await tap(tester, find.text('Upload History'));
      expect(find.text('Item Category Bulk Upload History'), findsOneWidget);
    });
  });

  group('the record page', () {
    testWidgets('shows the category and its accounts', (tester) async {
      await openDetails(tester);

      expect(find.text('Electronics'), findsWidgets);
      for (final text in [
        'IC-001',
        'Tanvir Ltd',
        'Weighted Average',
        'Stock on hand',
        'Cost of goods',
        '20',
        'Active',
        '1',
      ]) {
        expect(find.text(text), findsWidgets, reason: text);
      }
      // Each account has a row, set or not.
      for (final label in [
        'Inventory Account',
        'COGS Account',
        'Adjustment Account',
        'WIP Account',
        'Direct Cost Account',
      ]) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      // No parent and three accounts not set.
      expect(find.text('—'), findsNWidgets(4));
    });

    testWidgets('folds its app bar away on scrolling', (tester) async {
      api.subs = [for (var i = 1; i <= 12; i++) subCategoryJson(i)];
      api.items = [
        for (var i = 1; i <= 8; i++) itemJson(id: 'item-$i', sku: 'SKU-$i'),
      ];
      await openDetails(tester);

      await expectAppBarCollapsesOnEveryTab(tester);
    });

    testWidgets('says why it could not load, and tries again', (tester) async {
      api.failures[ApiEndpoints.itemCategoryDetails(categoryId)] =
          'Item category not found.';
      await openDetails(tester);

      expect(find.text('Item category not found.'), findsOneWidget);

      api.failures.clear();
      await tap(tester, find.text('Retry'));
      expect(find.text('Category Specifications'), findsOneWidget);
    });

    testWidgets('a user who may not view reads nothing', (tester) async {
      await openDetails(tester, denied: {'view'});

      expect(find.text('Category Specifications'), findsNothing);
      expect(
        _reads(api, ApiEndpoints.itemCategoryDetails(categoryId)),
        isEmpty,
      );
    });

    testWidgets('offers only what the user may do', (tester) async {
      await openDetails(tester, denied: {'update', 'delete', 'audit-view'});

      expect(find.byTooltip('Open Actions'), findsNothing);
      expect(find.byTooltip('Edit Category'), findsNothing);
      await openTab(tester, 'Subcategories');
      expect(find.byTooltip('Create Subcategory'), findsNothing);
      await openTab(tester, 'Items');
      expect(find.byTooltip('Create Item'), findsNothing);
    });

    testWidgets('opens its history', (tester) async {
      await openDetails(tester);

      await tapFabAction(tester, 'Audit History');

      expect(find.text('Item Category History'), findsOneWidget);
    });

    testWidgets('deletes and leaves the page', (tester) async {
      await openList(tester);
      AppRoutes.navigatorKey.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => const ItemCategoryDetailsScreen(id: categoryId),
        ),
      );
      await tester.pumpAndSettle();

      await tapFabAction(tester, 'Delete Category');
      await _tapForToast(tester, _confirm('Delete'));
      await tester.pumpAndSettle();

      expect(
        api.writes.single.endpoint,
        ApiEndpoints.itemCategoryDelete(categoryId),
      );
      expect(find.byType(ItemCategoryDetailsScreen), findsNothing);
      await settleToasts(tester);
    });

    testWidgets('stays when the server will not delete it', (tester) async {
      api.failures[ApiEndpoints.itemCategoryDelete(categoryId)] =
          'Cannot delete this category. It is referenced by other records.';
      await openDetails(tester);

      await tapFabAction(tester, 'Delete Category');
      await _tapForToast(tester, _confirm('Delete'));

      expect(find.textContaining('is referenced by'), findsOneWidget);
      expect(find.text('Category Specifications'), findsOneWidget);
      await settleToasts(tester);
    });
  });

  group('editing', () {
    Future<void> openEdit(WidgetTester tester, {String id = categoryId}) async {
      await openDetails(tester, id: id);
      await tapFabAction(tester, 'Edit Category');
    }

    testWidgets('starts from the record and sends it whole, unasked', (
      tester,
    ) async {
      await openEdit(tester);

      expect(find.text('Stock on hand'), findsWidgets);
      await tester.enterText(_field('Name'), 'Electrical');
      await _press(tester, find.byType(Switch));
      await _press(tester, _button('Save Changes'));

      final write = api.writes.single;
      expect(write.method, 'PATCH');
      expect(write.endpoint, ApiEndpoints.itemCategoryUpdate(categoryId));
      expect(write.data, {
        'name': 'Electrical',
        'parent': null,
        'valuation_method': 'WEIGHTED_AVG',
        'inventory_account': inventoryAccountId,
        'cogs_account': cogsAccountId,
        'adjustment_account': null,
        'wip_account': null,
        'direct_cost_account': null,
        'is_active': false,
        'category_priority': 20,
      });
      await settleToasts(tester);
    });

    testWidgets('does not offer the category as its own parent', (
      tester,
    ) async {
      await openEdit(tester);

      await _press(tester, find.text('No parent category'));

      expect(find.text('Electronics (IC-001)'), findsNothing);
      expect(find.text('Furniture (IC-002)'), findsOneWidget);
    });

    testWidgets('a parent and an account can be taken away', (tester) async {
      api.record = childCategoryJson();
      await openEdit(tester, id: childCategoryId);

      expect(find.text('Electronics (IC-001)'), findsOneWidget);
      await _press(tester, find.byTooltip('Clear').first);
      await _press(tester, _button('Save Changes'));

      expect(api.writes.single.data!['parent'], isNull);
      expect(api.writes.single.data!['valuation_method'], 'FIFO');
      await settleToasts(tester);
    });

    testWidgets('keeps the form open and says why the server refused', (
      tester,
    ) async {
      api.failures[ApiEndpoints.itemCategoryUpdate(categoryId)] =
          'Circular reference detected in parent hierarchy.';
      await openEdit(tester);
      await _tapForToast(tester, _button('Save Changes'));

      expect(find.textContaining('Circular reference'), findsOneWidget);
      expect(_button('Save Changes'), findsOneWidget);
      await settleToasts(tester);
    });
  });

  group('the sub-categories tab', () {
    Future<void> openSubs(WidgetTester tester) async {
      await openDetails(tester);
      await openTab(tester, 'Subcategories');
    }

    testWidgets('lists the category\'s own', (tester) async {
      await openSubs(tester);

      expect(find.text('IC-001-IS-001'), findsOneWidget);
      expect(find.text('Notebooks'), findsOneWidget);
      final query = _reads(
        api,
        ApiEndpoints.itemCategorySubCategories,
      ).last.query;
      expect(query['company_id'], ownCompanyId);
      expect(query['category_id'], categoryId);
    });

    testWidgets('searches them, and clears the search', (tester) async {
      await openSubs(tester);
      final box = _searchBox('Search by name or code...');

      await _search(tester, box, 'zzz');
      expect(
        _reads(
          api,
          ApiEndpoints.itemCategorySubCategories,
        ).last.query['search'],
        'zzz',
      );
      expect(find.text('Nothing matches this search.'), findsOneWidget);

      await tap(tester, find.byTooltip('Clear search'));
      await tester.pump(const Duration(milliseconds: 900));
      await tester.pumpAndSettle();
      expect(find.text('Notebooks'), findsOneWidget);
    });

    testWidgets('says when there are none', (tester) async {
      api.subs = [];
      await openSubs(tester);

      expect(find.text('No Item Subcategories Found.'), findsOneWidget);
    });

    testWidgets('shows the refusal and reads again on retry', (tester) async {
      api.failures[ApiEndpoints.itemCategorySubCategories] =
          'Sub categories are down.';
      await openSubs(tester);

      expect(find.text('Sub categories are down.'), findsOneWidget);

      api.failures.clear();
      await tap(tester, find.text('Retry'));
      expect(find.text('Notebooks'), findsOneWidget);
    });

    testWidgets('a row opens the sub-category, and reads again after', (
      tester,
    ) async {
      await openSubs(tester);

      await tap(tester, find.text('Notebooks'));
      expect(
        find.text('opened ${AppRoutes.itemSubCategoryDetails} sub-1'),
        findsOneWidget,
      );

      api.subs = [subCategoryJson(1, name: 'Ultrabooks')];
      AppRoutes.navigatorKey.currentState!.pop();
      await tester.pumpAndSettle();
      expect(find.text('Ultrabooks'), findsOneWidget);
    });

    testWidgets('creates one under this category, then opens it', (
      tester,
    ) async {
      await openSubs(tester);

      await tap(tester, find.byTooltip('Create Subcategory'));
      expect(find.text('Electronics (IC-001)'), findsOneWidget);
      await tester.enterText(_field('Subcategory Name'), '  Tablets  ');
      await _press(tester, _button('Create Subcategory'));

      final write = api.writes.single;
      expect(write.method, 'POST');
      expect(write.endpoint, ApiEndpoints.itemSubCategoryCreate);
      expect(write.data, {'category': categoryId, 'name': 'Tablets'});
      expect(
        find.text('opened ${AppRoutes.itemSubCategoryDetails} sub-9'),
        findsOneWidget,
      );
      await settleToasts(tester);
    });
  });

  group('the items tab', () {
    Future<void> openItems(WidgetTester tester) async {
      await openDetails(tester);
      await openTab(tester, 'Items');
    }

    testWidgets('shows what each item is and how it is kept', (tester) async {
      await openItems(tester);

      expect(find.text('SKU-001'), findsOneWidget);
      expect(find.text('Office laptop'), findsOneWidget);
      expect(find.text('Notebooks'), findsOneWidget);
      expect(_rich('Piece (pc)'), findsOneWidget);
      expect(_rich('Stock, Tool'), findsOneWidget);
      expect(_rich('5.000 / 10.000'), findsOneWidget);
      expect(_rich('Serial'), findsWidgets);
      final query = _reads(api, ApiEndpoints.itemCategoryItems).last.query;
      expect(query['category_id'], categoryId);
    });

    testWidgets('searches by name or SKU', (tester) async {
      await openItems(tester);

      await _search(tester, _searchBox('Search by name or SKU...'), 'sku-001');

      expect(
        _reads(api, ApiEndpoints.itemCategoryItems).last.query['search'],
        'sku-001',
      );
      expect(find.text('Office laptop'), findsOneWidget);
    });

    testWidgets('reads the next page as the end comes near', (tester) async {
      api.items = [
        for (var i = 1; i <= 35; i++)
          itemJson(id: 'item-$i', sku: 'SKU-$i', name: 'Item number $i'),
      ];
      await openItems(tester);
      tester.view.physicalSize = const Size(420, 800);
      await tester.pumpAndSettle();

      for (var i = 0; i < 20; i++) {
        if (find.text('Item number 35').evaluate().isNotEmpty) break;
        await tester.drag(find.byType(TabBarView), const Offset(0, -900));
        await tester.pumpAndSettle();
      }

      expect(find.text('Item number 35'), findsOneWidget);
      expect(
        _reads(api, ApiEndpoints.itemCategoryItems).map((c) => c.query['page']),
        [1, 2],
      );
    });

    testWidgets('says when there are none', (tester) async {
      api.items = [];
      await openItems(tester);

      expect(find.text('No Items Found.'), findsOneWidget);
    });

    testWidgets('makes an item already in the category', (tester) async {
      api = FakeItemApi();
      await openItems(tester);

      await tap(tester, find.byTooltip('Create Item'));
      await _choose(tester, 'Select sub category', 'Notebooks (IC-001-IS-001)');
      await tester.enterText(_field('Item Name'), 'Dock');
      await _choose(tester, 'Select base UoM', 'Piece (pc)');
      await openTab(tester, 'Type & Stock');
      await tap(tester, find.text('Tool'));
      await _press(tester, _button('Create Item'));

      expect(api.writes.single.endpoint, ApiEndpoints.itemCreate);
      expect(api.writes.single.data!['sub_category'], 'sub-1');
      expect(
        find.text('opened ${AppRoutes.itemDetails} item-9'),
        findsOneWidget,
      );
      await settleToasts(tester);
    });
  });
}
