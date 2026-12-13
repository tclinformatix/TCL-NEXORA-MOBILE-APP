import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_request_repository.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_return_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/assetManagement/asset_request_details_screen.dart';
import 'package:nexora/screens/assetManagement/asset_return_details_screen.dart';
import 'package:nexora/screens/assetManagement/asset_return_screens.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:nexora/widgets/cards/info_card.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:nexora/widgets/general/no_permission.dart';

import '../helpers/asset_request_fixtures.dart';
import '../helpers/asset_return_fixtures.dart';
import '../helpers/asset_setup_fixtures.dart';
import '../helpers/requisition_test_app.dart'
    show settleToasts, tap, tapFabAction;

const _myList = MyAssetReturnScreen();
const _allList = AllAssetReturnScreen();
const _myDetails = AssetReturnDetailsScreen(
  scope: AssetReturnScope.mine,
  id: '91',
);
const _allDetails = AssetReturnDetailsScreen(
  scope: AssetReturnScope.all,
  id: '91',
);
const _myRequest = AssetRequestDetailsScreen(
  scope: AssetRequestScope.mine,
  id: '51',
);

const _mine = ApiEndpoints.myAssetReturnBaseUrl;
const _all = ApiEndpoints.allAssetReturnBaseUrl;
final _myListEndpoint = ApiEndpoints.assetReturnList(_mine);
final _myDetailsEndpoint = ApiEndpoints.assetReturnDetails(_mine, '91');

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
  FakeAssetReturnApi api,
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

/// A details page over a page to go back to.
class _Launcher extends StatelessWidget {
  const _Launcher();

  @override
  Widget build(BuildContext context) => Scaffold(
    body: TextButton(
      onPressed: () => Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => _myDetails)),
      child: const Text('Open return'),
    ),
  );
}

