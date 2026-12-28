import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/assetManagement/asset_record_models.dart';
import 'package:nexora/models/assetManagement/asset_setup_models.dart';
import 'package:nexora/providers/assetManagementProviders/asset_list_provider.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_repository.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_setup_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/assetManagement/asset_class_details_screen.dart';
import 'package:nexora/screens/assetManagement/asset_details_screen.dart';
import 'package:nexora/screens/assetManagement/asset_screen.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:nexora/widgets/cards/info_card.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:nexora/widgets/general/no_permission.dart';

import '../helpers/collapsing_header.dart';
import '../helpers/asset_fixtures.dart';
import '../helpers/asset_setup_fixtures.dart';
import '../helpers/requisition_test_app.dart'
    show openTab, settleToasts, tap, tapFabAction;

const _listPage = AssetScreen();
const _detailsPage = AssetDetailsScreen(id: '41');

final _listEndpoint = ApiEndpoints.assetFetch(ownCompanyId);
final _opened41 = 'opened ${AppRoutes.assetDetails} 41';

Finder _field(String label) => find.byWidgetPredicate(
  (w) => w is CustomTextFormField && (w.label?.startsWith(label) ?? false),
);

Future<void> _enter(WidgetTester tester, String label, String text) async {
  await tester.enterText(
    find.descendant(of: _field(label), matching: find.byType(EditableText)),
    text,
  );
  await tester.pumpAndSettle();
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

Future<void> _cardAction(
  WidgetTester tester,
  String card,
  String action,
) async {
  await tap(tester, find.byTooltip('Actions for $card'));
  await tap(tester, find.text(action).last);
}

Future<void> _confirmDelete(WidgetTester tester) => tap(
  tester,
  find.descendant(of: find.byType(AlertDialog), matching: find.text('Delete')),
);

/// Submits, expects the form to refuse with [message], and nothing to be sent.
Future<void> _expectRefused(
  WidgetTester tester,
  FakeAssetsApi api,
  String submit,
  String message,
) async {
  // Some messages read the same as a placeholder already on the form.
  final before = find.text(message).evaluate().length;
  await tester.tap(find.widgetWithText(ElevatedButton, submit));
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(find.text(message), findsNWidgets(before + 1));
  expect(api.writes, isEmpty);
  await settleToasts(tester);
}

/// The message sits in the middle of the room under the tab bar, or under the
/// app bar on a page without tabs.
void _expectCentred(WidgetTester tester, String message) {
  final tabs = find.byType(TabBar);
  final top = tester
      .getBottomLeft(tabs.evaluate().isEmpty ? find.byType(AppBar) : tabs)
      .dy;
  final bottom = tester.view.physicalSize.height / tester.view.devicePixelRatio;
  expect(
    tester.getCenter(find.text(message)).dy,
    closeTo((top + bottom) / 2, 60),
  );
}

/// The details page over a page to go back to.
class _Launcher extends StatelessWidget {
  const _Launcher();

  @override
  Widget build(BuildContext context) => Scaffold(
    body: TextButton(
      onPressed: () => Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => _detailsPage)),
      child: const Text('Open asset'),
    ),
  );
}

