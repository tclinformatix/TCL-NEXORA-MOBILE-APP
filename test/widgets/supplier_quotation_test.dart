import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/procurementManagement/supplier_quotation_details_screen.dart';
import 'package:nexora/screens/procurementManagement/supplier_quotation_screen.dart';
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
import '../helpers/supplier_quotation_fixtures.dart';

const _list = SupplierQuotationScreen();
const _details = SupplierQuotationDetailsScreen(
  id: quotationId,
  companyId: ownCompanyId,
);
final _detailsEndpoint = ApiEndpoints.supplierQuotationDetails(quotationId);

Finder _field(String label) => find.byWidgetPredicate(
  (w) => w is CustomTextFormField && (w.label?.startsWith(label) ?? false),
);

Finder _input(String label) =>
    find.descendant(of: _field(label), matching: find.byType(EditableText));

Future<void> _enter(WidgetTester tester, String label, String text) async {
  await tester.enterText(_input(label), text);
  await tester.pumpAndSettle();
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
  FakeQuotationApi api,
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

Future<void> _lineAction(
  WidgetTester tester,
  String item,
  String action,
) async {
  await tap(tester, find.byTooltip('Actions for $item'));
  await tap(tester, find.text(action));
}

void main() {
  group('Supplier quotation list', () {
    testWidgets('shows what suppliers quoted', (tester) async {
      final api = FakeQuotationApi();
      await openRaisedPage(tester, api, _list);

      expect(find.text('PRJ-1-SQ-261212-1'), findsOneWidget);
      expect(find.text('Acme Traders'), findsOneWidget);
      expect(find.text('Zenith Supply'), findsOneWidget);
      expect(find.text('Viewed'), findsOneWidget);
      expect(find.text('Submitted'), findsOneWidget);
      expect(_detail('RFQ No: PRJ-1-RFQ-261210-1'), findsNWidgets(2));
      expect(_detail('Grand Total: 26,700'), findsNWidgets(2));
      expect(_detail('Items: 2'), findsNWidgets(2));
      expect(_detail('Created By: Rahim Uddin'), findsNWidgets(2));
      expect(find.byType(StandardListCard), findsNWidgets(2));
      expect(
        api
            .callsTo(ApiEndpoints.supplierQuotationList)
            .single
            .query['company_id'],
        ownCompanyId,
      );
      // None is made here: the server makes one for each supplier asked.
      expect(find.byTooltip('Create'), findsNothing);
    });

    testWidgets('searches on the server', (tester) async {
      final api = FakeQuotationApi();
      await openRaisedPage(tester, api, _list);

      await tester.enterText(find.byType(EditableText).first, 'REQ-0042');
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();

      expect(
        api.callsTo(ApiEndpoints.supplierQuotationList).last.query['search'],
        'REQ-0042',
      );
    });

    testWidgets('filters by status, RFQ and supplier', (tester) async {
      final api = FakeQuotationApi();
      await openRaisedPage(tester, api, _list);

      await tap(tester, find.byTooltip('Filters'));
      await tap(tester, find.text('All Statuses'));
      await tap(tester, find.text('Submitted').last);
      await tap(tester, find.text('All RFQs'));
      await tap(tester, find.text('PRJ-1-RFQ-261210-1').last);
      await tap(tester, find.text('All Suppliers'));
      await tap(tester, find.text('Zenith Supply').last);

      final query = api.callsTo(ApiEndpoints.supplierQuotationList).last.query;
      expect(query['status'], 'SUBMITTED');
      expect(query['rfq'], rfqId);
      expect(query['supplier'], zenithId);
    });

    testWidgets('opens a quotation with its company', (tester) async {
      await openRaisedPage(tester, FakeQuotationApi(), _list);

      await tap(tester, find.text('Acme Traders'));

      expect(
        find.text(
          'opened ${AppRoutes.supplierQuotationDetails} '
          '(companyId: $ownCompanyId, id: $quotationId)',
        ),
        findsOneWidget,
      );
    });

    testWidgets('shows a quotation\'s history', (tester) async {
      final api = FakeQuotationApi();
      await openRaisedPage(tester, api, _list);

      await _lineAction(tester, 'Acme Traders', 'View History');

      expect(
        api.callsTo(ApiEndpoints.supplierQuotationHistoryById(quotationId)),
        hasLength(1),
      );
    });

    testWidgets('says when there is none', (tester) async {
      await openRaisedPage(tester, FakeQuotationApi()..quotations = [], _list);

      expect(find.text('No supplier quotations yet.'), findsOneWidget);
    });

    testWidgets('keeps out a user without permission', (tester) async {
      final api = FakeQuotationApi();
      await openRaisedPage(
        tester,
        api,
        _list,
        denied: {'supplier-quotation:view'},
      );

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(api.callsTo(ApiEndpoints.supplierQuotationList), isEmpty);
    });

    testWidgets('leaves out the history the user may not see', (tester) async {
      await openRaisedPage(
        tester,
        FakeQuotationApi(),
        _list,
        denied: {
          'supplier-quotation:audit-view',
          'supplier-quotation:audit-view-model',
        },
      );

      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.byTooltip('Actions for Acme Traders'), findsNothing);
    });
  });

  group('Supplier quotation page', () {
    testWidgets('has an overview and the priced items on tabs', (tester) async {
      await openRaisedPage(tester, FakeQuotationApi(), _details);

      expect(find.text('PRJ-1-SQ-261212-1'), findsWidgets);
      expect(find.text('Acme Traders (SUP-1)'), findsOneWidget);
      expect(find.text('BDT (rate 1.0000)'), findsOneWidget);
      expect(find.text('31 Jan 2099'), findsOneWidget);
      expect(find.text('Delivered to site'), findsOneWidget);
      expect(find.text('30 days'), findsOneWidget);
      expect(find.text('Prices hold for a month'), findsOneWidget);
      expect(find.text('Submitted By'), findsNothing);
      expect(find.text('Cement'), findsNothing);

      await openTab(tester, 'Line Items');

      expect(find.text('Cement'), findsOneWidget);
      expect(_detail('Quantity: 50 bag'), findsOneWidget);
      expect(_detail('Unit Price: 500'), findsOneWidget);
      expect(_detail('VAT: 1,250 (5%)'), findsOneWidget);
      expect(_detail('AIT: 500 (2%)'), findsOneWidget);
      expect(_detail('Total: 25,650'), findsOneWidget);
      expect(_detail('Notes: Delivered price'), findsOneWidget);
      // The quotation's own totals.
      expect(find.text('26,050'), findsOneWidget);
      expect(find.text('26,700'), findsOneWidget);
    });

    testWidgets('folds its app bar away on scrolling', (tester) async {
      await openRaisedPage(tester, FakeQuotationApi(), _details);

      await expectAppBarCollapsesOnEveryTab(tester);
    });

    testWidgets('opens the RFQ it answers', (tester) async {
      await openRaisedPage(tester, FakeQuotationApi(), _details);

      await tap(tester, find.text('Open RFQ'));

      expect(
        find.text(
          'opened ${AppRoutes.rfqDetails} '
          '(companyId: $ownCompanyId, id: $rfqId)',
        ),
        findsOneWidget,
      );
    });

    testWidgets('submits once confirmed', (tester) async {
      final api = FakeQuotationApi();
      await openRaisedPage(tester, api, _details);

      await tapFabAction(tester, 'Submit Quotation');
      expect(api.writes, isEmpty);
      await _confirm(tester, 'Submit');

      final write = api.writes.single;
      expect(write.method, 'POST');
      expect(write.endpoint, ApiEndpoints.supplierQuotationSubmit(quotationId));
      // Read again, to show what it became.
      expect(api.callsTo(_detailsEndpoint), hasLength(2));
      await settleToasts(tester);
    });

    testWidgets('says why the server would not submit it', (tester) async {
      final api = FakeQuotationApi()
        ..failures[ApiEndpoints.supplierQuotationSubmit(quotationId)] =
            '1 RFQ line item(s) have not been quoted.';
      await openRaisedPage(tester, api, _details);

      await tapFabAction(tester, 'Submit Quotation');
      await tester.tap(
        find
            .descendant(
              of: find.byType(AlertDialog),
              matching: find.text('Submit'),
            )
            .last,
      );
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(
        find.text('1 RFQ line item(s) have not been quoted.'),
        findsOneWidget,
      );
      await settleToasts(tester);
    });

    testWidgets('offers cancelling when the server does', (tester) async {
      final api = FakeQuotationApi()
        ..quotation = {...quotationRecordJson(), 'can_cancel': true};
      await openRaisedPage(tester, api, _details);

      await tapFabAction(tester, 'Cancel Quotation');
      await _confirm(tester, 'Cancel Quotation');

      expect(
        api.writes.single.endpoint,
        ApiEndpoints.supplierQuotationCancel(quotationId),
      );
      await settleToasts(tester);
    });

    testWidgets('sets the taxes and discount once confirmed', (tester) async {
      final api = FakeQuotationApi();
      await openRaisedPage(tester, api, _details);

      await tapFabAction(tester, 'Edit Quotation');
      await _enter(tester, 'VAT %', '101');
      await _submit(tester, 'Save Changes');
      // Confirmed first, then looked over, as on the web.
      await tester.tap(
        find
            .descendant(
              of: find.byType(AlertDialog),
              matching: find.text('Save'),
            )
            .last,
      );
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(
        find.text('VAT percentage must be between 0 and 100'),
        findsOneWidget,
      );
      expect(api.writes, isEmpty);
      await settleToasts(tester);

      await _enter(tester, 'VAT %', '7.5');
      await _enter(tester, 'Discount Amount', '50');
      await _submit(tester, 'Save Changes');
      await _confirm(tester, 'Save');

      final write = api.writes.single;
      expect(write.method, 'PATCH');
      expect(write.endpoint, ApiEndpoints.supplierQuotationUpdate(quotationId));
      expect(write.data, {
        'vat_percentage': '7.500',
        'ait_percentage': '0.000',
        'discount': '50.000',
      });
      await settleToasts(tester);
    });

    testWidgets('prices an item not yet priced', (tester) async {
      final api = FakeQuotationApi();
      await openRaisedPage(tester, api, _details);
      await openTab(tester, 'Line Items');

      await tapFabAction(tester, 'Add Line Item');
      final asked = api.callsTo(ApiEndpoints.supplierQuotationLineUtils).single;
      expect(asked.query['rfq_id'], rfqId);
      expect(asked.query['supplier_quotation_id'], quotationId);
      expect(asked.query['company_id'], ownCompanyId);

      await _expectRefused(
        tester,
        api,
        'Add Item',
        'Please select an RFQ line item',
      );
      await tap(tester, find.text('Select an item'));
      await tap(tester, find.text('Rod (SKU-3) - Required Qty: 20.000').last);
      await _expectRefused(
        tester,
        api,
        'Add Item',
        'Unit price must be zero or positive',
      );

      await _enter(tester, 'Unit Price', '100');
      await _enter(tester, 'VAT %', '10');
      await _enter(tester, 'AIT %', '5');
      await _enter(tester, 'Discount Amount', '30');
      // 20 × 100, plus 200 VAT, less 100 AIT and the discount.
      expect(find.text('2,070'), findsOneWidget);
      await _submit(tester, 'Add Item');

      final write = api.writes.single;
      expect(write.endpoint, ApiEndpoints.supplierQuotationLineCreate);
      expect(write.data, {
        'supplier_quotation_id': quotationId,
        'rfq_line_item_id': 3,
        'unit_price': '100.000',
        'value_added_tax_percentage': '10.000',
        'advance_income_tax_percentage': '5.000',
        'discount_amount': '30.000',
        'notes': '',
      });
      await settleToasts(tester);
    });

    testWidgets('changes an item\'s price', (tester) async {
      final api = FakeQuotationApi();
      await openRaisedPage(tester, api, _details);
      await openTab(tester, 'Line Items');

      await _lineAction(tester, 'Cement', 'Edit');
      await _enter(tester, 'AIT %', '200');
      await _expectRefused(
        tester,
        api,
        'Save Changes',
        'AIT percentage must be between 0 and 100',
      );
      await _enter(tester, 'AIT %', '2');
      await _enter(tester, 'Unit Price', '480');
      await _submit(tester, 'Save Changes');

      final write = api.writes.single;
      expect(write.method, 'PATCH');
      expect(
        write.endpoint,
        ApiEndpoints.supplierQuotationLineUpdate('$quotationLineId'),
      );
      expect(write.data, {
        'unit_price': '480.000',
        'value_added_tax_percentage': '5.000',
        'advance_income_tax_percentage': '2.000',
        'discount_amount': '100.000',
        'notes': 'Delivered price',
      });
      await settleToasts(tester);
    });

    testWidgets('deletes an item once confirmed', (tester) async {
      final api = FakeQuotationApi();
      await openRaisedPage(tester, api, _details);
      await openTab(tester, 'Line Items');

      await _lineAction(tester, 'Sand', 'Delete');
      expect(api.writes, isEmpty);
      await _confirm(tester, 'Delete');

      final write = api.writes.single;
      expect(write.method, 'DELETE');
      expect(write.endpoint, ApiEndpoints.supplierQuotationLineDelete('12'));
      await settleToasts(tester);
    });

    testWidgets('changes nothing once submitted', (tester) async {
      final api = FakeQuotationApi()
        ..quotation = quotationRecordJson(
          status: 'SUBMITTED',
          statusLabel: 'Submitted',
        );
      await openRaisedPage(tester, api, _details);

      expect(find.text('Karim Ali'), findsOneWidget);
      // History alone is left, on a plain button.
      expect(find.byType(ExpandableFab), findsNothing);
      expect(find.byTooltip('Audit History'), findsOneWidget);

      await openTab(tester, 'Line Items');
      expect(find.byTooltip('Add Line Item'), findsNothing);
      await tap(tester, find.byTooltip('Actions for Cement'));
      expect(find.text('Edit'), findsNothing);
      expect(find.text('Delete'), findsNothing);
      expect(find.text('View History'), findsOneWidget);
    });

    testWidgets('leaves out what the user may not do', (tester) async {
      await openRaisedPage(
        tester,
        FakeQuotationApi(),
        _details,
        denied: {
          'supplier-quotation:update',
          'supplier-quotation:submit',
          'supplier-quotation:cancel',
          'supplier-quotation:audit-view',
          'supplier-quotation:audit-view-model',
          'request-for-quotation:view',
        },
      );

      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.byType(ExpandableFab), findsNothing);
      expect(find.text('Open RFQ'), findsNothing);
    });

    testWidgets('keeps out a user without permission', (tester) async {
      final api = FakeQuotationApi();
      await openRaisedPage(
        tester,
        api,
        _details,
        denied: {'supplier-quotation:view'},
      );

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(api.callsTo(_detailsEndpoint), isEmpty);
    });

    testWidgets('offers a retry when it cannot load', (tester) async {
      final api = FakeQuotationApi()
        ..failures[_detailsEndpoint] = 'Supplier Quotation No Found.';
      await openRaisedPage(tester, api, _details);

      expect(find.text('Supplier Quotation No Found.'), findsOneWidget);
      api.failures.clear();
      await tap(tester, find.text('Retry'));

      expect(find.text('Acme Traders (SUP-1)'), findsOneWidget);
    });
  });
}
