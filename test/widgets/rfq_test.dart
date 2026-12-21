import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/procurementManagement/rfq_details_screen.dart';
import 'package:nexora/screens/procurementManagement/rfq_screen.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:nexora/widgets/cards/standard_list_card.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:nexora/widgets/general/no_permission.dart';

import '../helpers/asset_setup_fixtures.dart' show ownCompanyId;
import '../helpers/collapsing_header.dart';
import '../helpers/raised_requisition_fixtures.dart';
import '../helpers/requisition_test_app.dart'
    show openTab, settleToasts, tap, tapFabAction;
import '../helpers/rfq_fixtures.dart';

const _list = RfqScreen();
const _details = RfqDetailsScreen(id: rfqId, companyId: ownCompanyId);
final _detailsEndpoint = ApiEndpoints.rfqDetails(rfqId);

Finder _field(String label) => find.byWidgetPredicate(
  (w) => w is CustomTextFormField && (w.label?.startsWith(label) ?? false),
);

Finder _input(String label) =>
    find.descendant(of: _field(label), matching: find.byType(EditableText));

Future<void> _enter(WidgetTester tester, String label, String text) async {
  await tester.enterText(_input(label), text);
  await tester.pumpAndSettle();
}

/// The date picker opens on today, which is what OK takes.
Future<void> _pickToday(WidgetTester tester) async {
  await tap(tester, _input('Deadline'));
  await tap(tester, find.text('OK'));
}

/// Closes a dropdown by tapping outside it.
Future<void> _closePanel(WidgetTester tester) async {
  await tester.tapAt(const Offset(5, 5));
  await tester.pumpAndSettle();
}

Future<void> _openSuppliers(WidgetTester tester) =>
    tap(tester, find.text('Select suppliers'));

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
  FakeRfqApi api,
  String submit,
  String message,
) async {
  await tester.tap(find.widgetWithText(ElevatedButton, submit));
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(find.text(message), findsOneWidget);
  expect(api.writes, isEmpty);
  await settleToasts(tester);
}

Finder _detail(String text) => find.text(text, findRichText: true);

Future<void> _save(WidgetTester tester) async {
  await _submit(tester, 'Save Changes');
  await _confirm(tester, 'Save');
}

const _raiseMode = 'Request from Raised Requisitions for PO';
const _orderMode = 'Request from Purchase Orders';

Future<void> _chooseMode(
  WidgetTester tester,
  String mode, {
  String shown = 'Select RFQ creation mode',
}) async {
  await tap(tester, find.text(shown));
  await tap(tester, find.text(mode).last);
}

