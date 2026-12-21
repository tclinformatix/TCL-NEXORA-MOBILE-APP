// Raising a requisition for purchase, end to end: procurement raises an
// approved requisition, reads the items it raised, corrects the remarks, filters
// the list from the summary, and deletes the raise. A fake ERP keeps the raises
// between the steps.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/attendance/widgets/analytics_kpi_tile.dart';
import 'package:nexora/screens/procurementManagement/raised_requisition_details_screen.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:nexora/widgets/cards/standard_list_card.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';

import '../../test/helpers/fake_server.dart';
import '../../test/helpers/raised_requisition_fixtures.dart';
import 'app_flows.dart';

/// An ERP that holds one raise already and takes more.
class RaisedBackend {
  final raises = <Map<String, dynamic>>[
    raisedRowJson(id: 'raise-1', number: 'RFP-0001', project: 'Road Works'),
  ];
  final writes = <RecordedRequest>[];
  String remarks = '';

  Map<String, dynamic> _statistics(List<Map<String, dynamic>> rows) {
    int count(String status) => rows.where((r) => r['status'] == status).length;
    return {
      'total_count': rows.length,
      'status_breakdown': {
        'PENDING': {'label': 'Pending', 'count': count('PENDING')},
        'PO_CREATED': {'label': 'PO Created', 'count': count('PO_CREATED')},
      },
    };
  }

