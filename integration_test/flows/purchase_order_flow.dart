// A purchase order, end to end: procurement takes one more item of the
// requisition into a draft, corrects its delivery address, sends it for
// approval, and a signatory approves it. A fake ERP keeps the order between the
// steps.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/procurementManagement/purchase_order_details_screen.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';

import '../../test/helpers/fake_server.dart';
import '../../test/helpers/purchase_order_fixtures.dart';
import '../../test/helpers/rfq_fixtures.dart';
import 'app_flows.dart';

/// An ERP with one draft order, and one item of its requisition left over.
class OrderBackend {
  final writes = <RecordedRequest>[];

  String status = 'DRAFT';
  String address = 'Site Office, Dhaka';
  bool included = false;

  /// An order an employee paid cash for, bought on two shops' bills.
  bool employeePaid = false;

  Map<String, dynamic> get record {
    if (employeePaid) return employeePaidOrderJson(status: status);
    final json = orderRecordJson(
      status: status,
      statusLabel: switch (status) {
        'PENDING_APPROVAL' => 'Pending Approval',
        'APPROVED' => 'Approved',
        _ => 'Draft',
      },
      excluded: included ? const [] : [orderSourceLineJson()],
    );
    return {
      ...json,
      'delivery_address': address,
      if (included)
        'line_items': [
          ...json['line_items'] as List,
          orderLineJson(
            id: 'pol-3',
            number: 3,
            name: 'Gravel',
            quantity: '15.000',
            unitPrice: '80.000',
            taggedLine: 'line-3',
          ),
        ],
    };
  }

