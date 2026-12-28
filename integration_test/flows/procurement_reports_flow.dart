// Procurement reports, end to end: procurement opens the catalogue, runs the
// vendor statement for its own company, narrows it to two vendors, then to one
// whose figures it reads. A fake ERP answers the catalogue, the filter lists
// and the preview, and records what the preview was asked for.
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/routes/app_routes.dart';

import '../../test/helpers/fake_server.dart';
import '../../test/helpers/procurement_report_fixtures.dart';
import 'app_flows.dart';

/// An ERP with the procurement report catalogue.
class ProcurementReportBackend {
  final previews = <Map<String, String>>[];

  static const _base = '/procurement/reports';

  FakeResponse? _answer(RecordedRequest r) {
    if (r.method != 'GET' || !r.path.contains(_base)) return null;
    if (r.path.endsWith('$_base/catalogue/list/')) {
      return FakeResponse(200, procurementCatalogueJson());
    }
    if (r.path.endsWith('$_base/catalogue/utils/')) {
      return const FakeResponse(200, {
        'companies': [
          {'id': 'c-1', 'reference_id': '1', 'company_name': 'Tanvir Ltd'},
        ],
        'vendor_options': [
          {'id': 'v-1', 'name': 'Shah Cement Supply'},
          {'id': 'v-2', 'name': 'Acme Traders'},
        ],
        'project_options': [
          {'id': 'p-1', 'name': 'Rampura Tower'},
        ],
        'bill_statuses': [
          {'id': 'POSTED', 'name': 'Posted'},
        ],
      });
    }
    if (r.path.endsWith('$_base/vendor-statement/preview/')) {
      previews.add(r.uri.queryParameters);
      final vendors = r.uri.queryParameters['vendors'];
      return FakeResponse(200, {
        ...procurementPreviewJson(),
        'sections': [
          {
            'kind': 'table',
            'header': 'Statement',
            'columns': [
              {'key': 'vendor', 'label': 'Vendor', 'fmt': 'text'},
              {'key': 'bill_no', 'label': 'Bill No', 'fmt': 'text'},
            ],
            'rows': [
              if (vendors == null || vendors.contains('v-1'))
                {'vendor': 'Shah Cement Supply', 'bill_no': 'VB-0001'},
              if (vendors == null || vendors.contains('v-2'))
                {'vendor': 'Acme Traders', 'bill_no': 'VB-0002'},
            ],
            'serial': true,
          },
        ],
      });
    }
    return null;
  }

  void install(FakeServer server) => server.handle(_answer);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await clearToasts(tester);
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await settle(tester);
}

void procurementReportsFlows() {
  testWidgets('a report is run, then narrowed to the vendors picked', (
    tester,
  ) async {
    final backend = ProcurementReportBackend();
    await startApp(tester, signedIn: true, configure: backend.install);

    AppRoutes.navigatorKey.currentState!.pushNamed(
      AppRoutes.procurementReports,
    );
    await settle(tester);
    expect(find.text('Vendors & Payables'), findsOneWidget);
    expect(find.text('Spend & Analysis'), findsOneWidget);

    // ── Open the vendor statement: it runs for the user's own company ────
    await _tap(tester, find.text('Vendor Statement'));
    expect(backend.previews.single['company_id'], 'c-1');
    expect(backend.previews.single.containsKey('vendors'), isFalse);
    expect(find.text('VB-0001'), findsOneWidget);
    expect(find.text('VB-0002'), findsOneWidget);

    // ── Narrow it to one vendor ───────────────────────────────────────────
    await _tap(tester, find.byTooltip('Report filters'));
    await _tap(tester, find.text('All Vendors'));
    await _tap(tester, find.text('Acme Traders').last);

    expect(backend.previews.last['vendors'], 'v-2');
    expect(find.text('VB-0002'), findsOneWidget);
    expect(find.text('VB-0001'), findsNothing);
  });
}