  FakeResponse? _answer(RecordedRequest r) {
    const base = '/procurement/purchase-order/raised-for-po';
    if (r.path.endsWith(
      '/procurement/utils/requisition-raised-for-po/utils/',
    )) {
      final query = r.uri.queryParameters;
      return FakeResponse(200, {
        if (query['static'] == 'true') ...{
          'companies': [
            {'id': 'c-1', 'reference_id': 1, 'company_name': 'TCL'},
          ],
          'raised_for_po_status': {
            'PENDING': 'Pending',
            'PO_CREATED': 'PO Created',
          },
        },
        if (query['requisitions'] == 'true')
          'requisitions': {
            'count': 1,
            'next': null,
            'results': [
              {'id': approvedRequisitionId, 'requisition_no': 'REQ-0042'},
            ],
          },
        if (query['requisition_lines'] == 'true')
          'requisition_lines': [
            raisedLineJson(),
            raisedLineJson(id: 'line-2', number: 2, name: 'Sand', quantity: 10),
          ],
      });
    }
    if (r.method == 'GET' && r.path.endsWith('$base/fetch/')) {
      final status = r.uri.queryParameters['status'];
      final rows = [
        for (final row in raises)
          if (status == null || row['status'] == status) row,
      ];
      return FakeResponse(200, {
        'count': rows.length,
        'total_pages': 1,
        'current_page': 1,
        'next': null,
        'results': rows,
        'statistics': _statistics(rows),
      });
    }
    if (r.method == 'POST' && r.path.endsWith(ApiEndpoints.raisedForPoRaise)) {
      writes.add(r);
      remarks = (r.body as Map)['remarks'] as String;
      raises.add(
        raisedRowJson(id: 'raise-9', number: 'RFP-0009', remarks: remarks),
      );
      return const FakeResponse(200, {'id': 'raise-9', 'raise_no': 'RFP-0009'});
    }
    final record = RegExp(
      '$base/([^/]+)/(detail|update|delete)/\$',
    ).firstMatch(r.path);
    if (record == null) return null;
    final id = record.group(1)!;
    switch ((r.method, record.group(2))) {
      case ('GET', 'detail'):
        final row = raises.where((x) => x['id'] == id).firstOrNull;
        if (row == null) return const FakeResponse(404, {'detail': 'Gone'});
        return FakeResponse(200, {
          ...raisedRecordJson(),
          ...row,
          'remarks': id == 'raise-9' ? remarks : row['remarks'],
        });
      case ('PUT', 'update'):
        writes.add(r);
        remarks = (r.body as Map)['remarks'] as String;
        return const FakeResponse(200, {'message': 'Updated'});
      case ('DELETE', 'delete'):
        writes.add(r);
        raises.removeWhere((x) => x['id'] == id);
        return const FakeResponse(200, {'message': 'Deleted'});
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

void raisedRequisitionFlows() {
  testWidgets('a requisition is raised, read, corrected and deleted', (
    tester,
  ) async {
    final backend = RaisedBackend();
    final server = await startApp(
      tester,
      signedIn: true,
      configure: backend.install,
    );

    AppRoutes.navigatorKey.currentState!.pushNamed(
      AppRoutes.raisedRequisitions,
    );
    await settle(tester);
    expect(find.text('RFP-0001'), findsOneWidget);

    // ── The summary filters the list ────────────────────────────────────────
    await _tap(tester, find.byTooltip('Raised Requisition Summary'));
    expect(find.byType(AnalyticsKpiTile), findsWidgets);
    await _tap(tester, find.widgetWithText(AnalyticsKpiTile, 'PO Created'));
    expect(
      server.requests
          .where((r) => r.path.endsWith('/raised-for-po/fetch/'))
          .last
          .uri
          .queryParameters['status'],
      'PO_CREATED',
    );
    expect(find.text('RFP-0001'), findsNothing);
    await _tap(tester, find.byTooltip('Raised Requisition Summary'));
    await _tap(tester, find.widgetWithText(AnalyticsKpiTile, 'PO Created'));
    expect(find.text('RFP-0001'), findsOneWidget);

    // ── Raise the whole requisition ─────────────────────────────────────────
    await _fab(tester, 'Raise Requisition');
    await _tap(tester, find.text('Select a requisition'));
    await _tap(tester, find.text('REQ-0042').last);
    await tester.enterText(_field('Remarks'), 'Needed next week');
    await settle(tester);
    await _tap(
      tester,
      find.widgetWithText(ElevatedButton, 'Raise Requisition'),
    );

    expect(backend.writes.single.method, 'POST');
    expect((backend.writes.single.body as Map)['raise_entire'], isTrue);
    // The new raise opens on its own page.
    expect(find.byType(RaisedRequisitionDetailsScreen), findsOneWidget);
    expect(find.text('RFP-0009'), findsWidgets);
    expect(find.text('Needed next week'), findsOneWidget);

    // ── Its items are a tab, a card each, and the total ─────────────────────
    expect(find.byType(StandardListCard), findsNothing);
    await _tap(
      tester,
      find.descendant(
        of: find.byType(TabBar),
        matching: find.text('Raised Line Items'),
      ),
    );
    expect(find.byType(StandardListCard), findsNWidgets(2));
    expect(find.text('Cement'), findsOneWidget);
    expect(find.text('Sand'), findsOneWidget);
    expect(find.text('Total · 2 items'), findsOneWidget);
    expect(find.text('36,000'), findsOneWidget);

    // ── Correct the remarks ─────────────────────────────────────────────────
    await _tap(
      tester,
      find.descendant(of: find.byType(TabBar), matching: find.text('Overview')),
    );
    await _fab(tester, 'Edit Remarks');
    await tester.enterText(_field('Remarks'), 'Deliver to the north gate');
    await settle(tester);
    await _tap(tester, find.widgetWithText(ElevatedButton, 'Save Changes'));
    await _tap(
      tester,
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Save'),
      ),
    );
    expect(backend.remarks, 'Deliver to the north gate');
    expect(find.text('Deliver to the north gate'), findsOneWidget);

    // ── Delete it: back on the list, without it ─────────────────────────────
    await _fab(tester, 'Delete Raised Requisition');
    await _tap(
      tester,
      find
          .descendant(
            of: find.byType(AlertDialog),
            matching: find.text('Delete'),
          )
          .last,
    );
    expect(backend.writes.map((w) => w.method), ['POST', 'PUT', 'DELETE']);
    expect(backend.raises.map((r) => r['id']), ['raise-1']);
    expect(find.byType(RaisedRequisitionDetailsScreen), findsNothing);
    expect(find.text('RFP-0009'), findsNothing);
    expect(find.text('RFP-0001'), findsOneWidget);
    await clearToasts(tester);
  });
}
