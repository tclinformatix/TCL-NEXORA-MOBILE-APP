import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/assetManagement/asset_assignment_details_screen.dart';
import 'package:nexora/screens/assetManagement/asset_assignment_screen.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:nexora/widgets/cards/info_card.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:nexora/widgets/general/no_permission.dart';

import '../helpers/asset_assignment_fixtures.dart';
import '../helpers/asset_setup_fixtures.dart';
import '../helpers/requisition_test_app.dart'
    show settleToasts, tap, tapFabAction;

const _list = AssetAssignmentScreen();
const _details = AssetAssignmentDetailsScreen(id: '61');
final _detailsEndpoint = ApiEndpoints.assetAssignmentDetails('61');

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

Future<void> _confirm(WidgetTester tester, String label) => tap(
  tester,
  find
      .descendant(of: find.byType(AlertDialog), matching: find.text(label))
      .last,
);

Future<void> _expectRefused(
  WidgetTester tester,
  FakeAssetAssignmentApi api,
  String submit,
  String message,
) async {
  final before = find.text(message).evaluate().length;
  await tester.tap(find.widgetWithText(ElevatedButton, submit));
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(find.text(message), findsNWidgets(before + 1));
  expect(api.writes, isEmpty);
  await settleToasts(tester);
}

void main() {
  group('Asset assignment list', () {
    testWidgets('shows who has what', (tester) async {
      final api = FakeAssetAssignmentApi();
      await openAssetPage(tester, api, _list);

      expect(find.text('Delivery Truck'), findsOneWidget);
      expect(find.text('VEH-0061'), findsOneWidget);
      expect(
        find.text('Operator: Rahim Uddin (101)', findRichText: true),
        findsNWidgets(2),
      );
      expect(
        find.text('Assigned From: 1 Dec 2026', findRichText: true),
        findsNWidgets(2),
      );
      expect(
        find.text('Assigned To: 5 Dec 2026', findRichText: true),
        findsOneWidget,
      );
      // Only the first was made for a request.
      expect(
        find.text('For Request By: Rahim Uddin', findRichText: true),
        findsOneWidget,
      );
      expect(
        api
            .callsTo(ApiEndpoints.assetAssignmentList)
            .single
            .query['company_id'],
        ownCompanyId,
      );
    });

    testWidgets('opens an assignment', (tester) async {
      await openAssetPage(tester, FakeAssetAssignmentApi(), _list);

      await tap(tester, find.text('Delivery Truck'));

      expect(
        find.text('opened ${AppRoutes.assetAssignmentDetails} 61'),
        findsOneWidget,
      );
    });

    testWidgets('filters by everything in the drawer', (tester) async {
      final api = FakeAssetAssignmentApi();
      await openAssetPage(tester, api, _list);
      await tap(tester, find.byTooltip('Filters'));

      await _pick(tester, 'All Statuses', 'Removed');
      await _pick(tester, 'All Operators', 'Karim Mia (102)');
      await _pick(tester, 'All Locations', 'Warehouse');
      await _pick(tester, 'All Projects', 'Road Works (PRJ-2)');
      await tap(tester, _field('Assigned From'));
      await tap(tester, find.text('OK'));

      final query = api.callsTo(ApiEndpoints.assetAssignmentList).last.query;
      expect(query['status'], 'REMOVED');
      expect(query['operator_employee_id'], '102');
      expect(query['location_id'], 'loc-2');
      expect(query['project_code'], 'PRJ-2');
      expect(query['assigned_from'], matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')));

      await tap(tester, find.text('Reset Filters'));
      expect(
        api.callsTo(ApiEndpoints.assetAssignmentList).last.query.keys,
        unorderedEquals(['company_id', 'page', 'page_size']),
      );
    });

    testWidgets('only offers to remove one still assigned', (tester) async {
      final api = FakeAssetAssignmentApi();
      await openAssetPage(tester, api, _list);

      await tap(tester, find.byTooltip('Actions for Excavator'));
      expect(find.text('Remove'), findsNothing);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();

      await tap(tester, find.byTooltip('Actions for Delivery Truck'));
      await tap(tester, find.text('Remove'));
      await _confirm(tester, 'Remove');

      expect(api.writes.single.method, 'PATCH');
      expect(
        api.writes.single.endpoint,
        ApiEndpoints.assetAssignmentRemove('61'),
      );
      expect(api.callsTo(ApiEndpoints.assetAssignmentList), hasLength(2));
      await settleToasts(tester);
    });

    testWidgets('says so when there are none', (tester) async {
      final api = FakeAssetAssignmentApi()..rows = [];
      await openAssetPage(tester, api, _list);

      expect(find.text('No assets have been assigned yet.'), findsOneWidget);
    });

    testWidgets('offers a retry when the list fails', (tester) async {
      final api = FakeAssetAssignmentApi()
        ..failures[ApiEndpoints.assetAssignmentList] = 'ERP is down';
      await openAssetPage(tester, api, _list);

      expect(find.text('ERP is down'), findsOneWidget);
      api.failures.clear();
      await tap(tester, find.text('Retry'));

      expect(find.text('Delivery Truck'), findsOneWidget);
    });

    testWidgets('shows nothing without permission to view', (tester) async {
      final api = FakeAssetAssignmentApi();
      await openAssetPage(
        tester,
        api,
        _list,
        denied: {'asset-assignment:view'},
      );

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(api.callsTo(ApiEndpoints.assetAssignmentList), isEmpty);
    });

    testWidgets('leaves out what the user may not do', (tester) async {
      await openAssetPage(
        tester,
        FakeAssetAssignmentApi(),
        _list,
        denied: {'asset-assignment:create', 'asset-assignment:delete'},
      );

      expect(find.byType(ExpandableFab), findsNothing);
      expect(find.byTooltip('New Assignment'), findsNothing);
      await tap(tester, find.byTooltip('Actions for Delivery Truck'));
      expect(find.text('Remove'), findsNothing);
    });
  });

  group('New assignment', () {
    Future<FakeAssetAssignmentApi> openForm(WidgetTester tester) async {
      final api = FakeAssetAssignmentApi();
      await openAssetPage(tester, api, _list);
      await tapFabAction(tester, 'New Assignment');
      return api;
    }

    testWidgets('needs an asset and an operator', (tester) async {
      final api = await openForm(tester);

      await _expectRefused(tester, api, 'Assign Asset', 'Select an asset');
      await _pick(tester, 'Select a free asset', 'Delivery Truck (VEH-0001)');
      await _expectRefused(tester, api, 'Assign Asset', 'Select an operator');
    });

    testWidgets('sends only what was filled in', (tester) async {
      final api = await openForm(tester);
      await _pick(tester, 'Select a free asset', 'Delivery Truck (VEH-0001)');
      await _pick(tester, 'Select an employee', 'Karim Mia (102)');

      await _submit(tester, 'Assign Asset');

      expect(api.writes.single.endpoint, ApiEndpoints.assetAssignmentCreate);
      expect(api.writes.single.data, {'asset': '41', 'operator': '102'});
      expect(api.callsTo(ApiEndpoints.assetAssignmentList), hasLength(2));
      await settleToasts(tester);
    });

    testWidgets('sends the optional fields too', (tester) async {
      final api = await openForm(tester);
      await _pick(tester, 'Select a free asset', 'Delivery Truck (VEH-0001)');
      await _pick(tester, 'Select an employee', 'Karim Mia (102)');
      await _pick(tester, 'Select a location', 'Warehouse');
      await _pick(tester, 'Select a project', 'Road Works (PRJ-2)');
      await _enter(tester, 'Condition', 'New tyres');
      await _enter(tester, 'Notes', 'Return it washed');

      await _submit(tester, 'Assign Asset');

      expect(api.writes.single.data, {
        'asset': '41',
        'operator': '102',
        'location': 'loc-2',
        'project': 'PRJ-2',
        'condition': 'New tyres',
        'notes': 'Return it washed',
      });
      await settleToasts(tester);
    });
  });

  group('Asset assignment page', () {
    testWidgets('shows the assignment in cards', (tester) async {
      await openAssetPage(tester, FakeAssetAssignmentApi(), _details);

      for (final card in [
        'Assignment Overview',
        'Asset',
        'Operator',
        'Asset Request',
        'Notes',
      ]) {
        expect(
          find.widgetWithText(InfoCardDetailed, card),
          findsAtLeastNWidgets(1),
        );
      }
      expect(find.text('Head Office'), findsOneWidget);
      expect(find.text('Bridge Works'), findsOneWidget);
      expect(find.text('Keys are at the gate'), findsOneWidget);
    });

    testWidgets('has no request card for a direct assignment', (tester) async {
      final api = FakeAssetAssignmentApi()
        ..assignment = assetAssignmentJson(forRequest: false);
      await openAssetPage(tester, api, _details);

      expect(find.text('Asset Request'), findsNothing);
    });

    testWidgets('links to the asset', (tester) async {
      await openAssetPage(tester, FakeAssetAssignmentApi(), _details);

      await tap(tester, find.text('Open Asset'));

      expect(find.text('opened ${AppRoutes.assetDetails} 41'), findsOneWidget);
    });

    testWidgets("edits with the asset's company's choices", (tester) async {
      final api = FakeAssetAssignmentApi();
      await openAssetPage(tester, api, _details);

      await tapFabAction(tester, 'Edit Assignment');
      // Neither the asset nor the operator can change.
      expect(find.text('Select a free asset'), findsNothing);
      expect(find.text('Select an employee'), findsNothing);
      await _expectRefused(tester, api, 'Save Changes', 'Nothing has changed');

      // The current location is only known by name, so it is the placeholder.
      await tap(tester, find.text('Head Office').last);
      await tap(tester, find.text('Warehouse').last);
      await _enter(tester, 'Condition', 'Scratched');
      await _submit(tester, 'Save Changes');

      expect(api.writes.single.method, 'PATCH');
      expect(
        api.writes.single.endpoint,
        ApiEndpoints.assetAssignmentUpdate('61'),
      );
      expect(api.writes.single.data, {
        'location': 'loc-2',
        'condition': 'Scratched',
      });
      expect(
        api.callsTo(ApiEndpoints.assetAssignmentUtils).last.query['company_id'],
        ownCompanyId,
      );
      expect(api.callsTo(_detailsEndpoint), hasLength(2));
      await settleToasts(tester);
    });

    testWidgets("falls back to the user's company without the asset", (
      tester,
    ) async {
      final api = FakeAssetAssignmentApi()
        ..failures[ApiEndpoints.assetFetchById('41')] = 'Not allowed';
      await openAssetPage(tester, api, _details);

      await tapFabAction(tester, 'Edit Assignment');

      expect(find.text('Edit Assignment'), findsOneWidget);
      expect(
        api.callsTo(ApiEndpoints.assetAssignmentUtils).last.query['company_id'],
        ownCompanyId,
      );
    });

    testWidgets('removes after asking', (tester) async {
      final api = FakeAssetAssignmentApi();
      await openAssetPage(tester, api, _details);

      await tapFabAction(tester, 'Remove Assignment');
      await _confirm(tester, 'Remove');

      expect(
        api.writes.single.endpoint,
        ApiEndpoints.assetAssignmentRemove('61'),
      );
      expect(api.callsTo(_detailsEndpoint), hasLength(2));
      await settleToasts(tester);
    });

    testWidgets('can only be read once removed', (tester) async {
      final api = FakeAssetAssignmentApi()
        ..assignment = assetAssignmentJson(status: 'Removed');
      await openAssetPage(tester, api, _details);

      expect(find.byType(ExpandableFab), findsNothing);
      expect(find.byTooltip('Audit History'), findsOneWidget);
    });

    testWidgets('leaves out what the user may not do', (tester) async {
      await openAssetPage(
        tester,
        FakeAssetAssignmentApi(),
        _details,
        denied: {
          'asset-assignment:update',
          'asset-assignment:delete',
          'asset-assignment:audit-view',
          'asset:view',
        },
      );

      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.text('Open Asset'), findsNothing);
    });

    testWidgets('offers a retry when it cannot load', (tester) async {
      final api = FakeAssetAssignmentApi()
        ..failures[_detailsEndpoint] = 'Not found';
      await openAssetPage(tester, api, _details);

      expect(find.text('Not found'), findsOneWidget);
      api.failures.clear();
      await tap(tester, find.text('Retry'));

      expect(find.text('Assignment Overview'), findsOneWidget);
    });
  });
}
