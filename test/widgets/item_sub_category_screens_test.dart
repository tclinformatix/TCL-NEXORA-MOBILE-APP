import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/inventoryManagement/item_sub_category_details_screen.dart';
import 'package:nexora/screens/inventoryManagement/item_sub_category_screen.dart';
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

Iterable<ApiCall> _reads(FakeItemSubCategoryApi api, String endpoint) =>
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
  late FakeItemSubCategoryApi api;

  setUp(() => api = FakeItemSubCategoryApi());

  Future<void> openList(
    WidgetTester tester, {
    Set<String> denied = const {},
    FakeDownloadManager? downloads,
  }) => openUomPage(
    tester,
    api,
    const ItemSubCategoryScreen(),
    denied: denied,
    downloads: downloads,
  );

  Future<void> openDetails(
    WidgetTester tester, {
    Set<String> denied = const {},
  }) => openUomPage(
    tester,
    api,
    const ItemSubCategoryDetailsScreen(id: subCategoryId),
    denied: denied,
  );

  Map<String, dynamic> lastListQuery() =>
      _reads(api, ApiEndpoints.itemSubCategoryList).last.query;

  group('the list', () {
    testWidgets('shows the own company\'s sub-categories', (tester) async {
      await openList(tester);

      expect(find.text('Item Sub Category'), findsOneWidget);
      expect(find.text('IC-001-IS-001'), findsOneWidget);
      expect(find.text('Notebooks'), findsOneWidget);
      expect(find.text('Chairs'), findsOneWidget);
      expect(_rich('Electronics'), findsOneWidget);
      expect(_rich('Furniture'), findsOneWidget);
      expect(lastListQuery()['company_id'], ownCompanyId);
      expect(lastListQuery()['page'], 1);
    });

    testWidgets('searches by name or code', (tester) async {
      await openList(tester);
      final box = _searchBox('Search by name or code...');

      await _search(tester, box, 'chai');

      expect(lastListQuery()['search'], 'chai');
      expect(find.text('Chairs'), findsOneWidget);
      expect(find.text('Notebooks'), findsNothing);

      await _search(tester, box, 'zzz');
      expect(find.text('No subcategories match this search.'), findsOneWidget);
    });

    testWidgets('filters by category, and resets', (tester) async {
      await openList(tester);
      await tap(tester, find.byTooltip('Filters'));

      await _choose(tester, 'All Categories', 'Furniture (IC-002)');
      expect(lastListQuery()['category_id'], 'cat-3');
      expect(find.text('Notebooks'), findsNothing);

      await tap(tester, find.text('Reset Filters'));
      expect(lastListQuery().keys, isNot(contains('category_id')));
      expect(find.text('Notebooks'), findsOneWidget);
    });

    testWidgets('says when the company has none', (tester) async {
      api.subRows = [];
      await openList(tester);

      expect(find.text('No Item Subcategories Found.'), findsOneWidget);
    });

    testWidgets('shows the server\'s refusal and reads again on retry', (
      tester,
    ) async {
      api.failures[ApiEndpoints.itemSubCategoryList] = 'Sub lists are down.';
      await openList(tester);

      expect(find.text('Sub lists are down.'), findsOneWidget);

      api.failures.clear();
      await tap(tester, find.text('Retry'));
      expect(find.text('Notebooks'), findsOneWidget);
    });

    testWidgets('a card opens the sub-category, and the list reads again', (
      tester,
    ) async {
      await openList(tester);

      await tap(tester, find.text('Notebooks'));
      expect(
        find.text('opened ${AppRoutes.itemSubCategoryDetails} $subCategoryId'),
        findsOneWidget,
      );

      api.subRows = [subCategoryRowJson(name: 'Ultrabooks')];
      AppRoutes.navigatorKey.currentState!.pop();
      await tester.pumpAndSettle();
      expect(find.text('Ultrabooks'), findsOneWidget);
    });

    testWidgets('a user who may not view sees nothing and no actions', (
      tester,
    ) async {
      await openList(tester, denied: {'view'});

      expect(find.text('Notebooks'), findsNothing);
      expect(find.byTooltip('Catalogue Analytics'), findsNothing);
      expect(find.byTooltip('Export'), findsNothing);
      expect(find.byTooltip('Bulk'), findsNothing);
      expect(find.byTooltip('Open Actions'), findsNothing);
      expect(_reads(api, ApiEndpoints.itemSubCategoryList), isEmpty);
    });

    testWidgets('offers only what the user may do', (tester) async {
      await openList(
        tester,
        denied: {'create', 'delete', 'audit-view', 'audit-view-model'},
      );

      expect(find.text('Notebooks'), findsOneWidget);
      expect(find.byTooltip('Actions for Notebooks'), findsNothing);
      expect(find.byTooltip('Create Subcategory'), findsNothing);
      expect(find.byTooltip('View All History'), findsNothing);
    });

    testWidgets('deletes from the card menu after asking', (tester) async {
      await openList(tester);

      await tap(tester, find.byTooltip('Actions for Chairs'));
      await tap(tester, find.text('Delete'));
      expect(
        find.text('Are you sure you want to delete "Chairs"?'),
        findsOneWidget,
      );
      await tap(tester, find.text('Cancel'));
      expect(api.writes, isEmpty);

      await tap(tester, find.byTooltip('Actions for Chairs'));
      await tap(tester, find.text('Delete'));
      api.subRows = [subCategoryRowJson()];
      await _tapForToast(tester, _confirm('Delete'));

      expect(
        api.writes.single.endpoint,
        ApiEndpoints.itemSubCategoryDelete('sub-2'),
      );
      expect(
        find.text('Item Sub-Category deleted successfully.'),
        findsOneWidget,
      );
      expect(find.text('Chairs'), findsNothing);
      await settleToasts(tester);
    });

    testWidgets('one with items stays, with the reason', (tester) async {
      api.failures[ApiEndpoints.itemSubCategoryDelete(subCategoryId)] =
          "Cannot delete sub-category 'Notebooks'. It has associated items.";
      await openList(tester);

      await tap(tester, find.byTooltip('Actions for Notebooks'));
      await tap(tester, find.text('Delete'));
      await _tapForToast(tester, _confirm('Delete'));

      expect(find.textContaining('has associated items'), findsOneWidget);
      expect(find.text('Notebooks'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('opens one sub-category\'s history, and all of them', (
      tester,
    ) async {
      await openList(tester);

      await tap(tester, find.byTooltip('Actions for Notebooks'));
      await tap(tester, find.text('View History'));
      expect(find.text('Item Subcategory History'), findsOneWidget);
      expect(
        _reads(api, ApiEndpoints.itemSubCategoryHistoryById(subCategoryId)),
        hasLength(1),
      );
      await tap(tester, find.byTooltip('Close').first);

      await tapFabAction(tester, 'View All History');
      expect(_reads(api, ApiEndpoints.itemSubCategoryHistory), hasLength(1));
    });

    testWidgets('opens the catalogue\'s figures', (tester) async {
      await openList(tester);

      await tap(tester, find.byTooltip('Catalogue Analytics'));

      expect(find.text('Catalogue Analytics'), findsOneWidget);
      expect(find.text('Total Categories'), findsOneWidget);
      expect(find.text('1,500'), findsOneWidget);
      expect(_reads(api, ApiEndpoints.itemCategorySummary).single.query, {
        'company_id': ownCompanyId,
      });
    });
  });

  group('creating', () {
    Future<void> openCreate(WidgetTester tester) async {
      await openList(tester);
      await tapFabAction(tester, 'Create Subcategory');
    }

    testWidgets('sends the name and category, then opens it', (tester) async {
      await openCreate(tester);

      await tester.enterText(_field('Subcategory Name'), '  Tablets  ');
      await _choose(tester, 'Select category', 'Furniture (IC-002)');
      await _press(tester, _button('Create Subcategory'));

      final write = api.writes.single;
      expect(write.method, 'POST');
      expect(write.endpoint, ApiEndpoints.itemSubCategoryCreate);
      expect(write.data, {'category': 'cat-3', 'name': 'Tablets'});
      expect(
        find.text('opened ${AppRoutes.itemSubCategoryDetails} sub-9'),
        findsOneWidget,
      );
      await settleToasts(tester);
    });

    testWidgets('starts in the category the list is filtered to', (
      tester,
    ) async {
      await openList(tester);
      await tap(tester, find.byTooltip('Filters'));
      await _choose(tester, 'All Categories', 'Electronics (IC-001)');
      // Close the drawer.
      await tester.tapAt(const Offset(5, 500));
      await tester.pumpAndSettle();

      await tapFabAction(tester, 'Create Subcategory');
      await tester.enterText(_field('Subcategory Name'), 'Tablets');
      await _press(tester, _button('Create Subcategory'));

      expect(api.writes.single.data!['category'], categoryId);
      await settleToasts(tester);
    });

    for (final (name, message) in const [
      ('   ', 'Subcategory name is required.'),
      ('Tablets', 'Category is required.'),
    ]) {
      testWidgets('says "$message" and sends nothing', (tester) async {
        await openCreate(tester);
        await tester.enterText(_field('Subcategory Name'), name);
        await _tapForToast(tester, _button('Create Subcategory'));

        expect(find.text(message), findsOneWidget);
        expect(api.writes, isEmpty);
        await settleToasts(tester);
      });
    }

    testWidgets('keeps the form open and says why the server refused', (
      tester,
    ) async {
      api.failures[ApiEndpoints.itemSubCategoryCreate] =
          'Validation error: name: Sub-category with name \'Tablets\' already '
          'exists in this category.';
      await openCreate(tester);
      await tester.enterText(_field('Subcategory Name'), 'Tablets');
      await _choose(tester, 'Select category', 'Furniture (IC-002)');
      await _tapForToast(tester, _button('Create Subcategory'));

      expect(find.textContaining('already exists'), findsOneWidget);
      expect(_button('Create Subcategory'), findsOneWidget);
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
          'erp:/inventory-management/reports/item-subcategory/$segment/'
          '?company_id=$ownCompanyId',
        );
        expect(saved.fileName, startsWith('ItemSubCategories_'));
        expect(saved.fileName, endsWith('.$extension'));
        await settleToasts(tester);
      });
    }

    testWidgets('keeps to the category filtered to', (tester) async {
      final downloads = FakeDownloadManager();
      await openList(tester, downloads: downloads);
      await tap(tester, find.byTooltip('Filters'));
      await _choose(tester, 'All Categories', 'Electronics (IC-001)');
      await tester.tapAt(const Offset(5, 500));
      await tester.pumpAndSettle();

      await tap(tester, find.byTooltip('Export'));
      await _tapForToast(tester, find.text('Export PDF'));

      expect(
        downloads.downloads.single.url,
        endsWith('?company_id=$ownCompanyId&category_id=$categoryId'),
      );
      await settleToasts(tester);
    });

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

      expect(find.text('Bulk Upload Item Subcategory'), findsOneWidget);
      expect(_rich('Create item subcategories for Tanvir'), findsOneWidget);
      expect(find.text('One row per sub-category.'), findsOneWidget);

      await _tapForToast(tester, find.text('Download Excel Template'));
      expect(
        downloads.downloads.single.url,
        startsWith(
          'erp:/inventory-management/item-subcategory/bulk/template/excel/?',
        ),
      );
      expect(
        downloads.downloads.single.fileName,
        'item_subcategory_bulk_upload_template.xlsx',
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
      expect(find.text('Item Subcategory Bulk Upload History'), findsOneWidget);
    });
  });

  group('the record page', () {
    testWidgets('shows the sub-category', (tester) async {
      await openDetails(tester);

      expect(find.text('Notebooks'), findsWidgets);
      for (final text in [
        'IC-001-IS-001',
        'Electronics',
        'IC-001',
        'Tanvir Ltd',
        '3',
      ]) {
        expect(find.text(text), findsWidgets, reason: text);
      }
    });

    testWidgets('the category code leads to the category', (tester) async {
      await openDetails(tester);

      await tap(tester, find.byTooltip('View Category'));
      expect(
        find.text('opened ${AppRoutes.itemCategoryDetails} $categoryId'),
        findsOneWidget,
      );

      api.subRecord = subCategoryRecordJson()..['category_name'] = 'Devices';
      AppRoutes.navigatorKey.currentState!.pop();
      await tester.pumpAndSettle();
      expect(find.text('Devices'), findsOneWidget);
    });

    testWidgets('folds its app bar away on scrolling', (tester) async {
      api.items = [
        for (var i = 1; i <= 8; i++) itemJson(id: 'item-$i', sku: 'SKU-$i'),
      ];
      await openDetails(tester);

      await expectAppBarCollapsesOnEveryTab(tester);
    });

    testWidgets('says why it could not load, and tries again', (tester) async {
      api.failures[ApiEndpoints.itemSubCategoryDetails(subCategoryId)] =
          'Item sub-category not found.';
      await openDetails(tester);

      expect(find.text('Item sub-category not found.'), findsOneWidget);

      api.failures.clear();
      await tap(tester, find.text('Retry'));
      expect(find.text('IC-001-IS-001'), findsWidgets);
    });

    testWidgets('a user who may not view reads nothing', (tester) async {
      await openDetails(tester, denied: {'view'});

      expect(find.text('IC-001-IS-001'), findsNothing);
      expect(
        _reads(api, ApiEndpoints.itemSubCategoryDetails(subCategoryId)),
        isEmpty,
      );
    });

    testWidgets('offers no changes to a user who may make none', (
      tester,
    ) async {
      await openDetails(
        tester,
        denied: {'update', 'delete', 'audit-view', 'item:create'},
      );

      expect(find.byTooltip('Open Actions'), findsNothing);
      expect(find.byTooltip('Edit Subcategory'), findsNothing);
      await openTab(tester, 'Items');
      expect(find.byTooltip('Create Item'), findsNothing);
    });

    testWidgets('renames it', (tester) async {
      await openDetails(tester);

      await tapFabAction(tester, 'Edit Subcategory');
      expect(find.text('Select category'), findsNothing);
      await tester.enterText(_field('Subcategory Name'), ' Ultrabooks ');
      api.subRecord = subCategoryRecordJson(name: 'Ultrabooks');
      await _press(tester, _button('Save Changes'));

      final write = api.writes.single;
      expect(write.method, 'PATCH');
      expect(write.endpoint, ApiEndpoints.itemSubCategoryUpdate(subCategoryId));
      expect(write.data, {'name': 'Ultrabooks'});
      expect(find.text('Ultrabooks'), findsWidgets);
      await settleToasts(tester);
    });

    testWidgets('keeps the edit form open on a refusal', (tester) async {
      api.failures[ApiEndpoints.itemSubCategoryUpdate(subCategoryId)] =
          'Sub-category with name \'Chairs\' already exists in this category.';
      await openDetails(tester);

      await tapFabAction(tester, 'Edit Subcategory');
      await tester.enterText(_field('Subcategory Name'), 'Chairs');
      await _tapForToast(tester, _button('Save Changes'));

      expect(find.textContaining('already exists'), findsOneWidget);
      expect(_button('Save Changes'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('deletes it and leaves', (tester) async {
      await openList(tester);
      AppRoutes.navigatorKey.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => const ItemSubCategoryDetailsScreen(id: subCategoryId),
        ),
      );
      await tester.pumpAndSettle();

      await tapFabAction(tester, 'Delete Subcategory');
      await _tapForToast(tester, _confirm('Delete'));
      await settleToasts(tester);

      expect(
        api.writes.single.endpoint,
        ApiEndpoints.itemSubCategoryDelete(subCategoryId),
      );
      expect(find.byType(ItemSubCategoryDetailsScreen), findsNothing);
    });

    testWidgets('opens its history', (tester) async {
      await openDetails(tester);

      await tapFabAction(tester, 'Audit History');

      expect(find.text('Item Subcategory History'), findsOneWidget);
    });
  });

  group('the items tab', () {
    Future<void> openItems(WidgetTester tester) async {
      await openDetails(tester);
      await openTab(tester, 'Items');
    }

    testWidgets('lists the sub-category\'s own', (tester) async {
      await openItems(tester);

      expect(find.text('SKU-001'), findsOneWidget);
      expect(find.text('Office laptop'), findsOneWidget);
      final query = _reads(api, ApiEndpoints.itemSubCategoryItems).last.query;
      expect(query['company_id'], ownCompanyId);
      expect(query['sub_category_id'], subCategoryId);
    });

    testWidgets('searches by name or SKU', (tester) async {
      await openItems(tester);

      await _search(tester, _searchBox('Search by name or SKU...'), 'zzz');

      expect(
        _reads(api, ApiEndpoints.itemSubCategoryItems).last.query['search'],
        'zzz',
      );
      expect(find.text('Nothing matches this search.'), findsOneWidget);
    });

    testWidgets('says when there are none', (tester) async {
      api.items = [];
      await openItems(tester);

      expect(find.text('No Items Found.'), findsOneWidget);
    });

    testWidgets('opens an item, and makes one already filed here', (
      tester,
    ) async {
      api = FakeItemApi();
      await openItems(tester);

      await tap(tester, find.text('Office laptop'));
      expect(
        find.text('opened ${AppRoutes.itemDetails} item-1'),
        findsOneWidget,
      );
      AppRoutes.navigatorKey.currentState!.pop();
      await tester.pumpAndSettle();

      await tap(tester, find.byTooltip('Create Item'));
      await tester.enterText(_field('Item Name'), 'Dock');
      await _choose(tester, 'Select base UoM', 'Piece (pc)');
      await openTab(tester, 'Type & Stock');
      await tap(tester, find.text('Tool'));
      await _press(tester, _button('Create Item'));

      expect(api.writes.single.data!['sub_category'], subCategoryId);
      expect(
        find.text('opened ${AppRoutes.itemDetails} item-9'),
        findsOneWidget,
      );
      await settleToasts(tester);
    });
  });
}
