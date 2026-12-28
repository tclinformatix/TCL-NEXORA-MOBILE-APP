import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/procurementManagement/raised_requisition_details_screen.dart';
import 'package:nexora/screens/procurementManagement/raised_requisition_screen.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:nexora/screens/attendance/widgets/analytics_kpi_tile.dart';
import 'package:nexora/widgets/cards/info_card.dart';
import 'package:nexora/widgets/cards/standard_list_card.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:nexora/widgets/general/no_permission.dart';

import '../helpers/collapsing_header.dart';
import '../helpers/asset_setup_fixtures.dart' show ownCompanyId;
import '../helpers/raised_requisition_fixtures.dart';
import '../helpers/rfq_fixtures.dart';
import '../helpers/requisition_test_app.dart'
    show openTab, settleToasts, tap, tapFabAction;

const _list = RaisedRequisitionScreen();
const _details = RaisedRequisitionDetailsScreen(id: raisedRequisitionId);
final _detailsEndpoint = ApiEndpoints.raisedForPoDetails(raisedRequisitionId);

AnalyticsKpiTile _tile(String label) =>
    find.widgetWithText(AnalyticsKpiTile, label).evaluate().single.widget
        as AnalyticsKpiTile;

Map<String, dynamic> _recordWithoutItems() => {
  ...raisedRecordJson(),
  'line_items': <Map<String, dynamic>>[],
};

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
  FakeRaisedApi api,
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
  group('Raised requisition list', () {
    testWidgets('shows what has been raised', (tester) async {
      final api = FakeRaisedApi();
      await openRaisedPage(tester, api, _list);

      expect(find.text('RFP-0001'), findsOneWidget);
      expect(find.text('Bridge Works'), findsOneWidget);
      expect(find.text('Road Works'), findsOneWidget);
      expect(
        find.text('Requisition: REQ-0042', findRichText: true),
        findsNWidgets(2),
      );
      expect(find.text('Items: 2', findRichText: true), findsNWidgets(2));
      expect(
        find.text('Remarks: Urgent for site', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.text('Created By: Rahim Uddin', findRichText: true),
        findsNWidgets(2),
      );
      expect(
        api.callsTo(ApiEndpoints.raisedForPoList).single.query['company_id'],
        ownCompanyId,
      );
    });

    testWidgets('keeps the summary out of the list until it is asked for', (
      tester,
    ) async {
      await openRaisedPage(tester, FakeRaisedApi(), _list);

      expect(find.byType(AnalyticsKpiTile), findsNothing);
      expect(find.byTooltip('Raised Requisition Summary'), findsOneWidget);
    });

    testWidgets('adds up the statuses in the summary modal', (tester) async {
      await openRaisedPage(tester, FakeRaisedApi(), _list);

      await tap(tester, find.byTooltip('Raised Requisition Summary'));

      expect(find.text('Total Raises'), findsOneWidget);
      expect(_tile('Total Raises').value, '2');
      expect(_tile('Pending').value, '1');
      expect(_tile('RFQ In Progress').value, '0');
      expect(_tile('PO Created').value, '1');
      expect(_tile('Pending').isSelected, isFalse);

      await tap(tester, find.byTooltip('Close'));
      expect(find.byType(AnalyticsKpiTile), findsNothing);
    });

    testWidgets('filters to a status when its tile is tapped', (tester) async {
      final api = FakeRaisedApi();
      await openRaisedPage(tester, api, _list);

      await tap(tester, find.byTooltip('Raised Requisition Summary'));
      await tap(tester, find.widgetWithText(AnalyticsKpiTile, 'PO Created'));
      // The sheet closes on a pick.
      expect(find.byType(AnalyticsKpiTile), findsNothing);
      expect(
        api.callsTo(ApiEndpoints.raisedForPoList).last.query['status'],
        'PO_CREATED',
      );

      // It is shown as chosen, and says it matches rather than totals.
      await tap(tester, find.byTooltip('Raised Requisition Summary'));
      expect(find.text('Matching Raises'), findsOneWidget);
      expect(_tile('PO Created').isSelected, isTrue);
      expect(_tile('Pending').isSelected, isFalse);

      // Tapping it again lifts the filter.
      await tap(tester, find.widgetWithText(AnalyticsKpiTile, 'PO Created'));
      expect(
        api
            .callsTo(ApiEndpoints.raisedForPoList)
            .last
            .query
            .containsKey('status'),
        isFalse,
      );
    });

    testWidgets('switches from one status to another', (tester) async {
      final api = FakeRaisedApi();
      await openRaisedPage(tester, api, _list);

      await tap(tester, find.byTooltip('Raised Requisition Summary'));
      await tap(tester, find.widgetWithText(AnalyticsKpiTile, 'PO Created'));
      await tap(tester, find.byTooltip('Raised Requisition Summary'));
      await tap(tester, find.widgetWithText(AnalyticsKpiTile, 'Pending'));

      expect(
        api.callsTo(ApiEndpoints.raisedForPoList).last.query['status'],
        'PENDING',
      );
    });

    testWidgets('offers no summary without permission to view', (tester) async {
      await openRaisedPage(
        tester,
        FakeRaisedApi(),
        _list,
        denied: {'raised-requisitions-for-purchase:view'},
      );

      expect(find.byTooltip('Raised Requisition Summary'), findsNothing);
    });

    testWidgets('opens a raise', (tester) async {
      await openRaisedPage(tester, FakeRaisedApi(), _list);

      await tap(tester, find.text('Bridge Works'));

      expect(
        find.text(
          'opened ${AppRoutes.raisedRequisitionDetails} '
          '(companyId: $ownCompanyId, id: $raisedRequisitionId)',
        ),
        findsOneWidget,
      );
    });

    testWidgets('filters by everything in the drawer', (tester) async {
      final api = FakeRaisedApi();
      await openRaisedPage(tester, api, _list);
      await tap(tester, find.byTooltip('Filters'));

      await _pick(tester, 'All Requisitions', 'REQ-0043');
      await _pick(tester, 'All Statuses', 'RFQ In Progress');
      await tap(tester, _field('Raised From'));
      await tap(tester, find.text('OK'));

      final query = api.callsTo(ApiEndpoints.raisedForPoList).last.query;
      expect(query['requisition'], 'other-req');
      expect(query['status'], 'RFQ');
      expect(query['date_from'], matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')));

      await tap(tester, find.text('Reset Filters'));
      expect(
        api.callsTo(ApiEndpoints.raisedForPoList).last.query.keys,
        unorderedEquals(['company_id', 'page', 'page_size']),
      );
    });

    testWidgets('reads an ERP without the utils refactor', (tester) async {
      final api = FakeRaisedApi(legacy: true);
      await openRaisedPage(tester, api, _list);
      await tap(tester, find.byTooltip('Filters'));

      await _pick(tester, 'All Requisitions', 'REQ-0043');

      expect(
        api.callsTo(ApiEndpoints.raisedForPoList).last.query['requisition'],
        'other-req',
      );
    });

    testWidgets('only offers to delete one still pending', (tester) async {
      final api = FakeRaisedApi();
      await openRaisedPage(tester, api, _list);

      await tap(tester, find.byTooltip('Actions for Road Works'));
      expect(find.text('Delete'), findsNothing);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();

      await tap(tester, find.byTooltip('Actions for Bridge Works'));
      await tap(tester, find.text('Delete'));
      await _confirm(tester, 'Delete');

      expect(api.writes.single.method, 'DELETE');
      expect(
        api.writes.single.endpoint,
        ApiEndpoints.raisedForPoDelete(raisedRequisitionId),
      );
      expect(api.callsTo(ApiEndpoints.raisedForPoList), hasLength(2));
      await settleToasts(tester);
    });

    testWidgets('says so when there are none', (tester) async {
      final api = FakeRaisedApi()..rows = [];
      await openRaisedPage(tester, api, _list);

      expect(
        find.text('No requisitions have been raised yet.'),
        findsOneWidget,
      );
    });

    testWidgets('offers a retry when the list fails', (tester) async {
      final api = FakeRaisedApi()
        ..failures[ApiEndpoints.raisedForPoList] = 'ERP is down';
      await openRaisedPage(tester, api, _list);

      expect(find.text('ERP is down'), findsOneWidget);
      api.failures.clear();
      await tap(tester, find.text('Retry'));

      expect(find.text('Bridge Works'), findsOneWidget);
    });

    testWidgets('shows nothing without permission to view', (tester) async {
      final api = FakeRaisedApi();
      await openRaisedPage(
        tester,
        api,
        _list,
        denied: {'raised-requisitions-for-purchase:view'},
      );

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(api.callsTo(ApiEndpoints.raisedForPoList), isEmpty);
    });

    testWidgets('leaves out what the user may not do', (tester) async {
      await openRaisedPage(
        tester,
        FakeRaisedApi(),
        _list,
        denied: {
          'raised-requisitions-for-purchase:create',
          'raised-requisitions-for-purchase:delete',
        },
      );

      expect(find.byType(ExpandableFab), findsNothing);
      expect(find.byTooltip('Raise Requisition'), findsNothing);
      await tap(tester, find.byTooltip('Actions for Bridge Works'));
      expect(find.text('Delete'), findsNothing);
    });
  });

  group('Raise requisition', () {
    Future<FakeRaisedApi> openForm(WidgetTester tester) async {
      final api = FakeRaisedApi();
      await openRaisedPage(tester, api, _list);
      await tapFabAction(tester, 'Raise Requisition');
      return api;
    }

    testWidgets('needs a requisition', (tester) async {
      final api = await openForm(tester);

      await _expectRefused(
        tester,
        api,
        'Raise Requisition',
        'Select an approved requisition',
      );
    });

    testWidgets('raises the whole requisition and opens it', (tester) async {
      final api = await openForm(tester);
      await _pick(tester, 'Select a requisition', 'REQ-0042');
      await _enter(tester, 'Remarks', 'Needed next week');

      await _submit(tester, 'Raise Requisition');

      expect(api.writes.single.method, 'POST');
      expect(api.writes.single.endpoint, ApiEndpoints.raisedForPoRaise);
      expect(api.writes.single.data, {
        'requisition_id': approvedRequisitionId,
        'raise_entire': true,
        'remarks': 'Needed next week',
      });
      // The list is read again, and the new raise is opened.
      expect(api.callsTo(ApiEndpoints.raisedForPoList), hasLength(2));
      expect(
        find.text(
          'opened ${AppRoutes.raisedRequisitionDetails} '
          '(companyId: $ownCompanyId, id: raise-9)',
        ),
        findsOneWidget,
      );
      await settleToasts(tester);
    });

    testWidgets('raises only the items ticked', (tester) async {
      final api = await openForm(tester);
      await _pick(tester, 'Select a requisition', 'REQ-0042');
      await tap(tester, find.text('Selected items'));

      // The line with no quantity cannot be raised, so it is not offered.
      expect(find.text('1. Cement'), findsOneWidget);
      expect(find.text('2. Sand'), findsOneWidget);
      expect(find.text('3. Gravel'), findsNothing);
      expect(
        api.callsTo(ApiEndpoints.raisedForPoUtils).last.query['requisition_id'],
        approvedRequisitionId,
      );

      await tap(tester, find.text('2. Sand'));
      await _submit(tester, 'Raise Requisition');

      expect(api.writes.single.data, {
        'requisition_id': approvedRequisitionId,
        'raise_entire': false,
        'line_item_ids': ['line-1'],
        'remarks': '',
      });
      await settleToasts(tester);
    });

    testWidgets('needs at least one item when choosing items', (tester) async {
      final api = await openForm(tester);
      await _pick(tester, 'Select a requisition', 'REQ-0042');
      await tap(tester, find.text('Selected items'));
      await tap(tester, find.text('All items'));

      await _expectRefused(
        tester,
        api,
        'Raise Requisition',
        'Select at least one item to raise',
      );
    });

    testWidgets("tells of the lines the server left out", (tester) async {
      final api = FakeRaisedApi()
        ..raiseReply = {
          'id': 'raise-9',
          'raise_no': 'RFP-0009',
          'skipped_line_items_message':
              'The following line item(s) were not raised: [3]',
        };
      await openRaisedPage(tester, api, _list);
      await tapFabAction(tester, 'Raise Requisition');
      await _pick(tester, 'Select a requisition', 'REQ-0042');

      await tester.tap(
        find.widgetWithText(ElevatedButton, 'Raise Requisition'),
      );
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(
        find.text(
          'Raised as RFP-0009. The following line item(s) were not raised: [3]',
        ),
        findsOneWidget,
      );
      await settleToasts(tester);
    });

    testWidgets('keeps the form when the server refuses', (tester) async {
      final api = FakeRaisedApi()
        ..failures[ApiEndpoints.raisedForPoRaise] =
            'Some line items have already been raised';
      await openRaisedPage(tester, api, _list);
      await tapFabAction(tester, 'Raise Requisition');
      await _pick(tester, 'Select a requisition', 'REQ-0042');

      await tester.tap(
        find.widgetWithText(ElevatedButton, 'Raise Requisition'),
      );
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(
        find.text('Some line items have already been raised'),
        findsOneWidget,
      );
      // Still on the form, with the choice kept.
      expect(find.text('REQ-0042'), findsWidgets);
      expect(
        find.widgetWithText(ElevatedButton, 'Raise Requisition'),
        findsOneWidget,
      );
      await settleToasts(tester);
    });
  });

  group('Raising an RFQ from a raise', () {
    testWidgets('asks the suppliers for the raise on the page', (tester) async {
      final api = FakeRfqApi();
      await openRaisedPage(tester, api, _details);

      await tapFabAction(tester, 'Raise RFQ');
      // The raise is fixed, and the suppliers are ranked for its items.
      expect(find.text('RFP-0001'), findsWidgets);
      expect(api.callsTo(ApiEndpoints.rfqCapableVendors).single.query, {
        'company_id': ownCompanyId,
        'raised_for_po_id': raisedRequisitionId,
      });

      await tap(tester, find.text('Select suppliers'));
      await tap(tester, find.text('Acme Traders').last);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      await tap(
        tester,
        find.descendant(
          of: _field('Deadline'),
          matching: find.byType(EditableText),
        ),
      );
      await tap(tester, find.text('OK'));
      await _enter(tester, 'Delivery Location', 'Site Office');
      await _submit(tester, 'Raise RFQ');

      final write = api.writes.single;
      expect(write.endpoint, ApiEndpoints.rfqRaiseFromRequisition);
      expect(write.data!['raised_for_po_id'], raisedRequisitionId);
      expect(write.data!['selected_supplier_ids'], [acmeId]);
      expect(write.data!['auto_populate_lines'], isTrue);
      expect(
        find.text(
          'opened ${AppRoutes.rfqDetails} '
          '(companyId: $ownCompanyId, id: rfq-9)',
        ),
        findsOneWidget,
      );
      await settleToasts(tester);
    });

    testWidgets('is offered only while the raise is pending', (tester) async {
      final api = FakeRfqApi()
        ..record = raisedRecordJson(status: 'RFQ', statusLabel: 'On RFQ');
      await openRaisedPage(tester, api, _details);

      // History alone is left, on a plain button.
      expect(find.byType(ExpandableFab), findsNothing);
      expect(find.byTooltip('Raise RFQ'), findsNothing);
    });

    testWidgets('is not offered without permission to create RFQs', (
      tester,
    ) async {
      await openRaisedPage(
        tester,
        FakeRfqApi(),
        _details,
        denied: {'request-for-quotation:create'},
      );
      await tap(tester, find.byTooltip('Open Actions'));

      expect(find.byTooltip('Raise RFQ'), findsNothing);
    });
  });

  group('Raised requisition page', () {
    testWidgets('folds its app bar away on scrolling', (tester) async {
      await openRaisedPage(tester, FakeRaisedApi(), _details);

      await expectAppBarCollapsesOnEveryTab(tester);
    });

    testWidgets('shows the overview first, without the items', (tester) async {
      await openRaisedPage(tester, FakeRaisedApi(), _details);

      for (final title in ['Overview', 'Raised Line Items']) {
        expect(
          find.descendant(of: find.byType(TabBar), matching: find.text(title)),
          findsOneWidget,
        );
      }
      for (final card in ['Overview', 'Requisition', 'Remarks']) {
        expect(
          find.widgetWithText(InfoCardDetailed, card),
          findsAtLeastNWidgets(1),
        );
      }
      expect(find.text('Pending'), findsOneWidget);
      expect(find.text('Salma Akter'), findsOneWidget);
      expect(find.text('Urgent for site'), findsOneWidget);
      // The items are a tab of their own.
      expect(find.text('Cement'), findsNothing);
      expect(find.byType(StandardListCard), findsNothing);
    });

    testWidgets('lists the raised items in cards with the total under them', (
      tester,
    ) async {
      await openRaisedPage(tester, FakeRaisedApi(), _details);

      await openTab(tester, 'Raised Line Items');

      expect(find.byType(StandardListCard), findsNWidgets(2));
      expect(find.text('Cement'), findsOneWidget);
      expect(find.text('Sand'), findsOneWidget);
      expect(find.text('#1'), findsOneWidget);
      expect(find.text('#2'), findsOneWidget);
      expect(find.text('SKU-1 · General Item'), findsOneWidget);
      expect(find.text('Not Ordered'), findsNWidgets(2));
      expect(find.text('Quantity: 50 bag', findRichText: true), findsOneWidget);
      expect(
        find.text('Unit Price: 600', findRichText: true),
        findsNWidgets(2),
      );
      expect(
        find.text('Specification: Grade 43', findRichText: true),
        findsOneWidget,
      );
      // 50 × 600 and 10 × 600.
      expect(
        find.text('Line Total: 30,000', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.text('Line Total: 6,000', findRichText: true),
        findsOneWidget,
      );

      // The total comes after the last card.
      expect(find.text('Total · 2 items'), findsOneWidget);
      expect(find.text('36,000'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Total · 2 items')).dy,
        greaterThan(
          tester.getBottomLeft(find.byType(StandardListCard).last).dy,
        ),
      );
    });

    testWidgets('says so when nothing has been raised', (tester) async {
      final api = FakeRaisedApi()..record = _recordWithoutItems();
      await openRaisedPage(tester, api, _details);

      await openTab(tester, 'Raised Line Items');

      expect(find.text('No items have been raised.'), findsOneWidget);
      expect(find.byType(StandardListCard), findsNothing);
      expect(find.textContaining('Total'), findsNothing);
    });

    testWidgets('keeps the actions where they belong', (tester) async {
      await openRaisedPage(tester, FakeRaisedApi(), _details);

      expect(find.byType(ExpandableFab), findsOneWidget);
      await openTab(tester, 'Raised Line Items');
      // Only the history opens from the items.
      expect(find.byTooltip('Audit History'), findsOneWidget);
      expect(find.byTooltip('Edit Remarks'), findsNothing);
      expect(find.byTooltip('Delete Raised Requisition'), findsNothing);
    });

    testWidgets('links to the requisition', (tester) async {
      await openRaisedPage(tester, FakeRaisedApi(), _details);

      await tap(tester, find.text('Open Requisition'));

      expect(
        find.text(
          'opened ${AppRoutes.requisitionDetails} $approvedRequisitionId',
        ),
        findsOneWidget,
      );
    });

    testWidgets('edits the remarks of a pending raise', (tester) async {
      final api = FakeRaisedApi();
      await openRaisedPage(tester, api, _details);

      await tapFabAction(tester, 'Edit Remarks');
      await _submit(tester, 'Save Changes');
      await tap(
        tester,
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Save'),
        ),
      );
      expect(api.writes, isEmpty);
      await settleToasts(tester);

      await _enter(tester, 'Remarks', 'Deliver to the north gate');
      await _submit(tester, 'Save Changes');
      expect(api.writes, isEmpty);
      await tap(
        tester,
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Save'),
        ),
      );

      expect(api.writes.single.method, 'PUT');
      expect(
        api.writes.single.endpoint,
        ApiEndpoints.raisedForPoUpdate(raisedRequisitionId),
      );
      expect(api.writes.single.data, {'remarks': 'Deliver to the north gate'});
      expect(api.callsTo(_detailsEndpoint), hasLength(2));
      await settleToasts(tester);
    });

    testWidgets('deletes after asking', (tester) async {
      final api = FakeRaisedApi();
      await openRaisedPage(tester, api, _details);

      await tapFabAction(tester, 'Delete Raised Requisition');
      await _confirm(tester, 'Delete');

      expect(api.writes.single.method, 'DELETE');
      expect(
        api.writes.single.endpoint,
        ApiEndpoints.raisedForPoDelete(raisedRequisitionId),
      );
      await settleToasts(tester);
    });

    testWidgets('can only be read once it is past pending', (tester) async {
      final api = FakeRaisedApi()
        ..record = raisedRecordJson(
          status: 'PO_CREATED',
          statusLabel: 'PO Created',
        );
      await openRaisedPage(tester, api, _details);

      expect(find.byType(ExpandableFab), findsNothing);
      expect(find.byTooltip('Audit History'), findsOneWidget);
      expect(find.text('PO Created'), findsOneWidget);
    });

    testWidgets('leaves out what the user may not do', (tester) async {
      await openRaisedPage(
        tester,
        FakeRaisedApi(),
        _details,
        denied: {
          'raised-requisitions-for-purchase:update',
          'raised-requisitions-for-purchase:delete',
          'raised-requisitions-for-purchase:audit-view',
          'requisition-list:view',
          'request-for-quotation:create',
        },
      );

      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.text('Open Requisition'), findsNothing);
    });

    testWidgets('offers a retry when it cannot load', (tester) async {
      final api = FakeRaisedApi()..failures[_detailsEndpoint] = 'Not found';
      await openRaisedPage(tester, api, _details);

      expect(find.text('Not found'), findsOneWidget);
      api.failures.clear();
      await tap(tester, find.text('Retry'));

      expect(find.text('Salma Akter'), findsOneWidget);
    });
  });
}
