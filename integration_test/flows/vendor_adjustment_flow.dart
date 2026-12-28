// Vendor adjustments, end to end: procurement raises one for a supplier by
// asking for the suggestion on a bill, reads it on its own page, then sends it
// for approval, approves it and posts it. A fake ERP keeps the adjustments
// between the steps.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/procurementManagement/vendor_adjustment_details_screen.dart';

import '../../test/helpers/fake_server.dart';
import '../../test/helpers/vendor_adjustment_fixtures.dart';
import 'app_flows.dart';

/// An ERP that holds one posted adjustment already and takes more.
class AdjustmentBackend {
  final adjustments = <Map<String, dynamic>>[
    {
      ...adjustmentJson(status: 'POSTED', journalEntryNo: 'JV-0003'),
      'id': '3',
      'adjustment_no': 'TCL-VADJ-261201-0003',
      'supplier_name': 'Omega Supplies',
    },
  ];
  final writes = <RecordedRequest>[];

  Map<String, dynamic> _row(Map<String, dynamic> a) => adjustmentRowJson(
    id: a['id'] as String,
    adjustmentNo: a['adjustment_no'] as String,
    status: a['status'] as String,
    supplier: a['supplier_name'] as String,
  );

  /// What a transition moves the adjustment to.
  static const _moves = {
    'submit': 'SUBMITTED',
    'approve': 'APPROVED',
    'post': 'POSTED',
  };

  FakeResponse? _answer(RecordedRequest r) {
    const base = '/procurement/vendor-adjustment';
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
    if (r.path.endsWith('$base/lookups/open-credits/')) {
      return const FakeResponse(200, {'results': openCreditsJson});
    }
    if (r.path.endsWith('$base/lookups/open-bills/')) {
      return const FakeResponse(200, {'results': openBillsJson});
    }
    if (r.path.endsWith('$base/suggest/')) {
      return const FakeResponse(200, {
        'results': [
          {
            'advance': 71,
            'vendor_bill': 7,
            'amount': '1000.000',
            'ait_released': '50.000',
            'ap_settled': '950.000',
          },
        ],
      });
    }
    if (r.method == 'GET' && r.path.endsWith('$base/fetch/')) {
      final status = r.uri.queryParameters['status'];
      final rows = [
        for (final a in adjustments)
          if (status == null || a['status'] == status) _row(a),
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
      adjustments.add({
        ...adjustmentJson(),
        'id': '9',
        'adjustment_no': 'TCL-VADJ-261223-0009',
        'narration': body['narration'],
      });
      return const FakeResponse(200, {
        'id': '9',
        'adjustment_no': 'TCL-VADJ-261223-0009',
      });
    }
    final record = RegExp(
      '$base/([^/]+)/(detail|update|submit|approve|post)/\$',
    ).firstMatch(r.path);
    if (record == null) return null;
    final id = record.group(1)!;
    final index = adjustments.indexWhere((a) => a['id'] == id);
    if (index < 0) return const FakeResponse(404, {'detail': 'Gone'});
    final action = record.group(2)!;
    if (action == 'detail') return FakeResponse(200, adjustments[index]);
    writes.add(r);
    if (action == 'update') {
      adjustments[index] = {
        ...adjustments[index],
        'narration': (r.body as Map)['narration'],
      };
    } else {
      final status = _moves[action]!;
      adjustments[index] = {
        ...adjustments[index],
        'status': status,
        'status_display': vendorAdjustmentStatusWords[status],
      };
    }
    return FakeResponse(200, adjustments[index]);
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

/// Picks [tooltip] from the page's button, opening it first when it is a menu.
Future<void> _fab(WidgetTester tester, String tooltip) async {
  await clearToasts(tester);
  if (find.byTooltip('Collapse Actions').evaluate().isEmpty &&
      find.byTooltip('Open Actions').evaluate().isNotEmpty) {
    await tester.tap(find.byTooltip('Open Actions'));
    await settle(tester);
  }
  await tester.tap(find.byTooltip(tooltip));
  await settle(tester);
}

Finder _confirm(String label) => find
    .descendant(of: find.byType(AlertDialog), matching: find.text(label))
    .last;

void vendorAdjustmentFlows() {
  testWidgets('an adjustment is raised, approved and posted', (tester) async {
    final backend = AdjustmentBackend();
    await startApp(tester, signedIn: true, configure: backend.install);

    AppRoutes.navigatorKey.currentState!.pushNamed(AppRoutes.vendorAdjustments);
    await settle(tester);
    expect(find.text('TCL-VADJ-261201-0003'), findsOneWidget);
    expect(find.text('Posted'), findsOneWidget);

    // ── Raise one for Delta Traders from the suggestion on a bill ───────────
    await _fab(tester, 'Create Vendor Adjustment');
    await _tap(tester, find.text('Suppliers holding an advance or credit'));
    await _tap(tester, find.text('Delta Traders').last);
    await _tap(tester, find.textContaining('Open Bills'));
    await _tap(tester, find.byTooltip('Suggest for TCL-BILL-261210-0001'));
    expect(find.text('Line 1'), findsOneWidget);
    await _tap(tester, find.widgetWithText(ElevatedButton, 'Create Draft'));

    expect(backend.writes.single.method, 'POST');
    final created = backend.writes.single.body as Map;
    expect(created['supplier'], '31');
    final lines = created['lines'] as List;
    expect(lines, hasLength(1));
    expect(lines.single['advance'], '71');
    expect(lines.single['vendor_bill'], '7');
    expect(lines.single['amount'], 1000);
    // The new adjustment opens on its own page.
    expect(find.byType(VendorAdjustmentDetailsScreen), findsOneWidget);
    expect(find.text('TCL-VADJ-261223-0009'), findsWidgets);
    expect(find.text('Draft'), findsOneWidget);

    // ── Send it for approval ────────────────────────────────────────────────
    await _fab(tester, 'Submit for Approval');
    await _tap(tester, _confirm('Submit'));
    expect(find.text('Submitted'), findsOneWidget);

    // ── Approve it ──────────────────────────────────────────────────────────
    await _fab(tester, 'Approve Adjustment');
    await _tap(tester, _confirm('Approve'));
    expect(find.text('Approved'), findsOneWidget);

    // ── Post it to the ledger ───────────────────────────────────────────────
    await _fab(tester, 'Post to Ledger');
    await _tap(tester, _confirm('Post'));
    expect(backend.writes.map((w) => w.path.split('/').reversed.elementAt(1)), [
      'create',
      'submit',
      'approve',
      'post',
    ]);
    expect(find.text('Posted'), findsOneWidget);
    // Only a reversal is left to do.
    if (find.byTooltip('Collapse Actions').evaluate().isEmpty) {
      await tester.tap(find.byTooltip('Open Actions'));
      await settle(tester);
    }
    expect(find.byTooltip('Reverse Adjustment'), findsOneWidget);
    expect(find.byTooltip('Post to Ledger'), findsNothing);
    expect(find.byTooltip('Approve Adjustment'), findsNothing);
    await clearToasts(tester);
  });
}
