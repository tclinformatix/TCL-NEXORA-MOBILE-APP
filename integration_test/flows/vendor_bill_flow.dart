// Vendor bills, end to end: procurement raises a bill against a supplier's
// received goods, reads it on its own page, changes the invoice number, asks
// for the three-way match, and sends it for approval. A fake ERP keeps the
// bills between the steps.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/procurementManagement/vendor_bill_details_screen.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';

import '../../test/helpers/fake_server.dart';
import '../../test/helpers/vendor_bill_fixtures.dart';
import 'app_flows.dart';

/// An ERP that holds one posted bill already and takes more.
class BillBackend {
  final bills = <Map<String, dynamic>>[
    {
      ...billJson(status: 'POSTED', matchStatus: 'MATCHED'),
      'id': '3',
      'bill_no': 'TCL-BILL-261201-0003',
      'supplier_name': 'Omega Supplies',
    },
  ];
  final writes = <RecordedRequest>[];

  Map<String, dynamic> _row(Map<String, dynamic> bill) => billRowJson(
    id: bill['id'] as String,
    billNo: bill['bill_no'] as String,
    status: bill['status'] as String,
    matchStatus: bill['match_status'] as String,
    invoiceNo: bill['supplier_invoice_no'] as String,
    supplier: bill['supplier_name'] as String,
  );

  FakeResponse? _answer(RecordedRequest r) {
    const base = '/procurement/vendor-bill';
    if (r.path.endsWith('$base/lookups/companies/')) {
      return const FakeResponse(200, {
        'results': [
          {'id': 'c-1', 'label': 'TCL'},
        ],
      });
    }
    if (r.path.endsWith('$base/lookups/suppliers/')) {
      return const FakeResponse(200, {
        'results': [
          {'id': '31', 'label': 'Delta Traders'},
        ],
      });
    }
    if (r.path.endsWith('$base/billable-grns/')) {
      return const FakeResponse(200, {'data': billableLinesJson});
    }
    if (r.method == 'GET' && r.path.endsWith('$base/fetch/')) {
      final status = r.uri.queryParameters['status'];
      final rows = [
        for (final b in bills)
          if (status == null || b['status'] == status) _row(b),
      ];
      return FakeResponse(200, {
        'count': rows.length,
        'total_pages': 1,
        'current_page': 1,
        'next': null,
        'results': rows,
      });
    }
    if (r.method == 'POST' && r.path.endsWith('$base/create/')) {
      writes.add(r);
      final body = r.body as Map;
      bills.add({
        ...billJson(),
        'id': '9',
        'bill_no': 'TCL-BILL-261223-0009',
        'supplier_invoice_no': body['supplier_invoice_no'],
      });
      return const FakeResponse(200, {
        'message': 'created',
        'data': {'id': '9', 'bill_no': 'TCL-BILL-261223-0009'},
      });
    }
    final record = RegExp(
      '$base/([^/]+)/(detail|update|match|submit-approval)/\$',
    ).firstMatch(r.path);
    if (record == null) return null;
    final id = record.group(1)!;
    final index = bills.indexWhere((b) => b['id'] == id);
    if (index < 0) return const FakeResponse(404, {'detail': 'Gone'});
    switch ((r.method, record.group(2))) {
      case ('GET', 'detail'):
        return FakeResponse(200, {'data': bills[index]});
      case ('GET', 'match'):
        return const FakeResponse(200, {'data': vendorBillMatchJson});
      case ('PUT', 'update'):
        writes.add(r);
        final body = r.body as Map;
        bills[index] = {
          ...bills[index],
          if (body.containsKey('supplier_invoice_no'))
            'supplier_invoice_no': body['supplier_invoice_no'],
        };
        return const FakeResponse(200, {'message': 'Updated'});
      case ('POST', 'submit-approval'):
        writes.add(r);
        bills[index] = {
          ...bills[index],
          'status': 'PENDING_APPROVAL',
          'status_display': 'Pending Approval',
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

Finder _confirm(String label) => find
    .descendant(of: find.byType(AlertDialog), matching: find.text(label))
    .last;

void vendorBillFlows() {
  testWidgets('a bill is raised, changed, matched and sent for approval', (
    tester,
  ) async {
    final backend = BillBackend();
    await startApp(tester, signedIn: true, configure: backend.install);

    AppRoutes.navigatorKey.currentState!.pushNamed(AppRoutes.vendorBills);
    await settle(tester);
    expect(find.text('TCL-BILL-261201-0003'), findsOneWidget);
    expect(find.text('Posted'), findsOneWidget);

    // ── Raise one against Delta Traders' received goods ─────────────────────
    await _fab(tester, 'Create Vendor Bill');
    await _tap(tester, find.text('Select a supplier…'));
    await _tap(tester, find.text('Delta Traders').last);
    await _tap(tester, find.text('Select a PO…'));
    await _tap(tester, find.text('PO-2026-0041').last);
    await tester.enterText(_field('Supplier Invoice No'), 'INV-500');
    await settle(tester);
    await _tap(tester, find.textContaining('GRN Lines'));
    await _tap(tester, find.text('Select All'));
    await _tap(tester, find.widgetWithText(ElevatedButton, 'Create Draft'));

    expect(backend.writes.single.method, 'POST');
    final created = backend.writes.single.body as Map;
    expect(created['supplier'], '31');
    expect(created['purchase_order'], 'po41');
    expect(created['supplier_invoice_no'], 'INV-500');
    expect((created['line_items'] as List).length, 2);
    // The new bill opens on its own page.
    expect(find.byType(VendorBillDetailsScreen), findsOneWidget);
    expect(find.text('TCL-BILL-261223-0009'), findsWidgets);
    expect(find.text('INV-500'), findsOneWidget);
    expect(find.text('Draft'), findsOneWidget);

    // ── Change the invoice number ───────────────────────────────────────────
    await _fab(tester, 'Edit Draft Bill');
    await tester.enterText(_field('Supplier Invoice No'), 'INV-501');
    await settle(tester);
    await _tap(tester, find.widgetWithText(ElevatedButton, 'Save Changes'));
    await _tap(tester, _confirm('Save'));
    expect(backend.writes.last.method, 'PUT');
    expect((backend.writes.last.body as Map)['supplier_invoice_no'], 'INV-501');
    expect(find.text('INV-501'), findsOneWidget);

    // ── Ask for the match: it shows in its own sheet ────────────────────────
    await _fab(tester, 'Run Match');
    expect(find.text('Three-way Match Result'), findsOneWidget);
    expect(find.text('PO Value'), findsOneWidget);
    expect(find.text('1 / 1 / 0 of 2'), findsOneWidget);
    await tester.tapAt(const Offset(5, 5));
    await settle(tester);
    expect(find.text('Three-way Match Result'), findsNothing);

    // ── Send it for approval ────────────────────────────────────────────────
    await _fab(tester, 'Submit for Approval');
    await _tap(tester, _confirm('Submit for Approval'));
    expect(backend.writes.map((w) => w.method), ['POST', 'PUT', 'POST']);
    expect(find.text('Pending Approval'), findsOneWidget);
    // Nothing can be changed any more.
    if (find.byTooltip('Collapse Actions').evaluate().isEmpty) {
      await tester.tap(find.byTooltip('Open Actions'));
      await settle(tester);
    }
    expect(find.byTooltip('Run Match'), findsOneWidget);
    expect(find.byTooltip('Edit Draft Bill'), findsNothing);
    expect(find.byTooltip('Submit for Approval'), findsNothing);
    await clearToasts(tester);
  });
}
