// A supplier's quotation, end to end: procurement opens it from the RFQ, prices
// the item still missing, sets the discount and submits it. A fake ERP keeps the
// quotation between the steps.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/procurementManagement/rfq_details_screen.dart';
import 'package:nexora/screens/procurementManagement/supplier_quotation_details_screen.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';

import '../../test/helpers/fake_server.dart';
import '../../test/helpers/rfq_fixtures.dart';
import '../../test/helpers/supplier_quotation_fixtures.dart';
import 'app_flows.dart';

/// An ERP with one published RFQ and Acme's quotation for it, one item short.
class QuotationBackend {
  final writes = <RecordedRequest>[];

  /// The RFQ's supplier leads to [quotationId].
  final Map<String, dynamic> rfq = {
    ...rfqRecordJson(status: 'PUBLISHED', statusLabel: 'Published'),
    'selected_suppliers_info': [
      {
        'id': acmeId,
        'supplier_name': 'Acme Traders',
        'supplier_quotation_pk': quotationId,
      },
    ],
  };

  Map<String, dynamic> quotation = {
    ...quotationRecordJson(),
    'line_items': [quotationLineJson()],
  };

  FakeResponse? _answer(RecordedRequest r) {
    final query = r.uri.queryParameters;
    if (r.path.endsWith(ApiEndpoints.rfqDetails(rfqId))) {
      return FakeResponse(200, {'data': rfq});
    }
    if (r.path.endsWith(ApiEndpoints.supplierQuotationUtils)) {
      return FakeResponse(200, {
        if (query['static'] == 'true')
          'companies': [
            {'id': 'c-1', 'reference_id': 1, 'company_name': 'TCL'},
          ],
      });
    }
    if (r.path.endsWith(ApiEndpoints.supplierQuotationLineUtils)) {
      return FakeResponse(200, {
        'rfq_lines': [
          rfqLineJson(id: '2', number: 2, name: 'Sand', quantity: '10.000'),
        ],
      });
    }
    if (r.path.endsWith(ApiEndpoints.supplierQuotationDetails(quotationId))) {
      return FakeResponse(200, {'data': quotation});
    }
    if (r.method == 'POST' &&
        r.path.endsWith(ApiEndpoints.supplierQuotationLineCreate)) {
      writes.add(r);
      quotation = {
        ...quotation,
        'line_items': [
          ...quotation['line_items'] as List,
          quotationLineJson(
            id: 12,
            number: 2,
            name: 'Sand',
            quantity: '10.000',
            unitPrice: '100.000',
            subtotal: 1000,
            vat: '0.000',
            ait: '0.000',
            discount: '0.000',
            total: '1000.000',
            notes: '',
          ),
        ],
      };
      return const FakeResponse(201, {'message': 'Added'});
    }
    if (r.method == 'PATCH' &&
        r.path.endsWith(ApiEndpoints.supplierQuotationUpdate(quotationId))) {
      writes.add(r);
      quotation = {...quotation, 'discount_amount': '250.000'};
      return const FakeResponse(200, {'message': 'Updated'});
    }
    if (r.method == 'POST' &&
        r.path.endsWith(ApiEndpoints.supplierQuotationSubmit(quotationId))) {
      writes.add(r);
      quotation = {
        ...quotation,
        'quotation_status': 'SUBMITTED',
        'status_display': 'Submitted',
        'can_submit': false,
        'can_edit': false,
      };
      return const FakeResponse(200, {'message': 'Submitted'});
    }
    return null;
  }

  void install(FakeServer server) => server.handle(_answer);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  // A toast from the last step may sit over what is tapped next.
  await clearToasts(tester);
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await settle(tester);
}

/// Opens the expandable button, then picks [tooltip] from it.
Future<void> _fab(WidgetTester tester, String tooltip) async {
  await clearToasts(tester);
  if (find.byTooltip('Collapse Actions').evaluate().isEmpty) {
    await tester.tap(find.byTooltip('Open Actions'));
    await settle(tester);
  }
  await tester.tap(find.byTooltip(tooltip));
  await settle(tester);
}

Finder _field(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (w) => w is CustomTextFormField && (w.label?.startsWith(label) ?? false),
  ),
  matching: find.byType(EditableText),
);

Finder _tab(String title) =>
    find.descendant(of: find.byType(TabBar), matching: find.text(title));

Finder _dialog(String text) => find
    .descendant(of: find.byType(AlertDialog), matching: find.text(text))
    .last;

void supplierQuotationFlows() {
  testWidgets('a quotation is priced in full and submitted', (tester) async {
    final backend = QuotationBackend();
    await startApp(tester, signedIn: true, configure: backend.install);

    AppRoutes.navigatorKey.currentState!.pushNamed(
      AppRoutes.rfqDetails,
      arguments: rfqId,
    );
    await settle(tester);
    expect(find.byType(RfqDetailsScreen), findsOneWidget);

    // ── Open the supplier's quotation ───────────────────────────────────────
    await _tap(tester, find.text('Acme Traders'));
    expect(find.byType(SupplierQuotationDetailsScreen), findsOneWidget);
    expect(find.text('Viewed'), findsOneWidget);

    // ── Price the item it is missing ────────────────────────────────────────
    await _tap(tester, _tab('Line Items'));
    await _fab(tester, 'Add Line Item');
    await _tap(tester, find.text('Select an item'));
    await _tap(tester, find.text('Sand (SKU-2) - Required Qty: 10.000').last);
    await tester.enterText(_field('Unit Price'), '100');
    await settle(tester);
    await _tap(tester, find.widgetWithText(ElevatedButton, 'Add Item'));
    expect(find.text('Sand'), findsOneWidget);

    // ── Give a discount on the whole, confirmed first ───────────────────────
    await _tap(tester, _tab('Overview'));
    await _fab(tester, 'Edit Quotation');
    await tester.enterText(_field('Discount Amount'), '250');
    await settle(tester);
    await _tap(tester, find.widgetWithText(ElevatedButton, 'Save Changes'));
    await _tap(tester, _dialog('Save'));

    // ── Submit it: nothing more can be changed ──────────────────────────────
    await _fab(tester, 'Submit Quotation');
    await _tap(tester, _dialog('Submit'));
    expect(find.text('Submitted'), findsOneWidget);
    expect(find.byTooltip('Edit Quotation'), findsNothing);
    expect(backend.writes.map((w) => w.method), ['POST', 'PATCH', 'POST']);
    expect((backend.writes.first.body as Map)['rfq_line_item_id'], 2);

    // ── Back on the RFQ it answers ──────────────────────────────────────────
    // The system's back: the app bar may have folded away with the scroll.
    await clearToasts(tester);
    AppRoutes.navigatorKey.currentState!.pop();
    await settle(tester);
    expect(find.byType(RfqDetailsScreen), findsOneWidget);
    await clearToasts(tester);
  });
}