void main() {
  group('RFQ list', () {
    testWidgets('shows what suppliers were asked to quote', (tester) async {
      final api = FakeRfqApi();
      await openRaisedPage(tester, api, _list);

      expect(find.text('PRJ-1-RFQ-261210-1'), findsOneWidget);
      expect(find.text('Site Office'), findsOneWidget);
      expect(find.text('Central Store'), findsOneWidget);
      expect(find.text('Draft'), findsOneWidget);
      expect(find.text('Published'), findsOneWidget);
      expect(_detail('Deadline: 30 Dec 2099'), findsNWidgets(2));
      expect(_detail('Suppliers: 2'), findsNWidgets(2));
      expect(_detail('Quotations: 2'), findsNWidgets(2));
      expect(_detail('Created By: Rahim Uddin'), findsNWidgets(2));
      expect(find.byType(StandardListCard), findsNWidgets(2));
      expect(
        api.callsTo(ApiEndpoints.rfqList).single.query['company_id'],
        ownCompanyId,
      );
    });

    testWidgets('searches on the server', (tester) async {
      final api = FakeRfqApi();
      await openRaisedPage(tester, api, _list);

      await tester.enterText(find.byType(EditableText).first, 'REQ-0042');
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();

      expect(
        api.callsTo(ApiEndpoints.rfqList).last.query['search'],
        'REQ-0042',
      );
    });

    testWidgets('filters by status and supplier', (tester) async {
      final api = FakeRfqApi();
      await openRaisedPage(tester, api, _list);

      await tap(tester, find.byTooltip('Filters'));
      await tap(tester, find.text('All Statuses'));
      await tap(tester, find.text('Published').last);
      await tap(tester, find.text('All Suppliers'));
      await tap(tester, find.text('Zenith Supply').last);

      await tap(tester, find.text('All Purchase Orders'));
      await tap(tester, find.text('PO-0007').last);

      final query = api.callsTo(ApiEndpoints.rfqList).last.query;
      expect(query['status'], 'PUBLISHED');
      expect(query['supplier'], zenithId);
      expect(query['po'], orderId);
    });

    testWidgets('opens an RFQ with its company', (tester) async {
      await openRaisedPage(tester, FakeRfqApi(), _list);

      await tap(tester, find.text('Site Office'));

      expect(
        find.text(
          'opened ${AppRoutes.rfqDetails} '
          '(companyId: $ownCompanyId, id: $rfqId)',
        ),
        findsOneWidget,
      );
    });

    testWidgets('says when there is none', (tester) async {
      await openRaisedPage(tester, FakeRfqApi()..rfqs = [], _list);

      expect(find.text('No requests for quotation yet.'), findsOneWidget);
    });

    testWidgets('keeps out a user without permission', (tester) async {
      final api = FakeRfqApi();
      await openRaisedPage(
        tester,
        api,
        _list,
        denied: {'request-for-quotation:view'},
      );

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(api.callsTo(ApiEndpoints.rfqList), isEmpty);
    });

    testWidgets('leaves out what the user may not do', (tester) async {
      await openRaisedPage(
        tester,
        FakeRfqApi(),
        _list,
        denied: {
          'request-for-quotation:create',
          'request-for-quotation:audit-view-model',
          'request-for-quotation:audit-view',
        },
      );

      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.byTooltip('Actions for Site Office'), findsNothing);
    });
  });

  group('Create RFQ', () {
    Future<FakeRfqApi> openForm(WidgetTester tester) async {
      final api = FakeRfqApi();
      await openRaisedPage(tester, api, _list);
      await tapFabAction(tester, 'Create RFQ');
      return api;
    }

    Future<void> pickRaise(WidgetTester tester) async {
      await _chooseMode(tester, _raiseMode);
      await tap(tester, find.text('Select a raised requisition'));
      await tap(tester, find.text('RFP-0001 · REQ-0042').last);
    }

    testWidgets('asks first what the RFQ is for', (tester) async {
      await openForm(tester);

      expect(
        find.text('Choose a creation mode above to create your RFQ'),
        findsOneWidget,
      );
      expect(find.widgetWithText(ElevatedButton, 'Raise RFQ'), findsNothing);
      expect(find.text('Select suppliers'), findsNothing);
    });

    testWidgets('starts again when what it is for changes', (tester) async {
      await openForm(tester);
      await pickRaise(tester);
      await _enter(tester, 'Delivery Location', 'Site Office');
      await _openSuppliers(tester);
      await tap(tester, find.text('Acme Traders').last);
      await _closePanel(tester);

      await _chooseMode(tester, _orderMode, shown: _raiseMode);

      expect(
        tester
            .widget<EditableText>(_input('Delivery Location'))
            .controller
            .text,
        isEmpty,
      );
      expect(find.text('Select suppliers'), findsOneWidget);
      expect(find.text('Select a purchase order'), findsOneWidget);
    });

    testWidgets('raises one for a purchase order', (tester) async {
      final api = await openForm(tester);
      await _chooseMode(tester, _orderMode);

      await _expectRefused(
        tester,
        api,
        'Raise RFQ',
        'Choose which purchase order the RFQ is for',
      );
      await tap(tester, find.text('Select a purchase order'));
      await tap(tester, find.text('PO-0007').last);
      expect(
        api.callsTo(ApiEndpoints.rfqCapableVendors).single.query['po_id'],
        orderId,
      );
      await _openSuppliers(tester);
      await tap(tester, find.text('Acme Traders').last);
      await _closePanel(tester);
      await tap(tester, _input('Deadline'));
      await tap(tester, find.text('OK'));
      await _enter(tester, 'Delivery Location', 'Depot');
      await _expectRefused(
        tester,
        api,
        'Raise RFQ',
        'Select the terms and conditions',
      );
      await tap(tester, find.text('Select a template'));
      await tap(tester, find.text('Standard supply terms').last);
      await _expectRefused(
        tester,
        api,
        'Raise RFQ',
        'Select when the items are required',
      );
      await tap(tester, _input('Item Required Delivery Date'));
      await tap(tester, find.text('OK'));
      await _submit(tester, 'Raise RFQ');

      final write = api.writes.single;
      expect(write.endpoint, ApiEndpoints.rfqRaiseFromPo);
      expect(write.data!['po_id'], orderId);
      expect(write.data!['terms_and_conditions_id'], 5);
      expect(write.data!['item_required_delivery_date'], isNotNull);
      expect(write.data!['auto_populate_lines'], isTrue);
      expect(write.data!.containsKey('raised_for_po_id'), isFalse);
      await settleToasts(tester);
    });

    testWidgets('can leave the lines uncopied', (tester) async {
      final api = await openForm(tester);
      await pickRaise(tester);
      await _openSuppliers(tester);
      await tap(tester, find.text('Acme Traders').last);
      await _closePanel(tester);
      await _pickToday(tester);
      await _enter(tester, 'Delivery Location', 'Site Office');

      await tap(tester, find.text('Auto-populate line items from source'));
      await _submit(tester, 'Raise RFQ');

      expect(api.writes.single.data!['auto_populate_lines'], isFalse);
      await settleToasts(tester);
    });

    testWidgets('ranks the suppliers for the chosen raise', (tester) async {
      final api = await openForm(tester);
      expect(api.callsTo(ApiEndpoints.rfqCapableVendors), isEmpty);

      await pickRaise(tester);
      expect(api.callsTo(ApiEndpoints.rfqCapableVendors).single.query, {
        'company_id': ownCompanyId,
        'raised_for_po_id': raisedRequisitionId,
      });
      expect(
        find.text(
          '2 of 3 suppliers can deliver some of these items. '
          'Best matches come first.',
        ),
        findsOneWidget,
      );

      await _openSuppliers(tester);
      expect(find.text('Covers 2/2'), findsOneWidget);
      expect(find.text('Covers 1/2'), findsOneWidget);
      expect(find.text('No match'), findsOneWidget);
      expect(find.text('Cement, Sand'), findsOneWidget);
    });

    testWidgets('can leave out those who cannot deliver', (tester) async {
      await openForm(tester);
      await pickRaise(tester);

      await tap(
        tester,
        find.text('Only suppliers who can deliver these items'),
      );
      await _openSuppliers(tester);

      expect(find.text('Acme Traders'), findsOneWidget);
      expect(find.text('Nova Stationers'), findsNothing);
    });

    testWidgets('offers the plain list when ranking fails', (tester) async {
      final api = FakeRfqApi()
        ..failures[ApiEndpoints.rfqCapableVendors] = 'Boom';
      await openRaisedPage(tester, api, _list);
      await tapFabAction(tester, 'Create RFQ');

      await pickRaise(tester);
      await settleToasts(tester);
      await _openSuppliers(tester);

      expect(find.text('Acme Traders'), findsOneWidget);
      expect(find.text('No match'), findsNothing);
    });

    testWidgets('asks for what is missing', (tester) async {
      final api = await openForm(tester);

      await _chooseMode(tester, _raiseMode);
      await _expectRefused(
        tester,
        api,
        'Raise RFQ',
        'Choose which raise the RFQ is for',
      );
      await tap(tester, find.text('Select a raised requisition'));
      await tap(tester, find.text('RFP-0001 · REQ-0042').last);
      await _expectRefused(
        tester,
        api,
        'Raise RFQ',
        'Select at least one supplier',
      );
      await _openSuppliers(tester);
      await tap(tester, find.text('Acme Traders').last);
      await _closePanel(tester);
      await _expectRefused(tester, api, 'Raise RFQ', 'Select the deadline');
      await _pickToday(tester);
      await _expectRefused(
        tester,
        api,
        'Raise RFQ',
        'Enter the delivery location',
      );
    });

    testWidgets('raises it and opens it', (tester) async {
      final api = await openForm(tester);

      await pickRaise(tester);
      await _openSuppliers(tester);
      await tap(tester, find.text('Acme Traders').last);
      await tap(tester, find.text('Zenith Supply').last);
      await _closePanel(tester);
      await _pickToday(tester);
      await _enter(tester, 'Delivery Location', 'Site Office');
      await _submit(tester, 'Raise RFQ');

      final write = api.writes.single;
      expect(write.endpoint, ApiEndpoints.rfqRaiseFromRequisition);
      expect(write.data!['raised_for_po_id'], raisedRequisitionId);
      expect(write.data!['selected_supplier_ids'], [acmeId, zenithId]);
      expect(write.data!['delivery_location'], 'Site Office');
      expect(write.data!['notes'], isNull);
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

    testWidgets('keeps the form when the server refuses', (tester) async {
      final api = FakeRfqApi()
        ..failures[ApiEndpoints.rfqRaiseFromRequisition] =
            'Requisition Raised for PO must be in PENDING or RFQ status';
      await openRaisedPage(tester, api, _list);
      await tapFabAction(tester, 'Create RFQ');

      await pickRaise(tester);
      await _openSuppliers(tester);
      await tap(tester, find.text('Acme Traders').last);
      await _closePanel(tester);
      await _pickToday(tester);
      await _enter(tester, 'Delivery Location', 'Site Office');
      await _submit(tester, 'Raise RFQ');
      await settleToasts(tester);

      expect(find.widgetWithText(ElevatedButton, 'Raise RFQ'), findsOneWidget);
    });
  });

  group('RFQ page', () {
    testWidgets('has an overview and the line items on tabs', (tester) async {
      await openRaisedPage(tester, FakeRfqApi(), _details);

      expect(find.text('PRJ-1-RFQ-261210-1'), findsWidgets);
      expect(find.text('30 Dec 2099'), findsOneWidget);
      expect(find.text('REQ-0042'), findsOneWidget);
      expect(find.text('Acme Traders'), findsOneWidget);
      expect(find.text('1 of 2'), findsOneWidget);
      expect(find.text('Quote delivered prices'), findsOneWidget);
      expect(find.text('Cement'), findsNothing);

      await openTab(tester, 'Line Items');

      expect(find.text('Cement'), findsOneWidget);
      expect(_detail('Quantity: 10.5'), findsOneWidget);
      expect(_detail('Source Quantity: 50'), findsOneWidget);
      expect(_detail('Description: Grade 43'), findsOneWidget);
      expect(_detail('Source Type: Requisition'), findsNWidgets(2));
    });

    testWidgets('folds its app bar away on scrolling', (tester) async {
      await openRaisedPage(tester, FakeRfqApi(), _details);

      await expectAppBarCollapsesOnEveryTab(tester);
    });

    testWidgets('opens the raise and the requisition it came from', (
      tester,
    ) async {
      await openRaisedPage(tester, FakeRfqApi(), _details);

      await tap(tester, find.text('Open Raise'));

      expect(
        find.text(
          'opened ${AppRoutes.raisedRequisitionDetails} '
          '(companyId: $ownCompanyId, id: $raisedRequisitionId)',
        ),
        findsOneWidget,
      );
    });

    testWidgets('leads to a supplier\'s quotation', (tester) async {
      await openRaisedPage(tester, FakeRfqApi(), _details);

      await tap(tester, find.text('Acme Traders'));

      expect(
        find.text(
          'opened ${AppRoutes.supplierQuotationDetails} '
          '(companyId: $ownCompanyId, id: sq-1)',
        ),
        findsOneWidget,
      );
    });

    testWidgets('publishes a draft once confirmed', (tester) async {
      final api = FakeRfqApi();
      await openRaisedPage(tester, api, _details);

      await tapFabAction(tester, 'Publish RFQ');
      await _confirm(tester, 'Publish');

      expect(api.writes.single.endpoint, ApiEndpoints.rfqPublish(rfqId));
      // Read again, to show what it became.
      expect(api.callsTo(_detailsEndpoint), hasLength(2));
      await settleToasts(tester);
    });

    testWidgets('cancels once confirmed', (tester) async {
      final api = FakeRfqApi();
      await openRaisedPage(tester, api, _details);

      await tapFabAction(tester, 'Cancel RFQ');
      await _confirm(tester, 'Cancel RFQ');

      expect(api.writes.single.endpoint, ApiEndpoints.rfqCancel(rfqId));
      await settleToasts(tester);
    });

    testWidgets('edits a draft', (tester) async {
      final api = FakeRfqApi();
      await openRaisedPage(tester, api, _details);

      await tapFabAction(tester, 'Edit RFQ');
      expect(
        api.callsTo(ApiEndpoints.rfqCapableVendors).single.query['rfq_id'],
        rfqId,
      );
      // Matching is only offered as a filter on a new RFQ.
      expect(
        find.text('Only suppliers who can deliver these items'),
        findsNothing,
      );
      await _enter(tester, 'Delivery Location', 'Depot');
      await _submit(tester, 'Save Changes');
      expect(api.writes, isEmpty);
      await _confirm(tester, 'Save');

      final write = api.writes.single;
      expect(write.method, 'PATCH');
      expect(write.endpoint, ApiEndpoints.rfqUpdate(rfqId));
      expect(write.data, {
        'selected_supplier_ids': [acmeId, zenithId],
        'deadline': '2099-12-30',
        'delivery_location': 'Depot',
        'notes': 'Quote delivered prices',
        'item_required_delivery_date': null,
        'terms_and_conditions_id': null,
      });
      await settleToasts(tester);
    });

    testWidgets('shows and edits one for a purchase order', (tester) async {
      final api = FakeRfqApi()..rfq = rfqFromOrderJson();
      await openRaisedPage(tester, api, _details);

      expect(find.text('Purchase Order'), findsWidgets);
      expect(find.text('PO-0007'), findsWidgets);
      expect(find.text('Terms & Conditions ID'), findsOneWidget);
      expect(find.text('20 Dec 2099'), findsOneWidget);
      expect(find.text('Open Raise'), findsNothing);
      expect(find.text('Open Requisition'), findsNothing);

      await tapFabAction(tester, 'Edit RFQ');
      await _save(tester);

      final write = api.writes.single;
      expect(write.data!['item_required_delivery_date'], '2099-12-20');
      expect(write.data!['terms_and_conditions_id'], 5);
      await settleToasts(tester);
    });

    testWidgets('keeps the form open when saving is not confirmed', (
      tester,
    ) async {
      final api = FakeRfqApi();
      await openRaisedPage(tester, api, _details);
      await tapFabAction(tester, 'Edit RFQ');

      await _submit(tester, 'Save Changes');
      await _confirm(tester, 'Cancel');

      expect(api.writes, isEmpty);
      expect(
        find.widgetWithText(ElevatedButton, 'Save Changes'),
        findsOneWidget,
      );
    });

    testWidgets('edits a line', (tester) async {
      final api = FakeRfqApi();
      await openRaisedPage(tester, api, _details);
      await openTab(tester, 'Line Items');

      await tap(tester, find.byTooltip('Actions for Cement'));
      await tap(tester, find.text('Edit'));
      await _enter(tester, 'Quantity', '0');
      await _expectRefused(
        tester,
        api,
        'Save Changes',
        'The quantity must be more than zero',
      );
      await _enter(tester, 'Quantity', '45.5');
      await _submit(tester, 'Save Changes');

      final write = api.writes.single;
      expect(write.endpoint, ApiEndpoints.rfqLineUpdate(rfqLineId));
      expect(write.data, {'quantity': '45.500', 'description': 'Grade 43'});
      await settleToasts(tester);
    });

    testWidgets('changes nothing once published', (tester) async {
      final api = FakeRfqApi()
        ..rfq = rfqRecordJson(status: 'PUBLISHED', statusLabel: 'Published');
      await openRaisedPage(tester, api, _details);

      await tap(tester, find.byTooltip('Open Actions'));
      expect(find.byTooltip('Edit RFQ'), findsNothing);
      expect(find.byTooltip('Publish RFQ'), findsNothing);
      expect(find.byTooltip('Cancel RFQ'), findsOneWidget);

      await openTab(tester, 'Line Items');
      await tap(tester, find.byTooltip('Actions for Cement'));
      expect(find.text('Edit'), findsNothing);
      expect(find.text('View History'), findsOneWidget);
    });

    testWidgets('leaves out what the user may not do', (tester) async {
      await openRaisedPage(
        tester,
        FakeRfqApi(),
        _details,
        denied: {
          'request-for-quotation:update',
          'request-for-quotation:publish',
          'request-for-quotation:cancel',
          'request-for-quotation:audit-view',
          'request-for-quotation:audit-view-model',
          'raised-requisitions-for-purchase:view',
          'requisition-list:view',
        },
      );

      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.byType(ExpandableFab), findsNothing);
      expect(find.text('Open Raise'), findsNothing);
      expect(find.text('Open Requisition'), findsNothing);
    });

    testWidgets('keeps out a user without permission', (tester) async {
      final api = FakeRfqApi();
      await openRaisedPage(
        tester,
        api,
        _details,
        denied: {'request-for-quotation:view'},
      );

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(api.callsTo(_detailsEndpoint), isEmpty);
    });

    testWidgets('offers a retry when it cannot load', (tester) async {
      final api = FakeRfqApi()..failures[_detailsEndpoint] = 'RFQ not found.';
      await openRaisedPage(tester, api, _details);

      expect(find.text('RFQ not found.'), findsOneWidget);
      api.failures.clear();
      await tap(tester, find.text('Retry'));

      expect(find.text('30 Dec 2099'), findsOneWidget);
    });
  });
}
