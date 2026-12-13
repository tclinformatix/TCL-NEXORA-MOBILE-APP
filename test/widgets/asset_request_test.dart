import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_request_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/assetManagement/asset_request_details_screen.dart';
import 'package:nexora/screens/assetManagement/asset_request_screens.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:nexora/widgets/cards/info_card.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:nexora/widgets/general/no_permission.dart';

import '../helpers/asset_request_fixtures.dart';
import '../helpers/asset_setup_fixtures.dart';
import '../helpers/requisition_test_app.dart'
    show settleToasts, tap, tapFabAction;

const _myList = MyAssetRequestScreen();
const _allList = AllAssetRequestScreen();
const _myDetails = AssetRequestDetailsScreen(
  scope: AssetRequestScope.mine,
  id: '51',
);
const _allDetails = AssetRequestDetailsScreen(
  scope: AssetRequestScope.all,
  id: '51',
);

const _mine = ApiEndpoints.myAssetRequestBaseUrl;
const _all = ApiEndpoints.allAssetRequestBaseUrl;
final _myListEndpoint = ApiEndpoints.assetRequestList(_mine);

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
  // The list behind the sheet can carry the same word (a request's type).
  await tap(tester, find.text(placeholder).last);
  await tap(tester, find.text(value).last);
}

Future<void> _submit(WidgetTester tester, String label) =>
    tap(tester, find.widgetWithText(ElevatedButton, label));

/// Picks today in the date picker of the field called [label].
Future<void> _pickToday(WidgetTester tester, String label) async {
  await tap(tester, _field(label));
  await tap(tester, find.text('OK'));
}

/// Confirms the dialog on top with its [label] button, which may read the same
/// as the dialog's title above it.
Future<void> _confirm(WidgetTester tester, String label) => tap(
  tester,
  find
      .descendant(of: find.byType(AlertDialog), matching: find.text(label))
      .last,
);

Future<void> _expectRefused(
  WidgetTester tester,
  FakeAssetRequestApi api,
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

/// The message sits in the middle of the room under the app bar.
void _expectCentred(WidgetTester tester, String message) {
  final top = tester.getBottomLeft(find.byType(AppBar)).dy;
  final bottom = tester.view.physicalSize.height / tester.view.devicePixelRatio;
  expect(
    tester.getCenter(find.text(message)).dy,
    closeTo((top + bottom) / 2, 80),
  );
}

/// A details page over a page to go back to.
class _Launcher extends StatelessWidget {
  const _Launcher();

  @override
  Widget build(BuildContext context) => Scaffold(
    body: TextButton(
      onPressed: () => Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => _myDetails)),
      child: const Text('Open request'),
    ),
  );
}

