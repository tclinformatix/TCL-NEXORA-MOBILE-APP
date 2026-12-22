// A comparative statement, end to end: procurement awards each item to the
// supplier it prefers, sends the statement for approval, and a signatory
// approves it, which makes the purchase orders. A fake ERP keeps the statement
// between the steps.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/procurementManagement/comparative_statement_details_screen.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';

import '../../test/helpers/comparative_statement_fixtures.dart';
import '../../test/helpers/fake_server.dart';
import '../../test/helpers/rfq_fixtures.dart';
import 'app_flows.dart';

/// An ERP with one draft statement, nothing yet awarded.
class ComparisonBackend {
  final writes = <RecordedRequest>[];

  String status = 'DRAFT';
  Map<String, dynamic>? cementAward;
  bool sandAwarded = false;
  List<Map<String, dynamic>> orders = const [];

  Map<String, dynamic> get record => comparisonRecordJson(
    status: status,
    statusLabel: switch (status) {
      'PENDING_APPROVAL' => 'Pending Approval',
      'APPROVED' => 'Approved',
      _ => 'Draft',
    },
    cementAward: cementAward,
    sandAwarded: sandAwarded,
    orders: orders,
  );

  FakeResponse? _answer(RecordedRequest r) {
    final query = r.uri.queryParameters;
    if (r.path.endsWith(ApiEndpoints.comparisonUtils)) {
      return FakeResponse(200, {
        if (query['static'] == 'true')
          'companies': [
            {'id': 'c-1', 'reference_id': 1, 'company_name': 'TCL'},
          ],
      });
    }
    if (r.path.endsWith(ApiEndpoints.comparisonDetails(comparisonId))) {
      return FakeResponse(200, {'data': record});
    }
    if (r.method != 'POST') return null;
    if (r.path.endsWith(ApiEndpoints.comparisonAwardLine(comparisonId))) {
      writes.add(r);
      final body = r.body as Map;
      final line = body['rfq_line_item_id'];
      if (line == 1) {
        cementAward = body['supplier_quotation_line_id'] == null
            ? null
            : comparisonAwardJson(
                supplierId: zenithId,
                supplier: 'Zenith Supply',
                line: zenithCementPrice,
              );
      } else {
        sandAwarded = body['supplier_quotation_line_id'] != null;
      }
      return const FakeResponse(200, {'message': 'Awarded'});
    }
    if (r.path.endsWith(ApiEndpoints.comparisonSubmit(comparisonId))) {
      writes.add(r);
      status = 'PENDING_APPROVAL';
      return const FakeResponse(200, {'message': 'Submitted'});
    }
    if (r.path.endsWith(ApiEndpoints.erpSignatoryApprove('5'))) {
      writes.add(r);
      // Approving the last layer approves the statement and makes the orders.
      status = 'APPROVED';
      orders = const [
        {'po': 'po-1', 'po_no': 'PO-0007'},
        {'po': 'po-2', 'po_no': 'PO-0008'},
      ];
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

void comparativeStatementFlows() {
  testWidgets('a statement is awarded, submitted and approved', (tester) async {
    final backend = ComparisonBackend();
    await startApp(tester, signedIn: true, configure: backend.install);

    AppRoutes.navigatorKey.currentState!.pushNamed(
      AppRoutes.comparativeStatementDetails,
      arguments: comparisonId,
    );
    await settle(tester);
    expect(find.byType(ComparativeStatementDetailsScreen), findsOneWidget);
    expect(find.text('Draft'), findsOneWidget);

    // ── Award the items ─────────────────────────────────────────────────────
    await _tap(tester, _tab('Comparison'));
    expect(find.text('Unawarded'), findsNWidgets(2));
    await _tap(tester, find.byTooltip('Actions for Cement'));
    await _tap(tester, find.text('Award to Zenith Supply'));
    await tester.enterText(_field('Award Notes'), 'Lowest price');
    await settle(tester);
    await _tap(tester, find.widgetWithText(ElevatedButton, 'Award'));
    expect(find.text('Awarded: Zenith Supply'), findsOneWidget);

    await _tap(tester, find.byTooltip('Actions for Sand'));
    await _tap(tester, find.text('Award to Acme Traders'));
    await _tap(tester, find.widgetWithText(ElevatedButton, 'Award'));
    expect(find.text('Unawarded'), findsNothing);

    // ── Send it for approval: the awards are fixed ──────────────────────────
    await _tap(tester, _tab('Overview'));
    await _fab(tester, 'Submit Comparative Statement');
    await _tap(tester, _dialog('Submit'));
    expect(find.text('Pending Approval'), findsOneWidget);
    expect(find.byTooltip('Submit Comparative Statement'), findsNothing);
    await _tap(tester, _tab('Comparison'));
    expect(find.byTooltip('Actions for Cement'), findsNothing);

    // ── A signatory approves it, which makes the orders ─────────────────────
    await _tap(tester, _tab('Overview'));
    // Scrolling folded the app bar away; its icons are back at the top.
    await tester.drag(find.byType(TabBarView), const Offset(0, 800));
    await settle(tester);
    await _tap(tester, find.byTooltip('Signatories'));
    await _tap(tester, find.text('Approve'));
    await _tap(tester, _dialog('Approve'));
    expect(find.text('Approved'), findsOneWidget);
    await _tap(tester, find.text('View Purchase Orders'));
    expect(find.text('PO-0007'), findsOneWidget);
    expect(find.text('PO-0008'), findsOneWidget);

    expect(backend.writes.map((w) => w.method), everyElement('POST'));
    expect(backend.writes.map((w) => w.path.split('/api').last), [
      ApiEndpoints.comparisonAwardLine(comparisonId),
      ApiEndpoints.comparisonAwardLine(comparisonId),
      ApiEndpoints.comparisonSubmit(comparisonId),
      ApiEndpoints.erpSignatoryApprove('5'),
    ]);
    expect((backend.writes.first.body as Map)['award_notes'], 'Lowest price');
    await clearToasts(tester);
  });
}