void main() {
  group('Return request lists', () {
    testWidgets("lists the employee's own", (tester) async {
      final api = FakeAssetReturnApi();
      await openAssetPage(tester, api, _myList);

      expect(find.text('Delivery Truck'), findsOneWidget);
      expect(find.text('Pending'), findsOneWidget);
      expect(
        find.text('Reason: The job is done', findRichText: true),
        findsNWidgets(2),
      );
      expect(
        find.textContaining('Rahim Uddin', findRichText: true),
        findsNothing,
      );
      expect(
        api.callsTo(_myListEndpoint).single.query['company_id'],
        ownCompanyId,
      );
    });

    testWidgets("names who is returning on everyone's list", (tester) async {
      final api = FakeAssetReturnApi();
      await openAssetPage(tester, api, _allList);

      expect(
        find.text('Operator: Rahim Uddin (101)', findRichText: true),
        findsNWidgets(2),
      );
      expect(api.callsTo(ApiEndpoints.assetReturnList(_all)), hasLength(1));
      expect(api.callsTo(_myListEndpoint), isEmpty);
      expect(find.byTooltip('New Return Request'), findsNothing);
      await tap(tester, find.byTooltip('Actions for Delivery Truck'));
      expect(find.text('Delete'), findsNothing);
    });

    testWidgets('opens the page that matches the list', (tester) async {
      await openAssetPage(tester, FakeAssetReturnApi(), _allList);

      await tap(tester, find.text('Delivery Truck'));

      expect(
        find.text('opened ${AppRoutes.allAssetReturnDetails} 91'),
        findsOneWidget,
      );
    });

    testWidgets('filters by everything in the drawer', (tester) async {
      final api = FakeAssetReturnApi();
      await openAssetPage(tester, api, _myList);
      await tap(tester, find.byTooltip('Filters'));

      await _pick(tester, 'All Categories', 'Vehicles');
      await _pick(tester, 'All Sub Categories', 'Trucks');
      await _pick(tester, 'All Statuses', 'Approved');

      final query = api.callsTo(_myListEndpoint).last.query;
      expect(query['category_id'], '1');
      expect(query['sub_category_id'], '11');
      expect(query['status'], 'APPROVED');

      await tap(tester, find.text('Reset Filters'));
      expect(
        api.callsTo(_myListEndpoint).last.query.keys,
        unorderedEquals(['company_id', 'page', 'page_size']),
      );
    });

    testWidgets('only offers to delete a pending one', (tester) async {
      final api = FakeAssetReturnApi();
      await openAssetPage(tester, api, _myList);

      await tap(tester, find.byTooltip('Actions for Excavator'));
      expect(find.text('Delete'), findsNothing);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();

      await tap(tester, find.byTooltip('Actions for Delivery Truck'));
      await tap(tester, find.text('Delete'));
      await _confirm(tester, 'Delete');

      expect(api.writes.single.method, 'DELETE');
      expect(api.writes.single.endpoint, ApiEndpoints.assetReturnDelete('91'));
      await settleToasts(tester);
    });

    testWidgets('says so when there are none', (tester) async {
      final api = FakeAssetReturnApi()..returns = [];
      await openAssetPage(tester, api, _myList);

      expect(
        find.text('You have not asked to return an asset.'),
        findsOneWidget,
      );
    });

    testWidgets('offers a retry when the list fails', (tester) async {
      final api = FakeAssetReturnApi()
        ..failures[_myListEndpoint] = 'ERP is down';
      await openAssetPage(tester, api, _myList);

      expect(find.text('ERP is down'), findsOneWidget);
      api.failures.clear();
      await tap(tester, find.text('Retry'));

      expect(find.text('Delivery Truck'), findsOneWidget);
    });

    testWidgets('shows nothing without permission to view', (tester) async {
      final api = FakeAssetReturnApi();
      await openAssetPage(
        tester,
        api,
        _allList,
        denied: {'asset-return-request:view'},
      );

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(api.callsTo(ApiEndpoints.assetReturnList(_all)), isEmpty);
    });
  });

  group('New return request', () {
    Future<FakeAssetReturnApi> openForm(WidgetTester tester) async {
      final api = FakeAssetReturnApi();
      await openAssetPage(tester, api, _myList);
      await tapFabAction(tester, 'New Return Request');
      return api;
    }

    testWidgets('narrows down to an asset the employee holds', (tester) async {
      final api = await openForm(tester);
      Future<void> refused(String message) =>
          _expectRefused(tester, api, 'Send Request', message);

      await refused('Select a category');
      await _pick(tester, 'Select a category', 'Vehicles');
      await refused('Select a sub category');
      await _pick(tester, 'Select a sub category', 'Trucks');
      await refused('Select the asset to return');
      await _pick(tester, 'Select the asset', 'Delivery Truck (VEH-0001)');
      await refused('Enter a reason');
      await _enter(tester, 'Reason', 'Done with it');
      await refused('Describe its condition');

      final asked = api
          .callsTo(ApiEndpoints.myAssetReturnUtils)
          .firstWhere((c) => c.query['assignments'] == 'true');
      expect(asked.query['category_id'], '1');
      expect(asked.query['sub_category_id'], '11');
    });

    testWidgets('is sent and opened', (tester) async {
      final api = await openForm(tester);
      await _pick(tester, 'Select a category', 'Vehicles');
      await _pick(tester, 'Select a sub category', 'Trucks');
      await _pick(tester, 'Select the asset', 'Delivery Truck (VEH-0001)');
      await _enter(tester, 'Reason', 'Done with it');
      await _enter(tester, 'Condition', 'Good');

      await _submit(tester, 'Send Request');

      expect(api.writes.single.endpoint, ApiEndpoints.assetReturnCreate);
      expect(api.writes.single.data, {
        'assignment': '61',
        'reason': 'Done with it',
        'condition': 'Good',
      });
      expect(
        find.text('opened ${AppRoutes.myAssetReturnDetails} 99'),
        findsOneWidget,
      );
      await settleToasts(tester);
    });
  });

  group('Returning from an asset request', () {
    FakeAssetReturnApi assigned() => FakeAssetReturnApi()
      ..request = assetRequestJson(status: 'APPROVED', allocation: 'Assigned');

    testWidgets('has the asset already chosen', (tester) async {
      final api = assigned();
      await openAssetPage(tester, api, _myRequest);

      await tapFabAction(tester, 'Return Asset');
      expect(find.text('The asset being returned'), findsOneWidget);
      expect(find.text('Select a category'), findsNothing);
      await _enter(tester, 'Reason', 'Done with it');
      await _enter(tester, 'Condition', 'Good');
      await _submit(tester, 'Send Request');

      expect(api.writes.single.data, {
        'assignment': '61',
        'reason': 'Done with it',
        'condition': 'Good',
      });
      expect(
        find.text('opened ${AppRoutes.myAssetReturnDetails} 99'),
        findsOneWidget,
      );
      await settleToasts(tester);
    });

    testWidgets('is not offered before an asset is assigned', (tester) async {
      final api = FakeAssetReturnApi()
        ..request = assetRequestJson(
          status: 'APPROVED',
          allocation: 'Waiting for Stock',
        );
      await openAssetPage(tester, api, _myRequest);

      expect(find.byTooltip('Return Asset'), findsNothing);
    });

    testWidgets('needs the permission to send return requests', (tester) async {
      await openAssetPage(
        tester,
        assigned(),
        _myRequest,
        denied: {'my-asset-return-requests:create'},
      );

      expect(find.byTooltip('Return Asset'), findsNothing);
    });
  });

  group('My return request', () {
    testWidgets('shows the request in cards', (tester) async {
      await openAssetPage(tester, FakeAssetReturnApi(), _myDetails);

      for (final card in [
        'Return Overview',
        'Assigned Asset',
        'Reason',
        'Condition',
      ]) {
        expect(
          find.widgetWithText(InfoCardDetailed, card),
          findsAtLeastNWidgets(1),
        );
      }
      expect(find.text('One tyre is worn'), findsOneWidget);
      expect(find.text('Head Office'), findsOneWidget);
      expect(find.text('Returned By'), findsNothing);
    });

    testWidgets('sends only what an edit changed', (tester) async {
      final api = FakeAssetReturnApi();
      await openAssetPage(tester, api, _myDetails);
      await tapFabAction(tester, 'Edit Request');

      expect(find.text('Delivery Truck (VEH-0001)'), findsOneWidget);
      await _expectRefused(tester, api, 'Save Changes', 'Nothing has changed');
      await _enter(tester, 'Reason', 'No longer needed');
      await _submit(tester, 'Save Changes');

      expect(api.writes.single.method, 'PATCH');
      expect(api.writes.single.endpoint, ApiEndpoints.assetReturnUpdate('91'));
      expect(api.writes.single.data, {'reason': 'No longer needed'});
      expect(api.callsTo(_myDetailsEndpoint), hasLength(2));
      await settleToasts(tester);
    });

    testWidgets('deletes a pending one and goes back', (tester) async {
      final api = FakeAssetReturnApi();
      await openAssetPage(tester, api, const _Launcher());
      await tap(tester, find.text('Open return'));

      await tapFabAction(tester, 'Delete Request');
      await _confirm(tester, 'Delete');

      expect(api.writes.single.endpoint, ApiEndpoints.assetReturnDelete('91'));
      expect(find.text('Open return'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('can only be read once decided', (tester) async {
      final api = FakeAssetReturnApi()
        ..returnRequest = assetReturnJson(status: 'Approved');
      await openAssetPage(tester, api, _myDetails);

      expect(find.byType(ExpandableFab), findsNothing);
      expect(find.byTooltip('Audit History'), findsOneWidget);
    });

    testWidgets('lets the requester follow the approval but not decide', (
      tester,
    ) async {
      final api = FakeAssetReturnApi()
        ..returnRequest = assetReturnJson(signatories: true);
      await openAssetPage(tester, api, _myDetails);

      await tap(tester, find.byTooltip('Signatories'));

      expect(find.text('Return Request Signatories'), findsOneWidget);
      expect(find.text('Approve'), findsNothing);
    });

    testWidgets('offers a retry when it cannot load', (tester) async {
      final api = FakeAssetReturnApi()
        ..failures[_myDetailsEndpoint] = 'Not found';
      await openAssetPage(tester, api, _myDetails);

      expect(find.text('Not found'), findsOneWidget);
      api.failures.clear();
      await tap(tester, find.text('Retry'));

      expect(find.text('Return Overview'), findsOneWidget);
    });
  });

  group('Any return request', () {
    testWidgets('says who is returning, and cannot be rewritten', (
      tester,
    ) async {
      await openAssetPage(tester, FakeAssetReturnApi(), _allDetails);

      expect(find.text('Returned By'), findsOneWidget);
      expect(find.byTooltip('Edit Request'), findsNothing);
      expect(find.byTooltip('Delete Request'), findsNothing);
    });

    testWidgets('is approved from the signatories', (tester) async {
      final api = FakeAssetReturnApi()
        ..returnRequest = assetReturnJson(signatories: true);
      await openAssetPage(tester, api, _allDetails);

      await tap(tester, find.byTooltip('Signatories'));
      await tap(tester, find.text('Approve'));
      await _confirm(tester, 'Approve');

      expect(api.writes.single.endpoint, ApiEndpoints.erpSignatoryApprove('5'));
      await settleToasts(tester);
    });
  });
}