void main() {
  group('Asset request lists', () {
    testWidgets("lists the employee's own requests", (tester) async {
      final api = FakeAssetRequestApi();
      await openAssetPage(tester, api, _myList);

      expect(find.text('Trucks'), findsOneWidget);
      expect(find.text('Vehicles'), findsNWidgets(2));
      expect(find.text('Qty: 2', findRichText: true), findsNWidgets(2));
      expect(find.text('Draft'), findsOneWidget);
      expect(find.text('Waiting for Stock'), findsOneWidget);
      expect(
        find.text('Required By: 15 Mar 2099', findRichText: true),
        findsNWidgets(2),
      );
      // Their own name is not worth a line.
      expect(
        find.textContaining('Rahim Uddin', findRichText: true),
        findsNothing,
      );
      expect(
        api.callsTo(_myListEndpoint).single.query['company_id'],
        ownCompanyId,
      );
    });

    testWidgets("names the requester on everyone's list", (tester) async {
      final api = FakeAssetRequestApi();
      await openAssetPage(tester, api, _allList);

      expect(
        find.text('Requester: Rahim Uddin (101)', findRichText: true),
        findsNWidgets(2),
      );
      expect(api.callsTo(ApiEndpoints.assetRequestList(_all)), hasLength(1));
      expect(api.callsTo(_myListEndpoint), isEmpty);
    });

    testWidgets('opens the page that matches the list', (tester) async {
      await openAssetPage(tester, FakeAssetRequestApi(), _allList);

      await tap(tester, find.text('Trucks'));

      expect(
        find.text('opened ${AppRoutes.allAssetRequestDetails} 51'),
        findsOneWidget,
      );
    });

    testWidgets('filters by everything in the drawer', (tester) async {
      final api = FakeAssetRequestApi();
      await openAssetPage(tester, api, _myList);
      await tap(tester, find.byTooltip('Filters'));

      await _pick(tester, 'All Categories', 'Vehicles');
      await _pick(tester, 'All Sub Categories', 'Trucks');
      await _pick(tester, 'All Statuses', 'Approved');
      await _pick(tester, 'All Types', 'Personal');
      await _pick(tester, 'All Projects', 'Road Works (PRJ-2)');

      final query = api.callsTo(_myListEndpoint).last.query;
      expect(query['category_id'], '1');
      expect(query['sub_category_id'], '11');
      expect(query['status'], 'APPROVED');
      expect(query['request_type'], 'PERSONAL');
      expect(query['project_code'], 'PRJ-2');

      await tap(tester, find.text('Reset Filters'));
      expect(
        api.callsTo(_myListEndpoint).last.query.keys,
        unorderedEquals(['company_id', 'page', 'page_size']),
      );
    });

    testWidgets('offers types on the list whose utils send none', (
      tester,
    ) async {
      final api = FakeAssetRequestApi();
      await openAssetPage(tester, api, _allList);
      await tap(tester, find.byTooltip('Filters'));

      await _pick(tester, 'All Types', 'Project');

      expect(
        api
            .callsTo(ApiEndpoints.assetRequestList(_all))
            .last
            .query['request_type'],
        'PROJECT',
      );
    });

    testWidgets('says so in the middle when there are none', (tester) async {
      final api = FakeAssetRequestApi()..rows = [];
      await openAssetPage(tester, api, _myList);

      _expectCentred(tester, 'You have not requested an asset yet.');
    });

    testWidgets('offers a retry when the list fails', (tester) async {
      final api = FakeAssetRequestApi()
        ..failures[_myListEndpoint] = 'ERP is down';
      await openAssetPage(tester, api, _myList);

      expect(find.text('ERP is down'), findsOneWidget);
      api.failures.clear();
      await tap(tester, find.text('Retry'));

      expect(find.text('Trucks'), findsOneWidget);
    });

    testWidgets('shows nothing without permission to view', (tester) async {
      final api = FakeAssetRequestApi();
      await openAssetPage(
        tester,
        api,
        _myList,
        denied: {'my-asset-requests:view'},
      );

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(api.callsTo(_myListEndpoint), isEmpty);
    });

    testWidgets('only offers to delete a draft', (tester) async {
      final api = FakeAssetRequestApi();
      await openAssetPage(tester, api, _myList);

      await tap(tester, find.byTooltip('Actions for Excavators'));
      expect(find.text('Delete'), findsNothing);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();

      await tap(tester, find.byTooltip('Actions for Trucks'));
      await tap(tester, find.text('Delete'));
      await _confirm(tester, 'Delete');

      expect(api.writes.single.method, 'DELETE');
      expect(api.writes.single.endpoint, ApiEndpoints.assetRequestDelete('51'));
      await settleToasts(tester);
    });

    testWidgets("neither creates nor deletes on everyone's list", (
      tester,
    ) async {
      await openAssetPage(tester, FakeAssetRequestApi(), _allList);

      // Only the history button is left.
      expect(find.byTooltip('View All History'), findsOneWidget);
      expect(find.byType(ExpandableFab), findsNothing);
      await tap(tester, find.byTooltip('Actions for Trucks'));
      expect(find.text('Delete'), findsNothing);
    });
  });

  group('New asset request', () {
    Future<FakeAssetRequestApi> openForm(WidgetTester tester) async {
      final api = FakeAssetRequestApi();
      await openAssetPage(tester, api, _myList);
      await tapFabAction(tester, 'New Request');
      return api;
    }

    testWidgets('refuses until everything needed is there', (tester) async {
      final api = await openForm(tester);
      Future<void> refused(String message) =>
          _expectRefused(tester, api, 'Create Request', message);

      await refused('Select a project');
      await _pick(tester, 'Select a project', 'Bridge Works (PRJ-1)');
      await refused('Select a category');
      await _pick(tester, 'Select a category', 'Vehicles');
      await refused('Select a sub category');
      await _pick(tester, 'Select a sub category', 'Trucks');
      await _enter(tester, 'Quantity', '0');
      await refused('Quantity must be at least 1');
      await _enter(tester, 'Quantity', '1');
      await refused('Select the date it is needed by');
      await _pickToday(tester, 'Required By');
      await _pick(tester, 'Permanent', 'Temporary');
      await refused('Enter how many months');
      await _enter(tester, 'Months', '6');
      await refused('Enter a description');
      await _enter(tester, 'Description', 'A truck');
      await refused('Enter a justification');
    });

    testWidgets('creates a project request and opens it', (tester) async {
      final api = await openForm(tester);
      await _pick(tester, 'Select a project', 'Bridge Works (PRJ-1)');
      await _pick(tester, 'Select a category', 'Vehicles');
      await _pick(tester, 'Select a sub category', 'Trucks');
      await _pickToday(tester, 'Required By');
      await _enter(tester, 'Description', 'A truck');
      await _enter(tester, 'Justification', 'Hauling');

      await _submit(tester, 'Create Request');

      final write = api.writes.single;
      expect(write.endpoint, ApiEndpoints.assetRequestCreate);
      expect(write.data, {
        'company': ownCompanyId,
        'request_type': 'PROJECT',
        'project': 'PRJ-1',
        'sub_category': '11',
        'quantity': 1,
        'required_date': matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')),
        'duration_type': 'PERMANENT',
        'duration_months': null,
        'description': 'A truck',
        'justification': 'Hauling',
      });
      expect(
        find.text('opened ${AppRoutes.myAssetRequestDetails} 77'),
        findsOneWidget,
      );
      await settleToasts(tester);
    });

    testWidgets('asks for no project on a personal request', (tester) async {
      final api = await openForm(tester);
      await _pick(tester, 'Project', 'Personal');
      expect(find.text('Select a project'), findsNothing);
      await _pick(tester, 'Select a category', 'Vehicles');
      await _pick(tester, 'Select a sub category', 'Trucks');
      await _pickToday(tester, 'Required By');
      await _enter(tester, 'Description', 'A truck');
      await _enter(tester, 'Justification', 'Hauling');

      await _submit(tester, 'Create Request');

      expect(api.writes.single.data?['request_type'], 'PERSONAL');
      expect(api.writes.single.data?.containsKey('project'), isFalse);
      await settleToasts(tester);
    });
  });

  group('My asset request', () {
    testWidgets('shows the request in cards', (tester) async {
      await openAssetPage(tester, FakeAssetRequestApi(), _myDetails);

      for (final card in [
        'Request Overview',
        'What Is Needed',
        'Description',
        'Justification',
      ]) {
        expect(find.widgetWithText(InfoCardDetailed, card), findsOneWidget);
      }
      expect(find.text('3 months'), findsOneWidget);
      expect(find.text('Bridge Works'), findsOneWidget);
      expect(find.text('Hauling gravel to the site'), findsOneWidget);
      // Nothing is allocated to a draft.
      expect(find.text('Assigned Asset'), findsNothing);
      expect(find.byTooltip('Signatories'), findsNothing);
    });

    testWidgets('offers a draft to be submitted, edited or deleted', (
      tester,
    ) async {
      await openAssetPage(tester, FakeAssetRequestApi(), _myDetails);
      await tap(tester, find.byTooltip('Open Actions'));

      for (final action in [
        'Audit History',
        'Submit Request',
        'Edit Request',
        'Delete Request',
      ]) {
        expect(find.byTooltip(action), findsOneWidget);
      }
      expect(find.byTooltip('Resubmit Request'), findsNothing);
    });

    testWidgets('submits after asking', (tester) async {
      final api = FakeAssetRequestApi();
      await openAssetPage(tester, api, _myDetails);

      await tapFabAction(tester, 'Submit Request');
      await _confirm(tester, 'Submit');

      expect(api.writes.single.method, 'POST');
      expect(api.writes.single.endpoint, ApiEndpoints.assetRequestSubmit('51'));
      expect(
        api.callsTo(ApiEndpoints.assetRequestDetails(_mine, '51')),
        hasLength(2),
      );
      await settleToasts(tester);
    });

    testWidgets('resubmits a rejected request', (tester) async {
      final api = FakeAssetRequestApi()
        ..request = assetRequestJson(status: 'REJECTED');
      await openAssetPage(tester, api, _myDetails);

      await tapFabAction(tester, 'Resubmit Request');
      await _confirm(tester, 'Resubmit');

      expect(
        api.writes.single.endpoint,
        ApiEndpoints.assetRequestResubmit('51'),
      );
      await settleToasts(tester);
    });

    testWidgets('can only be read once submitted', (tester) async {
      final api = FakeAssetRequestApi()
        ..request = assetRequestJson(status: 'SUBMITTED');
      await openAssetPage(tester, api, _myDetails);

      expect(find.byType(ExpandableFab), findsNothing);
      expect(find.byTooltip('Audit History'), findsOneWidget);
    });

    testWidgets('lets the requester follow the approval but not decide', (
      tester,
    ) async {
      final api = FakeAssetRequestApi()
        ..request = assetRequestJson(status: 'SUBMITTED', signatories: true);
      await openAssetPage(tester, api, _myDetails);

      await tap(tester, find.byTooltip('Signatories'));

      expect(find.text('Asset Request Signatories'), findsOneWidget);
      expect(find.textContaining('Karim Mia'), findsWidgets);
      expect(find.text('Approve'), findsNothing);
    });

    testWidgets('sends only what an edit changed', (tester) async {
      final api = FakeAssetRequestApi();
      await openAssetPage(tester, api, _myDetails);
      await tapFabAction(tester, 'Edit Request');

      // The sub category stays.
      expect(find.text('Select a category'), findsNothing);
      await _expectRefused(tester, api, 'Save Changes', 'Nothing has changed');
      await _enter(tester, 'Quantity', '4');
      await _pick(tester, 'Temporary', 'Permanent');
      await _submit(tester, 'Save Changes');

      expect(api.writes.single.method, 'PATCH');
      expect(api.writes.single.endpoint, ApiEndpoints.assetRequestUpdate('51'));
      expect(api.writes.single.data, {
        'quantity': 4,
        'duration_type': 'PERMANENT',
        'duration_months': null,
      });
      await settleToasts(tester);
    });

    testWidgets('deletes a draft and goes back', (tester) async {
      final api = FakeAssetRequestApi();
      await openAssetPage(tester, api, const _Launcher());
      await tap(tester, find.text('Open request'));

      await tapFabAction(tester, 'Delete Request');
      await _confirm(tester, 'Delete');

      expect(api.writes.single.endpoint, ApiEndpoints.assetRequestDelete('51'));
      expect(find.text('Open request'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('leaves out what the user may not do', (tester) async {
      await openAssetPage(
        tester,
        FakeAssetRequestApi(),
        _myDetails,
        denied: {
          'my-asset-requests:submit',
          'my-asset-requests:update',
          'my-asset-requests:delete',
          'my-asset-requests:audit-view',
        },
      );

      expect(find.byType(FloatingActionButton), findsNothing);
    });

    testWidgets('offers a retry when it cannot load', (tester) async {
      final endpoint = ApiEndpoints.assetRequestDetails(_mine, '51');
      final api = FakeAssetRequestApi()..failures[endpoint] = 'Not found';
      await openAssetPage(tester, api, _myDetails);

      expect(find.text('Not found'), findsOneWidget);
      api.failures.clear();
      await tap(tester, find.text('Retry'));

      expect(find.text('Request Overview'), findsOneWidget);
    });
  });

  group('Any asset request', () {
    testWidgets('is approved from the signatories', (tester) async {
      final api = FakeAssetRequestApi()
        ..request = assetRequestJson(status: 'SUBMITTED', signatories: true);
      await openAssetPage(tester, api, _allDetails);

      await tap(tester, find.byTooltip('Signatories'));
      await tap(tester, find.text('Approve'));
      await _confirm(tester, 'Approve');

      expect(api.writes.single.endpoint, ApiEndpoints.erpSignatoryApprove('5'));
      await settleToasts(tester);
    });

    testWidgets('is given an asset once approved', (tester) async {
      final api = FakeAssetRequestApi()
        ..request = assetRequestJson(
          status: 'APPROVED',
          allocation: 'Waiting for Stock',
        );
      await openAssetPage(tester, api, _allDetails);
      expect(find.text('Waiting for Stock'), findsOneWidget);

      await tapFabAction(tester, 'Assign Asset');
      await _expectRefused(tester, api, 'Assign Asset', 'Select an asset');
      await _pick(tester, 'Select a free asset', 'Delivery Truck (VEH-0001)');
      await _expectRefused(tester, api, 'Assign Asset', 'Select a location');
      await _pick(tester, 'Select a location', 'Warehouse');
      await _enter(tester, 'Condition', 'Good');
      await _submit(tester, 'Assign Asset');

      expect(api.writes.single.endpoint, ApiEndpoints.assetRequestAssign('51'));
      expect(api.writes.single.data, {
        'asset': '41',
        'location': 'loc-2',
        'condition': 'Good',
      });
      // Only the free assets of what was asked for are offered.
      final asked = api
          .callsTo(ApiEndpoints.allAssetRequestUtils)
          .firstWhere((c) => c.query['assets'] == 'true');
      expect(asked.query['sub_category_id'], '11');
      expect(asked.query['category_id'], '1');
      await settleToasts(tester);
    });

    testWidgets('has its assignment taken back by the assignment id', (
      tester,
    ) async {
      final api = FakeAssetRequestApi()
        ..request = assetRequestJson(
          status: 'APPROVED',
          allocation: 'Assigned',
        );
      await openAssetPage(tester, api, _allDetails);
      expect(find.text('Delivery Truck'), findsOneWidget);

      await tapFabAction(tester, 'Remove Assignment');
      await _confirm(tester, 'Remove');

      expect(
        api.writes.single.endpoint,
        ApiEndpoints.assetRequestRemoveAssignment('61'),
      );
      await settleToasts(tester);
    });

    testWidgets('links to the asset it was given', (tester) async {
      final api = FakeAssetRequestApi()
        ..request = assetRequestJson(
          status: 'APPROVED',
          allocation: 'Assigned',
        );
      await openAssetPage(tester, api, _allDetails);

      await tap(tester, find.text('Open Asset'));

      expect(find.text('opened ${AppRoutes.assetDetails} 41'), findsOneWidget);
    });

    testWidgets('cannot be assigned without the permission', (tester) async {
      final api = FakeAssetRequestApi()
        ..request = assetRequestJson(
          status: 'APPROVED',
          allocation: 'Waiting for Stock',
        );
      await openAssetPage(
        tester,
        api,
        _allDetails,
        denied: {'all-asset-requests:assign'},
      );

      expect(find.byTooltip('Assign Asset'), findsNothing);
    });
  });
}
