import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/reports/report_catalogue_models.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/repositories/reportRepositories/report_catalogue_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/procurementManagement/procurement_reports_screen.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:nexora/widgets/filters/multi_select_searchable_dropdown.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/procurement_report_fixtures.dart';
import '../helpers/requisition_report_fixtures.dart';
import '../helpers/requisition_test_app.dart';

String _preview(String slug) => ApiEndpoints.procurementReportPreview(slug);

Future<void> _openCatalogue(
  WidgetTester tester,
  FakeProcurementReportApi api, {
  Set<String> denied = const {},
  ReportDownloads? downloads,
}) async {
  tester.view.physicalSize = const Size(420, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: ReportAuthProvider()),
        ChangeNotifierProvider<PermissionsProvider>.value(
          value: RequisitionPermissions(denied),
        ),
        Provider<ReportCatalogueRepository>.value(
          value: ReportCatalogueRepository(
            apiService: api,
            downloadManager: downloads ?? ReportDownloads(),
          ),
        ),
      ],
      child: ToastificationWrapper(
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          navigatorKey: AppRoutes.navigatorKey,
          home: const ProcurementReportsScreen(),
          onGenerateRoute: (settings) => MaterialPageRoute<void>(
            settings: settings,
            builder: (_) => const ProcurementReportScreen(),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _openReport(
  WidgetTester tester,
  FakeProcurementReportApi api, {
  String title = 'Vendor Statement',
  Set<String> denied = const {},
  ReportDownloads? downloads,
}) async {
  await _openCatalogue(tester, api, denied: denied, downloads: downloads);
  await tap(tester, find.text(title));
}

Future<void> _openFilters(WidgetTester tester) =>
    tap(tester, find.byTooltip('Report filters'));

/// Closes the open option panel of a multi-select by tapping its field.
Future<void> _closePanel(WidgetTester tester) async {
  await tester.tapAt(const Offset(5, 5));
  await tester.pumpAndSettle();
}

void main() {
  test('reads a filter that takes several values', () {
    final report = ReportCatalogueResponse.fromJson(
      procurementCatalogueJson(),
    ).groups.first.reports.first;
    final vendors = report.filters.singleWhere((f) => f.key == 'vendors');

    expect(vendors.type, 'multiselect');
    expect(vendors.source, 'vendor_options');
    expect(vendors.placeholder, 'All Vendors');
    expect(report.hasSearchFilter, isTrue);
  });

  testWidgets('lists the groups and runs a report for the user\'s company', (
    tester,
  ) async {
    final api = FakeProcurementReportApi();
    await _openCatalogue(tester, api);

    expect(find.text('Procurement Reports'), findsWidgets);
    expect(find.text('Vendors & Payables'), findsOneWidget);
    expect(find.text('Spend & Analysis'), findsOneWidget);
    expect(find.text('Delivery & Bill Statement'), findsOneWidget);

    await tap(tester, find.text('Vendor Statement'));

    expect(find.text('VB-0001'), findsOneWidget);
    expect(find.text('Billed'), findsOneWidget);
    expect(api.lastPreview['company_id'], ownCompanyId);
    expect(api.lastPreview['date_from'], '2026-11-10');
    expect(api.lastPreview['date_to'], '2026-12-10');
    expect(api.lastPreview.containsKey('vendors'), isFalse);
  });

  testWidgets('sends the vendors picked as one comma-separated list', (
    tester,
  ) async {
    final api = FakeProcurementReportApi();
    await _openReport(tester, api);
    await _openFilters(tester);

    await tap(tester, find.text('All Vendors'));
    await tap(tester, find.text('Shah Cement Supply').last);
    expect(api.lastPreview['vendors'], 'v-1');
    await tap(tester, find.text('Rahman Hardware').last);

    expect(api.lastPreview['vendors'], 'v-1,v-3');
    expect(find.text('Acme Traders'), findsOneWidget);
  });

  testWidgets('takes a vendor off the list again', (tester) async {
    final api = FakeProcurementReportApi();
    await _openReport(tester, api);
    await _openFilters(tester);

    await tap(tester, find.text('All Vendors'));
    await tap(tester, find.text('Shah Cement Supply').last);
    await tap(tester, find.text('Acme Traders').last);
    expect(api.lastPreview['vendors'], 'v-1,v-2');
    await _closePanel(tester);

    // Each pick is a chip; its cross takes it off, and with none left the
    // filter goes.
    // The chips' own: a dropdown above them has a cross of its own.
    final crosses = find.descendant(
      of: find.byWidgetPredicate((w) => w is MultiSelectSearchableDropdown),
      matching: find.byIcon(Icons.close_rounded),
    );
    await tap(tester, crosses.first);
    expect(api.lastPreview['vendors'], 'v-2');
    await tap(tester, crosses.first);
    expect(api.lastPreview.containsKey('vendors'), isFalse);
    expect(find.text('All Vendors'), findsOneWidget);
  });

  testWidgets('searches the options of a multi-select where they are', (
    tester,
  ) async {
    final api = FakeProcurementReportApi();
    await _openReport(tester, api);
    await _openFilters(tester);

    await tap(tester, find.text('All Vendors'));
    await tester.enterText(find.byType(TextField).last, 'hard');
    await tester.pumpAndSettle();

    expect(find.text('Rahman Hardware'), findsOneWidget);
    expect(find.text('Acme Traders'), findsNothing);
    expect(find.text('Shah Cement Supply'), findsNothing);
    // No server round trip: the utils' list is searched on the device.
    expect(api.calls.where((c) => c.endpoint.contains('/lookups/')), isEmpty);
  });

  testWidgets('two multi-selects keep their own picks', (tester) async {
    final api = FakeProcurementReportApi();
    await _openReport(tester, api);
    await _openFilters(tester);

    await tap(tester, find.text('All Vendors'));
    await tap(tester, find.text('Acme Traders').last);
    await _closePanel(tester);
    await tap(tester, find.text('All Projects'));
    await tap(tester, find.text('Gulshan Heights').last);

    expect(api.lastPreview['vendors'], 'v-2');
    expect(api.lastPreview['projects'], 'p-2');
  });

  testWidgets('sends a status, a switch and the search text with the rest', (
    tester,
  ) async {
    final api = FakeProcurementReportApi();
    await _openReport(tester, api);
    await _openFilters(tester);

    await tap(tester, find.text('All Statuses'));
    await tap(tester, find.text('Posted').last);
    await tap(tester, find.byType(Switch).first);

    expect(api.lastPreview['bill_status'], 'POSTED');
    expect(api.lastPreview['include_in_flight'], true);
  });

  testWidgets('reset clears every pick and puts the dates back', (
    tester,
  ) async {
    final api = FakeProcurementReportApi();
    await _openReport(tester, api);
    await _openFilters(tester);

    await tap(tester, find.text('All Vendors'));
    await tap(tester, find.text('Acme Traders').last);
    await _closePanel(tester);
    expect(api.lastPreview['vendors'], 'v-2');

    await tap(tester, find.text('Reset Filters'));

    expect(api.lastPreview.containsKey('vendors'), isFalse);
    expect(find.text('All Vendors'), findsOneWidget);
  });

  testWidgets('waits for the required vendor before running', (tester) async {
    final api = FakeProcurementReportApi();
    final statement = _preview('delivery-bill-statement');
    await _openReport(tester, api, title: 'Delivery & Bill Statement');

    expect(find.text('Choose Vendor to run this report.'), findsOneWidget);
    expect(api.queriesTo(statement), isEmpty);

    await tap(tester, find.text('Open filters'));
    await tap(tester, find.text('Search vendors'));
    await tap(tester, find.text('Shah Cement Supply').last);

    expect(api.queriesTo(statement).single['vendor'], 'v-1');
  });

  testWidgets('groups the spend by what the utils offer', (tester) async {
    final api = FakeProcurementReportApi();
    await _openReport(tester, api, title: 'Spend Analysis');
    await _openFilters(tester);

    await tap(tester, find.text('Vendor').last);
    await tap(tester, find.text('Month').last);

    expect(api.queriesTo(_preview('spend-analysis')).last['group_by'], 'month');
  });

  testWidgets('exports the PDF and Excel with the picks made', (tester) async {
    final downloads = ReportDownloads();
    final api = FakeProcurementReportApi();
    await _openReport(tester, api, downloads: downloads);
    await _openFilters(tester);
    await tap(tester, find.text('All Vendors'));
    await tap(tester, find.text('Shah Cement Supply').last);
    await tap(tester, find.text('Acme Traders').last);
    await _closePanel(tester);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();

    await tap(tester, find.byTooltip('Report actions'));
    await tap(tester, find.text('View PDF'));
    await tap(tester, find.byTooltip('Report actions'));
    await tester.tap(find.text('Download Excel'));
    await settleToasts(tester);

    final pdf = Uri.parse(downloads.opened.single);
    expect(pdf.path, ApiEndpoints.procurementReportPdf('vendor-statement'));
    expect(pdf.queryParameters['vendors'], 'v-1,v-2');
    expect(pdf.queryParameters['company_id'], ownCompanyId);
    final excel = Uri.parse(downloads.downloads.single.url);
    expect(excel.path, ApiEndpoints.procurementReportExcel('vendor-statement'));
    expect(excel.queryParameters['vendors'], 'v-1,v-2');
    expect(downloads.downloads.single.fileName, 'Tanvir_Vendor_Statement.xlsx');
  });

  testWidgets('hides export without the permission', (tester) async {
    await _openReport(tester, FakeProcurementReportApi(), denied: {'export'});

    expect(find.text('VB-0001'), findsOneWidget);
    expect(find.byTooltip('Report actions'), findsNothing);
  });

  testWidgets('shows nothing of the catalogue without view permission', (
    tester,
  ) async {
    final api = FakeProcurementReportApi();
    await _openCatalogue(tester, api, denied: {'view'});

    expect(find.text('Vendor Statement'), findsNothing);
    expect(api.calls, isEmpty);
  });

  testWidgets('shows why a report failed and retries it', (tester) async {
    final api = FakeProcurementReportApi()
      ..failures[_preview('vendor-statement')] = 'The report is down';
    await _openReport(tester, api);

    expect(find.text('The report is down'), findsOneWidget);
    api.failures.clear();
    await tap(tester, find.text('Try again'));

    expect(find.text('VB-0001'), findsOneWidget);
  });
}
