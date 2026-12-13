import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_setup_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/assetManagement/asset_category_screen.dart';
import 'package:nexora/screens/assetManagement/asset_class_details_screen.dart';
import 'package:nexora/screens/assetManagement/asset_signatory_screen.dart';
import 'package:nexora/screens/assetManagement/asset_subcategory_screen.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:nexora/widgets/cards/info_card.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:nexora/widgets/general/no_permission.dart';

import '../helpers/asset_setup_fixtures.dart';
import '../helpers/requisition_test_app.dart'
    show openTab, settleToasts, tap, tapFabAction;

const _categoryPage = AssetCategoryScreen();
const _subCategoryPage = AssetSubCategoryScreen();
const _signatoryPage = AssetSignatoryScreen();
final _categoryDetails = AssetClassDetailsScreen(
  kind: AssetClassKind.category,
  id: '1',
  companyId: ownCompanyId,
);
final _subCategoryDetails = AssetClassDetailsScreen(
  kind: AssetClassKind.subCategory,
  id: '11',
  companyId: ownCompanyId,
);

Future<void> _enter(WidgetTester tester, String label, String text) async {
  final field = find.byWidgetPredicate(
    (w) => w is CustomTextFormField && (w.label?.startsWith(label) ?? false),
  );
  await tester.enterText(
    find.descendant(of: field, matching: find.byType(EditableText)),
    text,
  );
  await tester.pumpAndSettle();
}

Future<void> _cardAction(
  WidgetTester tester,
  String card,
  String action,
) async {
  await tap(tester, find.byTooltip('Actions for $card'));
  await tap(tester, find.text(action).last);
}

Future<void> _pick(
  WidgetTester tester,
  String placeholder,
  String value,
) async {
  await tap(tester, find.text(placeholder));
  await tap(tester, find.text(value).last);
}

Future<void> _submit(WidgetTester tester, String label) =>
    tap(tester, find.widgetWithText(ElevatedButton, label));

/// The message sits in the middle of the room under the tab bar, or under the
/// app bar on a page without tabs.
void _expectCentred(WidgetTester tester, String message) {
  final tabs = find.byType(TabBar);
  final top = tester
      .getBottomLeft(tabs.evaluate().isEmpty ? find.byType(AppBar) : tabs)
      .dy;
  final bottom = tester.view.physicalSize.height / tester.view.devicePixelRatio;
  // The text is under the icon, so a little below the middle itself.
  expect(
    tester.getCenter(find.text(message)).dy,
    closeTo((top + bottom) / 2, 60),
  );
}

Future<void> _confirmDelete(WidgetTester tester) => tap(
  tester,
  find.descendant(of: find.byType(AlertDialog), matching: find.text('Delete')),
);

