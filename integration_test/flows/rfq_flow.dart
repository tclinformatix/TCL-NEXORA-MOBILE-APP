// A request for quotation, end to end: procurement opens a pending raise, asks
// the suppliers who can deliver it for quotes, corrects a quantity and publishes
// the request. A fake ERP keeps the RFQ and the raise between the steps.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/procurementManagement/raised_requisition_details_screen.dart';
import 'package:nexora/screens/procurementManagement/rfq_details_screen.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';

import '../../test/helpers/fake_server.dart';
import '../../test/helpers/raised_requisition_fixtures.dart';
import '../../test/helpers/rfq_fixtures.dart';
import 'app_flows.dart';

/// An ERP with one pending raise and no RFQ for it yet.
class RfqBackend {
  final writes = <RecordedRequest>[];

  Map<String, dynamic>? rfq;

  FakeResponse? _answer(RecordedRequest r) {
    final query = r.uri.queryParameters;
    if (r.path.endsWith('/procurement/utils/rfq/capable-vendors/')) {
      return FakeResponse(200, capableVendorsJson());
    }
    if (r.path.endsWith('/procurement/utils/rfq/utils/')) {
      return FakeResponse(200, {
        if (query['static'] == 'true') ...{
          'companies': [
            {'id': 'c-1', 'reference_id': 1, 'company_name': 'TCL'},
          ],
          'status': {'DRAFT': 'Draft', 'PUBLISHED': 'Published'},
        },
      });
    }
    if (r.path.endsWith(ApiEndpoints.raisedForPoDetails(raisedRequisitionId))) {
      return FakeResponse(200, {
        ...raisedRecordJson(),
        if (rfq != null) ...{'status': 'RFQ', 'status_display': 'On RFQ'},
        if (rfq != null) ...{'can_edit': false, 'can_delete': false},
      });
    }
    if (r.method == 'POST' &&
        r.path.endsWith(ApiEndpoints.rfqRaiseFromRequisition)) {
      writes.add(r);
      rfq = rfqRecordJson();
      return const FakeResponse(201, {
        'message': 'RFQ raised.',
        'data': {'id': rfqId, 'rfq_no': 'PRJ-1-RFQ-261210-1'},
      });
    }
    if (r.path.endsWith(ApiEndpoints.rfqDetails(rfqId))) {
      return FakeResponse(200, {'data': rfq});
    }
    if (r.method == 'PATCH' &&
        r.path.endsWith(ApiEndpoints.rfqLineUpdate(rfqLineId))) {
      writes.add(r);
      final lines = [
        for (final line in rfq!['line_items'] as List)
          {
            ...line as Map<String, dynamic>,
            if (line['id'] == rfqLineId)
              'quantity': (r.body as Map)['quantity'],
          },
      ];
      rfq = {...rfq!, 'line_items': lines};
      return const FakeResponse(200, {'message': 'Updated'});
    }
    if (r.method == 'POST' && r.path.endsWith(ApiEndpoints.rfqPublish(rfqId))) {
      writes.add(r);
      rfq = {
        ...rfq!,
        'status': 'PUBLISHED',
        'status_display': 'Published',
        'can_publish': false,
      };
      return const FakeResponse(200, {'message': 'Published'});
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

void rfqFlows() {
  testWidgets('a raise goes out for quotation and is published', (
    tester,
  ) async {
    final backend = RfqBackend();
    await startApp(tester, signedIn: true, configure: backend.install);

    AppRoutes.navigatorKey.currentState!.pushNamed(
      AppRoutes.raisedRequisitionDetails,
      arguments: raisedRequisitionId,
    );
    await settle(tester);
    expect(find.byType(RaisedRequisitionDetailsScreen), findsOneWidget);

    // ── Ask the suppliers who can deliver it ────────────────────────────────
    await _fab(tester, 'Raise RFQ');
    await _tap(tester, find.text('Select suppliers'));
    expect(find.text('Covers 2/2'), findsOneWidget);
    await _tap(tester, find.text('Acme Traders').last);
    // Outside the dropdown, which closes it.
    await tester.tapAt(const Offset(5, 5));
    await settle(tester);
    await _tap(tester, _field('Deadline'));
    await _tap(tester, find.text('OK'));
    await tester.enterText(_field('Delivery Location'), 'Site Office');
    await settle(tester);
    await _tap(tester, find.widgetWithText(ElevatedButton, 'Raise RFQ'));

    expect(backend.writes.single.method, 'POST');
    expect((backend.writes.single.body as Map)['selected_supplier_ids'], [
      acmeId,
    ]);
    // The new RFQ opens on its own page, as a draft.
    expect(find.byType(RfqDetailsScreen), findsOneWidget);
    expect(find.text('Draft'), findsOneWidget);

    // ── Ask for a little less cement ────────────────────────────────────────
    await _tap(tester, _tab('Line Items'));
    await _tap(tester, find.byTooltip('Actions for Cement'));
    await _tap(tester, find.text('Edit'));
    await tester.enterText(_field('Quantity'), '45');
    await settle(tester);
    await _tap(tester, find.widgetWithText(ElevatedButton, 'Save Changes'));
    expect(find.text('Quantity: 45', findRichText: true), findsOneWidget);

    // ── Publish it: nothing more can be changed ─────────────────────────────
    await _tap(tester, _tab('Overview'));
    await _fab(tester, 'Publish RFQ');
    await _tap(
      tester,
      find
          .descendant(
            of: find.byType(AlertDialog),
            matching: find.text('Publish'),
          )
          .last,
    );
    expect(find.text('Published'), findsOneWidget);
    expect(backend.writes.map((w) => w.method), ['POST', 'PATCH', 'POST']);

    // ── Back on the raise, which is now on an RFQ ───────────────────────────
    // The system's back: the app bar may have folded away with the scroll.
    await clearToasts(tester);
    AppRoutes.navigatorKey.currentState!.pop();
    await settle(tester);
    expect(find.byType(RaisedRequisitionDetailsScreen), findsOneWidget);
    expect(find.text('On RFQ'), findsOneWidget);
    await clearToasts(tester);
  });
}