void main() {
  group('Asset field rules', () {
    test('finds a field by its label or its key', () {
      expect(assetFieldKey('Model / Model Number'), 'model');
      expect(assetFieldKey('serial_no'), 'serial_no');
      expect(assetFieldKey('Colour'), isNull);
    });

    test("lets the category's rule win over the sub category's", () {
      final option = AssetSubCategoryOption.fromJson({
        'id': 11,
        'name': 'Trucks',
        'asset_sub_category_field_requirements': [
          {'field_name': 'Brand', 'requirement': 'HIDDEN'},
          {'field_name': 'Capacity Unit', 'requirement': 'OPTIONAL'},
        ],
        'inherited_field_requirements': [
          {'field_name': 'Brand', 'requirement': 'REQUIRED'},
        ],
      });
      expect(option.rules, {'brand': 'REQUIRED', 'capacity_unit': 'OPTIONAL'});
    });

    test('asks for required fields first and leaves hidden ones out', () {
      expect(
        assetFieldsAsked({
          'purchase_cost': 'REQUIRED',
          'brand': 'OPTIONAL',
          'model': 'HIDDEN',
          'serial_no': 'REQUIRED',
        }),
        ['serial_no', 'purchase_cost', 'brand'],
      );
    });

    test("reads a rule's level whatever its case", () {
      final rule = AssetFieldRule.fromJson({
        'id': 1,
        'field_name': 'Brand',
        'requirement': 'Required',
      });
      expect(assetRuleSchema([rule]), {'brand': 'REQUIRED'});
    });
  });

  group('Asset list', () {
    testWidgets("lists the user's own company's assets", (tester) async {
      final api = FakeAssetsApi();
      await openAssetPage(tester, api, _listPage);

      expect(find.text('Delivery Truck'), findsOneWidget);
      expect(find.text('VEH-0001'), findsOneWidget);
      expect(find.text('Active'), findsOneWidget);
      expect(find.text('Idle'), findsOneWidget);
      expect(find.text('Vehicles · Trucks'), findsNWidgets(2));
      expect(
        find.text('Cost: 2,500,000', findRichText: true),
        findsNWidgets(2),
      );
      expect(
        find.text('Purchased: 15 Mar 2026', findRichText: true),
        findsNWidgets(2),
      );
      expect(api.callsTo(_listEndpoint).single.query['page'], 1);
    });

    testWidgets('opens an asset when its card is tapped', (tester) async {
      await openAssetPage(tester, FakeAssetsApi(), _listPage);

      await tap(tester, find.text('Delivery Truck'));

      expect(find.text(_opened41), findsOneWidget);
    });

    testWidgets('says so in the middle when there are none', (tester) async {
      final api = FakeAssetsApi()..rows = [];
      await openAssetPage(tester, api, _listPage);

      _expectCentred(tester, 'There are no assets yet.');
    });

    testWidgets('offers a retry when the list fails', (tester) async {
      final api = FakeAssetsApi()..failures[_listEndpoint] = 'ERP is down';
      await openAssetPage(tester, api, _listPage);

      expect(find.text('ERP is down'), findsOneWidget);
      api.failures.clear();
      await tap(tester, find.text('Retry'));

      expect(find.text('Delivery Truck'), findsOneWidget);
    });

    testWidgets('shows nothing without permission to view', (tester) async {
      final api = FakeAssetsApi();
      await openAssetPage(tester, api, _listPage, denied: {'asset:view'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(api.callsTo(_listEndpoint), isEmpty);
    });

    testWidgets('searches after the typing stops', (tester) async {
      final api = FakeAssetsApi();
      await openAssetPage(tester, api, _listPage);

      await tester.enterText(find.byType(EditableText).first, 'truck');
      await tester.pump(const Duration(milliseconds: 900));
      await tester.pumpAndSettle();

      expect(api.callsTo(_listEndpoint).last.query['search'], 'truck');
    });

    testWidgets('filters by everything in the drawer and resets', (
      tester,
    ) async {
      final api = FakeAssetsApi();
      await openAssetPage(tester, api, _listPage);
      await tap(tester, find.byTooltip('Filters'));

      await _pick(tester, 'All Categories', 'Vehicles');
      await _pick(tester, 'All Sub Categories', 'Trucks');
      await _pick(tester, 'All Locations', 'Warehouse');
      await _pick(tester, 'All Projects', 'Bridge Works (PRJ-1)');
      await _pick(tester, 'All Custodians', 'Salma Akter (103)');
      await _pick(tester, 'All Statuses', 'Idle');

      expect(
        api.callsTo(_listEndpoint).last.query,
        containsPair('category_id', '1'),
      );
      final query = api.callsTo(_listEndpoint).last.query;
      expect(query['sub_category_id'], '11');
      expect(query['current_location_id'], 'loc-2');
      expect(query['project_code'], 'PRJ-1');
      expect(query['custodian_employee_id'], '103');
      expect(query['status'], 'IDLE');
      expect(
        api
            .callsTo(ApiEndpoints.assetUtils)
            .where((c) => c.query['asset_sub_categories'] == 'true')
            .last
            .query['category_id'],
        '1',
      );

      await tap(tester, find.text('Reset Filters'));
      expect(
        api.callsTo(_listEndpoint).last.query.keys,
        unorderedEquals(['page', 'page_size']),
      );
    });

    testWidgets('drops the filters with the company', (tester) async {
      final api = FakeAssetsApi();
      await openAssetPage(tester, api, _listPage);
      await tap(tester, find.byTooltip('Filters'));
      await _pick(tester, 'All Statuses', 'Idle');

      // The app bar names the company too.
      await tap(tester, find.text('Tanvir Ltd').last);
      await tap(tester, find.text('Other Ltd').last);

      final other = api.callsTo(ApiEndpoints.assetFetch(otherCompanyId));
      expect(other.single.query.containsKey('status'), isFalse);
    });

    testWidgets('keeps its filters across back navigation', (tester) async {
      final api = FakeAssetsApi();
      final repository = AssetRepository(apiService: api);
      final first = AssetListProvider(repository)..companyId = ownCompanyId;
      await first.setFilter(AssetListProvider.statusFilter, 'IDLE');
      await first.search('pickup');

      final second = AssetListProvider(repository)
        ..restoreNavigationState(first.captureNavigationState()!);
      await second.fetch();

      final query = api.callsTo(_listEndpoint).last.query;
      expect(query['status'], 'IDLE');
      expect(query['search'], 'pickup');
      first.dispose();
      second.dispose();
    });

    testWidgets('only offers to delete an asset the server allows', (
      tester,
    ) async {
      final api = FakeAssetsApi();
      await openAssetPage(tester, api, _listPage);

      await tap(tester, find.byTooltip('Actions for Delivery Truck'));
      expect(find.text('View History'), findsOneWidget);
      expect(find.text('Delete'), findsNothing);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();

      await _cardAction(tester, 'Old Pickup', 'Delete');
      await _confirmDelete(tester);

      expect(api.writes.single.method, 'DELETE');
      expect(api.writes.single.endpoint, ApiEndpoints.assetDelete('42'));
      expect(api.callsTo(_listEndpoint), hasLength(2));
      await settleToasts(tester);
    });

    testWidgets("shows an asset's history", (tester) async {
      final api = FakeAssetsApi();
      await openAssetPage(tester, api, _listPage);

      await _cardAction(tester, 'Delivery Truck', 'View History');

      expect(api.callsTo(ApiEndpoints.assetHistoryById('41')), hasLength(1));
    });

    testWidgets('leaves out what the user may not do', (tester) async {
      await openAssetPage(
        tester,
        FakeAssetsApi(),
        _listPage,
        denied: {
          'asset:create',
          'asset:delete',
          'asset:audit-view',
          'asset:audit-view-model',
        },
      );

      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.byTooltip('Actions for Old Pickup'), findsNothing);
    });

    testWidgets("reads an ERP that sends the old utils' bare lists", (
      tester,
    ) async {
      final api = FakeAssetsApi(legacy: true);
      await openAssetPage(tester, api, _listPage);
      await tap(tester, find.byTooltip('Filters'));

      await _pick(tester, 'All Locations', 'Warehouse');

      expect(
        api.callsTo(_listEndpoint).last.query['current_location_id'],
        'loc-2',
      );
    });
  });

  group('New asset', () {
    Future<void> openForm(WidgetTester tester, FakeAssetsApi api) async {
      await openAssetPage(tester, api, _listPage);
      await tapFabAction(tester, 'New Asset');
    }

    Future<void> pickClass(WidgetTester tester) async {
      await _pick(tester, 'Select a category', 'Vehicles');
      await _pick(tester, 'Select a sub category', 'Trucks');
    }

    Future<void> fillBasics(WidgetTester tester) async {
      await _enter(tester, 'Name', 'Tipper');
      await _pick(tester, 'Select a location', 'Warehouse');
      await _pick(tester, 'Select an employee', 'Salma Akter (103)');
    }

    testWidgets("asks for the fields the sub category's rules name", (
      tester,
    ) async {
      await openForm(tester, FakeAssetsApi());
      expect(_field('Brand'), findsNothing);

      await pickClass(tester);

      expect(_field('Brand'), findsOneWidget);
      expect(_field('Serial Number'), findsOneWidget);
      expect(_field('IP Address'), findsOneWidget);
      expect(find.text('Requires Fuel Log'), findsOneWidget);
      // Hidden by its rule.
      expect(_field('Chassis Number'), findsNothing);
    });

    testWidgets('refuses until everything needed is there', (tester) async {
      final api = FakeAssetsApi();
      await openForm(tester, api);
      Future<void> refused(String message) =>
          _expectRefused(tester, api, 'Create Asset', message);

      await refused('Select a category');
      await _pick(tester, 'Select a category', 'Vehicles');
      await refused('Select a sub category');
      await _pick(tester, 'Select a sub category', 'Trucks');
      await refused('Enter a name');
      await _enter(tester, 'Name', 'Tipper');
      await refused('Select the current location');
      await _pick(tester, 'Select a location', 'Warehouse');
      await refused('Select a custodian');
      await _pick(tester, 'Select an employee', 'Salma Akter (103)');
      await refused('Brand is required');
      await _enter(tester, 'Brand', 'Tata');
      await _enter(tester, 'IP Address', '10.0.0');
      await refused('Enter a valid IP address');
      await _enter(tester, 'IP Address', '10.0.0.4');
      await tap(tester, find.text('Requires Work Log'));
      await refused('A work log needs the fuel log and the meter log too');
    });

    testWidgets('creates the asset and opens it', (tester) async {
      final api = FakeAssetsApi();
      await openForm(tester, api);
      await pickClass(tester);
      await fillBasics(tester);
      await _enter(tester, 'Brand', 'Tata');
      await tap(tester, find.text('Requires Fuel Log'));

      await _submit(tester, 'Create Asset');

      expect(api.writes.single.endpoint, ApiEndpoints.assetCreate);
      expect(api.writes.single.data, {
        'company': ownCompanyId,
        'category': '1',
        'sub_category': '11',
        'name': 'Tipper',
        'current_location': 'loc-2',
        'custodian': '103',
        'brand': 'Tata',
        'requires_fuel_log': true,
        'requires_meter_log': false,
        'requires_work_log': false,
      });
      expect(find.text('opened ${AppRoutes.assetDetails} 99'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets("stays open with the server's reason when it fails", (
      tester,
    ) async {
      final api = FakeAssetsApi()
        ..failures[ApiEndpoints.assetCreate] = 'Name is taken';
      await openForm(tester, api);
      await pickClass(tester);
      await fillBasics(tester);
      await _enter(tester, 'Brand', 'Tata');

      await tester.tap(find.widgetWithText(ElevatedButton, 'Create Asset'));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(find.text('Name is taken'), findsOneWidget);
      expect(find.widgetWithText(ElevatedButton, 'Create Asset'), findsOne);
      await settleToasts(tester);
    });
  });

  group('Asset details', () {
    testWidgets('folds its app bar away on scrolling', (tester) async {
      await openAssetPage(tester, FakeAssetsApi(), _detailsPage);

      await expectAppBarCollapsesOnEveryTab(tester);
    });

    testWidgets('shows the asset in cards, with nothing in the app bar', (
      tester,
    ) async {
      await openAssetPage(tester, FakeAssetsApi(), _detailsPage);

      for (final card in [
        'Asset Overview',
        'Where It Is',
        'Specifications',
        'Purchase & Insurance',
        'Depreciation',
      ]) {
        expect(find.widgetWithText(InfoCardDetailed, card), findsOneWidget);
      }
      expect(find.text('VEH-0001'), findsWidgets);
      expect(find.text('Tata'), findsOneWidget);
      expect(find.text('2,500,000'), findsOneWidget);
      expect(find.text('15 Mar 2026'), findsOneWidget);
      expect(find.text('Rahim Uddin'), findsOneWidget);
      expect(find.text('60 months'), findsOneWidget);
      expect(find.text('Full Month'), findsOneWidget);
      // Hidden by its rule.
      expect(find.text('Chassis Number'), findsNothing);
      expect(
        find.descendant(
          of: find.byType(SliverAppBar),
          matching: find.byIcon(Icons.edit_rounded),
        ),
        findsNothing,
      );
    });

    testWidgets('keeps its actions in the expanding button', (tester) async {
      final api = FakeAssetsApi()..detail = assetDetailJson(canDelete: true);
      await openAssetPage(tester, api, _detailsPage);

      expect(find.byType(ExpandableFab), findsOneWidget);
      await tap(tester, find.byTooltip('Open Actions'));

      for (final action in [
        'Audit History',
        'Change Status',
        'Edit Asset',
        'Delete Asset',
      ]) {
        expect(find.byTooltip(action), findsOneWidget);
      }
    });

    testWidgets('offers no change the asset is not open to', (tester) async {
      final api = FakeAssetsApi()
        ..detail = assetDetailJson(
          status: 'ASSIGNED',
          statusLabel: 'Assigned',
          canEdit: false,
        );
      await openAssetPage(tester, api, _detailsPage);

      // Only the history is left, so it is a plain button.
      expect(find.byType(ExpandableFab), findsNothing);
      expect(find.byTooltip('Audit History'), findsOneWidget);
    });

    testWidgets('offers only the statuses the asset can move to', (
      tester,
    ) async {
      final api = FakeAssetsApi();
      await openAssetPage(tester, api, _detailsPage);
      await tapFabAction(tester, 'Change Status');

      await _expectRefused(
        tester,
        api,
        'Change Status',
        'Select the new status',
      );
      await tap(tester, find.text('Select a status'));
      expect(find.text('Under Maintenance'), findsOneWidget);
      expect(find.text('Draft'), findsNothing);
      expect(find.text('Assigned'), findsNothing);
      await tap(tester, find.text('Idle').last);
      await _submit(tester, 'Change Status');

      expect(api.writes.single.method, 'PATCH');
      expect(api.writes.single.endpoint, ApiEndpoints.assetChangeStatus('41'));
      expect(api.writes.single.data, {'status': 'IDLE'});
      expect(api.callsTo(ApiEndpoints.assetFetchById('41')), hasLength(2));
      await settleToasts(tester);
    });

    testWidgets('sends only what an edit changed', (tester) async {
      final api = FakeAssetsApi();
      await openAssetPage(tester, api, _detailsPage);
      await tapFabAction(tester, 'Edit Asset');

      // The category cannot be changed.
      expect(find.text('Select a category'), findsNothing);
      expect(find.text('2500000'), findsOneWidget);
      expect(find.text('Head Office'), findsWidgets);
      await _expectRefused(tester, api, 'Save Changes', 'Nothing has changed');

      await _enter(tester, 'Name', 'Delivery Truck II');
      await _enter(tester, 'Serial Number', 'SN-9');
      await tap(tester, find.byTooltip('Clear Purchase Date'));
      await _submit(tester, 'Save Changes');

      expect(api.writes.single.method, 'PUT');
      expect(api.writes.single.endpoint, ApiEndpoints.assetUpdate('41'));
      expect(api.writes.single.data, {
        'name': 'Delivery Truck II',
        'serial_no': 'SN-9',
        'purchase_date': null,
      });
      await settleToasts(tester);
    });

    testWidgets('will not empty a required field', (tester) async {
      final api = FakeAssetsApi();
      await openAssetPage(tester, api, _detailsPage);
      await tapFabAction(tester, 'Edit Asset');

      await _enter(tester, 'Brand', '');

      await _expectRefused(tester, api, 'Save Changes', 'Brand is required');
    });

    testWidgets('deletes the asset and goes back', (tester) async {
      final api = FakeAssetsApi()..detail = assetDetailJson(canDelete: true);
      await openAssetPage(tester, api, const _Launcher());
      await tap(tester, find.text('Open asset'));

      await tapFabAction(tester, 'Delete Asset');
      await _confirmDelete(tester);

      expect(api.writes.single.endpoint, ApiEndpoints.assetDelete('41'));
      expect(find.text('Open asset'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('lists who has had it and how it has been', (tester) async {
      await openAssetPage(tester, FakeAssetsApi(), _detailsPage);

      await openTab(tester, 'Assignments');
      expect(find.text('Salma Akter'), findsOneWidget);
      expect(find.text('1 Apr 2026 – 1 May 2026'), findsOneWidget);
      expect(
        find.text('Notes: Hauling gravel', findRichText: true),
        findsOneWidget,
      );

      await openTab(tester, 'Custodians');
      expect(find.text('Rahim Uddin (101)'), findsOneWidget);
      expect(find.text('Since 1 Apr 2026'), findsOneWidget);
      expect(
        find.text('Designation: Driver', findRichText: true),
        findsOneWidget,
      );

      await openTab(tester, 'Status History');
      expect(find.text('01-04-2026 09:00:00 AM'), findsOneWidget);
    });

    testWidgets('says so in the middle of an empty tab', (tester) async {
      final api = FakeAssetsApi()
        ..detail = {
          ...assetDetailJson(),
          'asset_assignment_history': <dynamic>[],
          'asset_custodian_history': <dynamic>[],
          'asset_status_history': <dynamic>[],
        };
      await openAssetPage(tester, api, _detailsPage);

      await openTab(tester, 'Assignments');
      _expectCentred(tester, 'This asset has never been assigned.');
      await openTab(tester, 'Custodians');
      _expectCentred(tester, 'No custodian has been recorded for this asset.');
      await openTab(tester, 'Status History');
      _expectCentred(tester, 'No status changes are recorded.');
    });

    testWidgets('offers a retry when it cannot load', (tester) async {
      final endpoint = ApiEndpoints.assetFetchById('41');
      final api = FakeAssetsApi()..failures[endpoint] = 'Asset not found';
      await openAssetPage(tester, api, _detailsPage);

      expect(find.text('Asset not found'), findsOneWidget);
      api.failures.clear();
      await tap(tester, find.text('Retry'));

      expect(find.text('Asset Overview'), findsOneWidget);
    });

    testWidgets('shows nothing without permission to view', (tester) async {
      final api = FakeAssetsApi();
      await openAssetPage(tester, api, _detailsPage, denied: {'asset:view'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(api.callsTo(ApiEndpoints.assetFetchById('41')), isEmpty);
    });
  });

  group('Assets of a category', () {
    Widget page(AssetClassKind kind, String id) =>
        AssetClassDetailsScreen(kind: kind, id: id, companyId: ownCompanyId);

    for (final (kind, id) in [
      (AssetClassKind.category, '1'),
      (AssetClassKind.subCategory, '11'),
    ]) {
      testWidgets('${kind.name} page folds its app bar away on scrolling', (
        tester,
      ) async {
        await openAssetPage(tester, FakeAssetsApi(), page(kind, id));

        await expectAppBarCollapsesOnEveryTab(tester);
      });
    }

    testWidgets('open from the Assets tab', (tester) async {
      await openAssetPage(
        tester,
        FakeAssetsApi(),
        page(AssetClassKind.category, '1'),
      );
      await openTab(tester, 'Assets');

      await tap(tester, find.text('Delivery Truck'));

      expect(find.text(_opened41), findsOneWidget);
    });

    testWidgets('can be added with the category filled in', (tester) async {
      await openAssetPage(
        tester,
        FakeAssetsApi(),
        page(AssetClassKind.category, '1'),
      );
      await openTab(tester, 'Assets');
      await tap(tester, find.byTooltip('New Asset'));

      expect(find.text('Select a category'), findsNothing);
      await _pick(tester, 'Select a sub category', 'Trucks');

      expect(_field('Brand'), findsOneWidget);
    });

    testWidgets('can be added with the sub category filled in', (tester) async {
      final api = FakeAssetsApi();
      await openAssetPage(tester, api, page(AssetClassKind.subCategory, '11'));
      await openTab(tester, 'Assets');
      await tap(tester, find.byTooltip('New Asset'));

      // Its own rules and the inherited ones, without picking anything.
      expect(_field('Brand'), findsOneWidget);
      expect(_field('Serial Number'), findsOneWidget);
      await _enter(tester, 'Name', 'Tipper');
      await _pick(tester, 'Select a location', 'Warehouse');
      await _pick(tester, 'Select an employee', 'Salma Akter (103)');
      await _enter(tester, 'Brand', 'Tata');
      await _submit(tester, 'Create Asset');

      expect(api.writes.single.data?['category'], '1');
      expect(api.writes.single.data?['sub_category'], '11');
      await settleToasts(tester);
    });

    testWidgets('cannot be added without the permission', (tester) async {
      await openAssetPage(
        tester,
        FakeAssetsApi(),
        page(AssetClassKind.category, '1'),
        denied: {'asset:create'},
      );
      await openTab(tester, 'Assets');

      expect(find.byTooltip('New Asset'), findsNothing);
    });
  });
}