  FakeResponse? _answer(RecordedRequest r) {
    final query = r.uri.queryParameters;
    if (r.path.endsWith(ApiEndpoints.purchaseOrderUtils)) {
      return FakeResponse(200, {
        if (query['static'] == 'true')
          'companies': [
            {'id': 'c-1', 'reference_id': 1, 'company_name': 'TCL'},
          ],
      });
    }
    if (r.path.endsWith(ApiEndpoints.purchaseOrderDetails(orderId))) {
      return FakeResponse(200, {'data': record});
    }
    final analytics = {
      ApiEndpoints.purchaseOrderBudgetComparison(orderId): orderBudgetJson(),
      ApiEndpoints.purchaseOrderAccountingSummary(orderId):
          orderAccountingJson(),
      ApiEndpoints.purchaseOrderMaterialIssues(orderId): orderConsumptionJson(),
      ApiEndpoints.purchaseOrderStockTransfers(orderId): orderMovementJson(),
      ApiEndpoints.purchaseOrderEmployeeSettlement(orderId):
          orderSettlementJson(),
      ApiEndpoints.purchaseOrderItemPriceHistory: orderPriceHistoryJson(),
    };
    for (final entry in analytics.entries) {
      if (r.path.endsWith(entry.key)) {
        return FakeResponse(200, {'data': entry.value});
      }
    }
    if (r.method == 'GET') return null;
    if (r.path.endsWith(ApiEndpoints.purchaseOrderLineBulkCreate)) {
      writes.add(r);
      included = true;
      return const FakeResponse(200, {'message': 'Added'});
    }
    if (r.path.endsWith(ApiEndpoints.purchaseOrderUpdate(orderId))) {
      writes.add(r);
      address = (r.body as Map)['delivery_address'] as String;
      return const FakeResponse(200, {'message': 'Updated'});
    }
    if (r.path.endsWith(ApiEndpoints.purchaseOrderSubmit(orderId))) {
      writes.add(r);
      status = 'PENDING_APPROVAL';
      return const FakeResponse(200, {'message': 'Submitted'});
    }
    if (r.path.endsWith(ApiEndpoints.erpSignatoryApprove('5'))) {
      writes.add(r);
      status = 'APPROVED';
      return const FakeResponse(200, {'message': 'Approved'});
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

void purchaseOrderFlows() {
  testWidgets('an order grows, is corrected, submitted and approved', (
    tester,
  ) async {
    final backend = OrderBackend();
    await startApp(tester, signedIn: true, configure: backend.install);
    // The edit form is long: make room for all of it.
    tester.view.physicalSize = const Size(1170, 9000);

    AppRoutes.navigatorKey.currentState!.pushNamed(
      AppRoutes.purchaseOrderDetails,
      arguments: orderId,
    );
    await settle(tester);
    expect(find.byType(PurchaseOrderDetailsScreen), findsOneWidget);
    expect(find.text('Draft'), findsOneWidget);
    expect(find.text('Site Office, Dhaka'), findsOneWidget);

    // ── Take the requisition's other item into the order ────────────────────
    await _tap(tester, _tab('Line Items'));
    expect(find.text('Gravel'), findsNothing);
    expect(find.text('Not On This Order (1)'), findsOneWidget);
    await _fab(tester, 'Include Requisition Lines');
    await _tap(tester, find.text('Gravel (SKU-3)').last);
    await _tap(
      tester,
      find.widgetWithText(ElevatedButton, 'Include Selected (1)'),
    );
    expect(find.text('Gravel'), findsOneWidget);
    expect(find.textContaining('Not On This Order'), findsNothing);

    // ── Correct the delivery address ────────────────────────────────────────
    await _tap(tester, _tab('Overview'));
    await _fab(tester, 'Edit Purchase Order');
    await tester.enterText(_field('Delivery Address'), 'Depot, Gazipur');
    await settle(tester);
    await _tap(tester, find.widgetWithText(ElevatedButton, 'Save Changes'));
    await _tap(tester, _dialog('Save'));
    expect(find.text('Depot, Gazipur'), findsOneWidget);
    tester.view.physicalSize = const Size(1170, 2532);
    await settle(tester);

    // ── Send it for approval: nothing can be changed any more ───────────────
    await _fab(tester, 'Submit Purchase Order');
    await _tap(tester, _dialog('Submit'));
    expect(find.text('Pending Approval'), findsOneWidget);
    expect(find.byTooltip('Submit Purchase Order'), findsNothing);
    expect(find.byTooltip('Edit Purchase Order'), findsNothing);

    // ── A signatory approves it ─────────────────────────────────────────────
    await _tap(tester, _tab('Line Items'));
    await _tap(tester, _tab('Overview'));
    // Scrolling folded the app bar away; its icons are back at the top.
    await tester.drag(find.byType(TabBarView), const Offset(0, 800));
    await settle(tester);
    await _tap(tester, find.byTooltip('Signatories'));
    await _tap(tester, find.text('Approve'));
    await _tap(tester, _dialog('Approve'));
    expect(find.text('Approved'), findsOneWidget);

    expect(
      backend.writes.map((w) => w.method),
      everyElement(anyOf('POST', 'PATCH')),
    );
    expect(backend.writes.map((w) => w.path.split('/api').last), [
      ApiEndpoints.purchaseOrderLineBulkCreate,
      ApiEndpoints.purchaseOrderUpdate(orderId),
      ApiEndpoints.purchaseOrderSubmit(orderId),
      ApiEndpoints.erpSignatoryApprove('5'),
    ]);
    final bulk = backend.writes.first.body as Map;
    expect(
      (bulk['line_items'] as List).single['tagged_requisition_line_id'],
      'line-3',
    );
    await clearToasts(tester);
  });

  testWidgets('what an employee paid in cash is settled with the employee', (
    tester,
  ) async {
    final backend = OrderBackend()..employeePaid = true;
    await startApp(tester, signedIn: true, configure: backend.install);

    AppRoutes.navigatorKey.currentState!.pushNamed(
      AppRoutes.purchaseOrderDetails,
      arguments: orderId,
    );
    await settle(tester);

    // ── The overview names the buyer and the shops' bills ───────────────────
    expect(find.text('Shop Bills (2)'), findsOneWidget);
    expect(find.textContaining('Rahman Hardware'), findsWidgets);

    // ── The financial summary is settled with the buyer, not a supplier ─────
    await _tap(tester, _tab('Financial Summary'));
    expect(find.text('To settle with the buyer'), findsOneWidget);

    // ── The analytics tab loads what the order stands for ───────────────────
    await _tap(tester, _tab('Analytics'));
    expect(find.text('Budget Variance'), findsOneWidget);
    await _tap(tester, find.text('Compare').first);
    expect(find.text('Price Intelligence — Cement'), findsOneWidget);
    expect(find.text('Best price'), findsOneWidget);
    await tester.tapAt(const Offset(5, 5));
    await settle(tester);
    await tester.scrollUntilVisible(
      find.text('Employee Settlement'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Employee Settlement'), findsOneWidget);
    await clearToasts(tester);
  });
}