void main() {
  group('Asset Categories', () {
    testWidgets("lists the user's own company's categories", (tester) async {
      final api = FakeAssetApi();
      await openAssetPage(tester, api, _categoryPage);

      expect(find.text('Vehicles'), findsOneWidget);
      expect(find.text('VEH'), findsOneWidget);
      expect(find.text('Depreciable'), findsOneWidget);
      expect(
        find.text('Depreciation: Straight Line', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.text('Sub Categories: 2', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('Assets: 1', findRichText: true), findsOneWidget);
      final query = api.callsTo(ApiEndpoints.assetCategoryFetch).last.query;
      expect(query['company_id'], ownCompanyId);
      expect(query.containsKey('search'), isFalse);
    });

    testWidgets('searches the server once typing stops', (tester) async {
      final api = FakeAssetApi();
      await openAssetPage(tester, api, _categoryPage);

      await tester.enterText(find.byType(TextFormField).first, 'veh');
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();

      expect(
        api.callsTo(ApiEndpoints.assetCategoryFetch).last.query['search'],
        'veh',
      );
    });

    testWidgets('switches company from the filters', (tester) async {
      final api = FakeAssetApi();
      await openAssetPage(tester, api, _categoryPage);

      await tap(tester, find.byTooltip('Filters'));
      await tap(tester, find.text('Tanvir Ltd').last);
      await tap(tester, find.text('Other Ltd').last);

      expect(
        api.callsTo(ApiEndpoints.assetCategoryFetch).last.query['company_id'],
        otherCompanyId,
      );
    });

    testWidgets('creates a category with the depreciation defaults', (
      tester,
    ) async {
      final api = FakeAssetApi();
      await openAssetPage(tester, api, _categoryPage);

      await tapFabAction(tester, 'New Asset Category');
      await _enter(tester, 'Name', 'Furniture');
      await _submit(tester, 'Create Category');

      final call = api.callsTo(ApiEndpoints.assetCategoryCreate).single;
      expect(call.data, {
        'company': ownCompanyId,
        'name': 'Furniture',
        'description': '',
        'default_is_depreciable': true,
        'default_depreciation_method': 'STRAIGHT_LINE',
        'default_useful_life_months': 60,
        'default_residual_percent': 0.0,
        'default_depreciation_rate': null,
        'default_convention': 'FULL_MONTH',
      });
      expect(find.text('New Asset Category'), findsNothing);
      await settleToasts(tester);
    });

    testWidgets('asks for a rate only for a method that needs one', (
      tester,
    ) async {
      final api = FakeAssetApi();
      await openAssetPage(tester, api, _categoryPage);
      await tapFabAction(tester, 'New Asset Category');
      await _enter(tester, 'Name', 'Plant');
      expect(find.textContaining('Annual Depreciation Rate'), findsNothing);

      await tap(tester, find.text('Straight Line').last);
      await tap(tester, find.text('Reducing Balance').last);
      await _submit(tester, 'Create Category');
      expect(api.writes, isEmpty);
      await settleToasts(tester);

      await _enter(tester, 'Annual Depreciation Rate', '20');
      await _submit(tester, 'Create Category');
      expect(api.writes.single.data!['default_depreciation_rate'], 20.0);
      await settleToasts(tester);
    });

    testWidgets("keeps the form open with the server's reason when refused", (
      tester,
    ) async {
      final api = FakeAssetApi()
        ..failures[ApiEndpoints.assetCategoryCreate] = 'Name already used';
      await openAssetPage(tester, api, _categoryPage);

      await tapFabAction(tester, 'New Asset Category');
      await _enter(tester, 'Name', 'Vehicles');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Create Category'));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(find.text('Name already used'), findsOneWidget);
      expect(find.text('New Asset Category'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('deletes after confirming', (tester) async {
      final api = FakeAssetApi();
      await openAssetPage(tester, api, _categoryPage);

      await _cardAction(tester, 'Vehicles', 'Delete');
      expect(api.writes, isEmpty);
      await _confirmDelete(tester);

      expect(api.writes.single.method, 'DELETE');
      expect(api.writes.single.endpoint, ApiEndpoints.assetCategoryDelete('1'));
      await settleToasts(tester);
    });

    testWidgets("shows a record's history", (tester) async {
      final api = FakeAssetApi();
      await openAssetPage(tester, api, _categoryPage);

      await _cardAction(tester, 'Vehicles', 'View History');

      expect(find.text('Asset Category History'), findsOneWidget);
      expect(
        api.callsTo(ApiEndpoints.assetCategoryHistoryById('1')),
        hasLength(1),
      );
    });

    testWidgets('opens a category with its company', (tester) async {
      await openAssetPage(tester, FakeAssetApi(), _categoryPage);

      await tap(tester, find.text('Vehicles'));

      expect(
        find.textContaining('opened ${AppRoutes.assetCategoryDetails}'),
        findsOneWidget,
      );
      expect(find.textContaining('id: 1'), findsOneWidget);
      expect(find.textContaining(ownCompanyId), findsOneWidget);
    });

    testWidgets('offers only what the user may do', (tester) async {
      await openAssetPage(
        tester,
        FakeAssetApi(),
        _categoryPage,
        denied: {'create', 'delete', 'audit-view', 'audit-view-model'},
      );

      expect(find.text('Vehicles'), findsOneWidget);
      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.byTooltip('Actions for Vehicles'), findsNothing);
    });

    testWidgets('asks the server nothing without view permission', (
      tester,
    ) async {
      final api = FakeAssetApi();
      await openAssetPage(tester, api, _categoryPage, denied: {'view'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(api.calls, isEmpty);
    });

    testWidgets('says why the list failed and tries again', (tester) async {
      final api = FakeAssetApi()
        ..failures[ApiEndpoints.assetCategoryFetch] = 'Server is busy';
      await openAssetPage(tester, api, _categoryPage);
      expect(find.text('Server is busy'), findsOneWidget);

      api.failures.clear();
      await tap(tester, find.text('Retry'));

      expect(find.text('Vehicles'), findsOneWidget);
    });

    testWidgets('says so when there are none', (tester) async {
      final api = FakeAssetApi()..categories = [];
      await openAssetPage(tester, api, _categoryPage);

      expect(find.text('There are no asset categories yet.'), findsOneWidget);
    });
  });

  group('Asset Sub Categories', () {
    testWidgets('shows each with its category, and filters by one', (
      tester,
    ) async {
      final api = FakeAssetApi();
      await openAssetPage(tester, api, _subCategoryPage);
      expect(find.text('Trucks'), findsOneWidget);
      expect(find.text('Assets: 3', findRichText: true), findsOneWidget);

      await tap(tester, find.byTooltip('Filters'));
      await _pick(tester, 'All Categories', 'Computers');

      expect(
        api
            .callsTo(ApiEndpoints.assetSubCategoryFetch)
            .last
            .query['category_id'],
        '2',
      );
    });

    testWidgets('creates one under the picked category', (tester) async {
      final api = FakeAssetApi();
      await openAssetPage(tester, api, _subCategoryPage);

      await tapFabAction(tester, 'New Asset Sub Category');
      await _pick(tester, 'Select a category', 'Computers');
      await _enter(tester, 'Name', 'Laptops');
      await _submit(tester, 'Create Sub Category');

      expect(api.callsTo(ApiEndpoints.assetSubCategoryCreate).single.data, {
        'company_id': ownCompanyId,
        'category': '2',
        'name': 'Laptops',
        'description': '',
      });
      await settleToasts(tester);
    });

    testWidgets('reads the bare lists of an ERP without the utils refactor', (
      tester,
    ) async {
      final api = FakeAssetApi(legacy: true);
      await openAssetPage(tester, api, _subCategoryPage);

      await tap(tester, find.byTooltip('Filters'));
      await tap(tester, find.text('All Categories'));

      expect(find.text('Computers'), findsOneWidget);
    });
  });

  group('Category details', () {
    testWidgets('shows what it is and its depreciation defaults', (
      tester,
    ) async {
      await openAssetPage(tester, FakeAssetApi(), _categoryDetails);

      expect(find.text('Road vehicles'), findsOneWidget);
      expect(find.text('Straight Line'), findsOneWidget);
      expect(find.text('60 months'), findsOneWidget);
      expect(find.text('10%'), findsOneWidget);
      expect(find.text('Full Month'), findsOneWidget);
    });

    testWidgets("lays the overview out in the app's detail cards", (
      tester,
    ) async {
      await openAssetPage(tester, FakeAssetApi(), _categoryDetails);

      expect(find.byType(InfoCardDetailed), findsNWidgets(3));
      expect(find.text('Asset Category Overview'), findsOneWidget);
      expect(find.text('Depreciation Defaults'), findsOneWidget);
    });

    testWidgets('keeps its actions in the overview button, not the app bar', (
      tester,
    ) async {
      await openAssetPage(tester, FakeAssetApi(), _categoryDetails);

      expect(find.byType(ExpandableFab), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.byType(IconButton),
        ),
        findsOneWidget, // Back.
      );
    });

    testWidgets('shows its history from the button', (tester) async {
      final api = FakeAssetApi();
      await openAssetPage(tester, api, _categoryDetails);

      await tapFabAction(tester, 'Audit History');

      expect(find.text('Asset Category History'), findsOneWidget);
    });

    testWidgets('deletes from the button, after confirming', (tester) async {
      final api = FakeAssetApi();
      await openAssetPage(tester, api, _categoryDetails);

      await tapFabAction(tester, 'Delete Asset Category');
      expect(api.writes, isEmpty);
      await _confirmDelete(tester);

      expect(api.writes.single.endpoint, ApiEndpoints.assetCategoryDelete('1'));
      await settleToasts(tester);
    });

    testWidgets('adds a rule, offering only fields without one', (
      tester,
    ) async {
      final api = FakeAssetApi();
      await openAssetPage(tester, api, _categoryDetails);
      await openTab(tester, 'Field Rules');
      expect(find.text('Brand'), findsOneWidget);

      await tap(tester, find.byTooltip('Add Field Rule'));
      await tap(tester, find.text('Select field'));
      // Brand has a rule, so it is only on its card behind the sheet.
      expect(find.text('Brand'), findsOneWidget);
      await tap(tester, find.text('Chassis Number').last);
      await _submit(tester, 'Add Rule');

      final call = api.writes.single;
      expect(call.endpoint, ApiEndpoints.setAssetCategoryFieldRequirement('1'));
      expect(call.data, {
        'company_id': ownCompanyId,
        'field_name': 'chassis_no',
        'requirement': 'REQUIRED',
      });
      await settleToasts(tester);
    });

    testWidgets('changes and removes a rule', (tester) async {
      final api = FakeAssetApi();
      await openAssetPage(tester, api, _categoryDetails);
      await openTab(tester, 'Field Rules');

      await _cardAction(tester, 'Brand', 'Edit');
      await tap(tester, find.text('Required').last);
      await tap(tester, find.text('Hidden').last);
      await _submit(tester, 'Save Changes');

      expect(api.writes.last.method, 'PATCH');
      expect(api.writes.last.data, {'requirement': 'HIDDEN'});
      await settleToasts(tester);

      await _cardAction(tester, 'Brand', 'Delete');
      await _confirmDelete(tester);

      expect(
        api.writes.last.endpoint,
        ApiEndpoints.deleteAssetCategoryFieldRequirement('1', '21'),
      );
      await settleToasts(tester);
    });

    testWidgets('lists its sub categories and adds one', (tester) async {
      final api = FakeAssetApi();
      await openAssetPage(tester, api, _categoryDetails);
      await openTab(tester, 'Sub Categories');
      expect(find.text('Trucks'), findsOneWidget);

      await tap(tester, find.byTooltip('New Sub Category'));
      await _enter(tester, 'Name', 'Vans');
      await _submit(tester, 'Create Sub Category');

      expect(api.writes.single.data, {
        'company_id': ownCompanyId,
        'category': '1',
        'name': 'Vans',
        'description': '',
      });
      await settleToasts(tester);
    });

    testWidgets('lists its assets a page at a time', (tester) async {
      final api = FakeAssetApi()..moreAssets = true;
      await openAssetPage(tester, api, _categoryDetails);
      await openTab(tester, 'Assets');
      expect(find.text('Delivery Truck'), findsOneWidget);
      expect(find.text('In Use'), findsOneWidget);

      await tap(tester, find.text('Load More'));

      expect(find.text('Delivery Truck'), findsOneWidget);
      expect(find.text('Tipper Truck'), findsOneWidget);
      expect(find.text('Load More'), findsNothing);
    });

    testWidgets('edits from the button', (tester) async {
      final api = FakeAssetApi();
      await openAssetPage(tester, api, _categoryDetails);

      await tapFabAction(tester, 'Edit Asset Category');
      await _enter(tester, 'Name', 'Road Fleet');
      await _submit(tester, 'Save Changes');

      final call = api.writes.single;
      expect(call.method, 'PUT');
      expect(call.endpoint, ApiEndpoints.assetCategoryUpdate('1'));
      expect(call.data!['name'], 'Road Fleet');
      expect(call.data!['default_residual_percent'], 10.0);
      // The company cannot be changed.
      expect(call.data!.containsKey('company'), isFalse);
      await settleToasts(tester);
    });

    testWidgets('hides what the user may not change', (tester) async {
      await openAssetPage(
        tester,
        FakeAssetApi(),
        _categoryDetails,
        denied: {'update', 'delete', 'create'},
      );
      // History is all that is left, so it is a plain button.
      expect(find.byType(ExpandableFab), findsNothing);
      expect(find.byTooltip('Audit History'), findsOneWidget);

      await openTab(tester, 'Field Rules');
      expect(find.byType(FloatingActionButton), findsNothing);
      await openTab(tester, 'Sub Categories');
      expect(find.byType(FloatingActionButton), findsNothing);
    });

    testWidgets('puts each empty tab message in the middle', (tester) async {
      final api = FakeAssetApi()
        ..categoryRules = []
        ..subCategoriesOfCategory = []
        ..assets = [];
      await openAssetPage(tester, api, _categoryDetails);

      for (final (tab, message) in const [
        (
          'Field Rules',
          'No field rules yet. Assets are asked for no extra fields.',
        ),
        ('Sub Categories', 'This category has no sub categories.'),
        ('Assets', 'No assets are filed here yet.'),
      ]) {
        await openTab(tester, tab);
        _expectCentred(tester, message);
      }
    });

    testWidgets('keeps rules from someone who may not see them', (
      tester,
    ) async {
      await openAssetPage(
        tester,
        FakeAssetApi(),
        _categoryDetails,
        denied: {'asset-field-requirement:view'},
      );
      await openTab(tester, 'Field Rules');

      expect(
        find.text('You do not have permission to see field rules.'),
        findsOneWidget,
      );
      expect(find.text('Brand'), findsNothing);
    });

    testWidgets('says why it could not load', (tester) async {
      final api = FakeAssetApi()
        ..failures[ApiEndpoints.assetCategoryFetchById('1')] = 'Not found';
      await openAssetPage(tester, api, _categoryDetails);

      expect(find.text('Not found'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });
  });

  group('Sub category details', () {
    testWidgets('keeps inherited rules apart and unchangeable', (tester) async {
      await openAssetPage(tester, FakeAssetApi(), _subCategoryDetails);
      await openTab(tester, 'Field Rules');

      expect(find.text('Inherited from Vehicles'), findsOneWidget);
      expect(find.byTooltip('Actions for Serial Number'), findsOneWidget);
      expect(find.byTooltip('Actions for Brand'), findsNothing);
    });

    testWidgets('renames without touching the category', (tester) async {
      final api = FakeAssetApi();
      await openAssetPage(tester, api, _subCategoryDetails);

      await tapFabAction(tester, 'Edit Asset Sub Category');
      await _enter(tester, 'Name', 'Lorries');
      await _submit(tester, 'Save Changes');

      expect(api.writes.single.data, {'name': 'Lorries', 'description': ''});
      await settleToasts(tester);
    });

    testWidgets('has no sub categories tab', (tester) async {
      await openAssetPage(tester, FakeAssetApi(), _subCategoryDetails);

      expect(find.text('Sub Categories'), findsNothing);
      expect(find.text('Assets'), findsOneWidget);
    });
  });

  group('Asset Signatories', () {
    Future<void> openChain(WidgetTester tester) async {
      await tap(tester, find.byTooltip('Filters'));
      await _pick(tester, 'Select a category', 'Vehicles');
      await _pick(tester, 'Select a sub category', 'Trucks');
      await tap(tester, find.byIcon(Icons.close));
    }

    testWidgets('keeps the pickers in the filter drawer', (tester) async {
      await openAssetPage(tester, FakeAssetApi(), _signatoryPage);
      expect(find.text('Select a category'), findsNothing);
      _expectCentred(
        tester,
        'Pick a sub category to see who approves its requests.',
      );

      await tap(tester, find.text('Open Filters'));

      expect(find.text('Select a category'), findsOneWidget);
    });

    testWidgets('names what is picked, until the filters are reset', (
      tester,
    ) async {
      await openAssetPage(tester, FakeAssetApi(), _signatoryPage);
      await openChain(tester);
      expect(find.text('Vehicles · Trucks'), findsOneWidget);

      await tap(tester, find.byTooltip('Filters'));
      await tap(tester, find.text('Reset Filters'));
      await tap(tester, find.byIcon(Icons.close));

      expect(find.text('Vehicles · Trucks'), findsNothing);
      expect(find.text('Level 1 · Department Head'), findsNothing);
    });

    testWidgets('shows the chain of the picked sub category', (tester) async {
      final api = FakeAssetApi();
      await openAssetPage(tester, api, _signatoryPage);
      expect(
        find.text('Pick a sub category to see who approves its requests.'),
        findsOneWidget,
      );
      expect(api.callsTo(ApiEndpoints.assetApprovalLevels), isEmpty);

      await openChain(tester);

      expect(find.text('Level 1'), findsOneWidget);
      expect(find.text('Department Head'), findsOneWidget);
      expect(find.text('Level 2'), findsOneWidget);
      expect(find.text('Finance'), findsOneWidget);
      expect(
        find.text('Karim Mia (102): Manager', findRichText: true),
        findsOneWidget,
      );
      final query = api.callsTo(ApiEndpoints.assetApprovalLevels).last.query;
      expect(query['company_id'], ownCompanyId);
      expect(query['category_id'], '1');
      expect(query['sub_category_id'], '11');
    });

    testWidgets('adds the next level with its signatories', (tester) async {
      final api = FakeAssetApi();
      await openAssetPage(tester, api, _signatoryPage);
      await openChain(tester);

      await tapFabAction(tester, 'Add Approval Level');
      expect(find.text('Add Level 3'), findsOneWidget);
      await _enter(tester, 'Level Name', 'Director');
      await tap(tester, find.text('Select employees'));
      await tap(tester, find.text('Salma Akter (103)').last);
      // Closes the picker's panel.
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      await _submit(tester, 'Add Level');

      expect(api.callsTo(ApiEndpoints.assetApprovalLevelCreate).single.data, {
        'sub_category': '11',
        'level_number': 3,
        'name': 'Director',
        'signatory_employee_ids': ['103'],
      });
      await settleToasts(tester);
    });

    testWidgets('renames a level, keeping its signatories', (tester) async {
      final api = FakeAssetApi();
      await openAssetPage(tester, api, _signatoryPage);
      await openChain(tester);

      await _cardAction(tester, 'Department Head', 'Edit');
      await _enter(tester, 'Level Name', 'Head');
      await _submit(tester, 'Save Changes');

      expect(api.writes.single.method, 'PATCH');
      expect(api.writes.single.data, {
        'name': 'Head',
        'signatory_employee_ids': ['101'],
      });
      await settleToasts(tester);
    });

    testWidgets('only lets the last level be deleted', (tester) async {
      final api = FakeAssetApi();
      await openAssetPage(tester, api, _signatoryPage);
      await openChain(tester);

      await tap(
        tester,
        find.byTooltip('Actions for Department Head'),
      );
      expect(find.text('Delete'), findsNothing);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();

      await _cardAction(tester, 'Finance', 'Delete');
      await _confirmDelete(tester);

      expect(
        api.writes.single.endpoint,
        ApiEndpoints.assetApprovalLevelDelete('32'),
      );
      await settleToasts(tester);
    });

    testWidgets('starts a chain at level one', (tester) async {
      final api = FakeAssetApi()..levels = [];
      await openAssetPage(tester, api, _signatoryPage);
      await openChain(tester);
      expect(
        find.text('No approval levels yet for this sub category.'),
        findsOneWidget,
      );

      await tapFabAction(tester, 'Add Approval Level');

      expect(find.text('Add Level 1'), findsOneWidget);
    });

    testWidgets('asks the server nothing without view permission', (
      tester,
    ) async {
      final api = FakeAssetApi();
      await openAssetPage(tester, api, _signatoryPage, denied: {'view'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(api.calls, isEmpty);
    });
  });
}
