import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/reports/report_catalogue_models.dart';
import 'package:nexora/models/reports/report_models.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/providers/reportProviders/report_provider.dart';
import 'package:nexora/repositories/reportRepositories/report_catalogue_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/requisitionManagement/requisition_reports_screen.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:nexora/widgets/charts/app_charts.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/requisition_report_fixtures.dart';
import '../helpers/requisition_test_app.dart';

final _utils = ApiEndpoints.requisitionReportsUtils;
final _preview = ApiEndpoints.requisitionReportPreview('requisition-register');
String _lookup(String path) => ApiEndpoints.requisitionReportLookup(path);

Future<void> _openCatalogue(
  WidgetTester tester,
  FakeReportApi api, {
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
          home: const RequisitionReportsScreen(),
          onGenerateRoute: (settings) => MaterialPageRoute<void>(
            settings: settings,
            builder: (_) => const RequisitionReportScreen(),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _openReport(
  WidgetTester tester,
  FakeReportApi api, {
  String title = 'Requisition Register',
  Set<String> denied = const {},
  ReportDownloads? downloads,
}) async {
  await _openCatalogue(tester, api, denied: denied, downloads: downloads);
  await tap(tester, find.text(title));
}

Future<void> _openFilters(WidgetTester tester) =>
    tap(tester, find.byTooltip('Report filters'));

/// Opens the dropdown showing [field] and picks [option].
Future<void> _pick(WidgetTester tester, String field, String option) async {
  await tap(tester, find.text(field).last);
  await tap(tester, find.text(option).last);
}

void main() {
  test('reads the remote, dependent and dated filters of the catalogue', () {
    final report = ReportCatalogueResponse.fromJson(
      requisitionCatalogueJson(),
    ).groups.single.reports.first;
    ReportFilterDefinition filter(String key) =>
        report.filters.singleWhere((f) => f.key == key);

    expect(filter('date_from').defaultDate, '2026-11-10');
    expect(filter('project').isRemote, isTrue);
    expect(filter('project').lookupPath, 'projects');
    // The parent's key is the parameter unless another name is given.
    expect(filter('cost_center').dependsOnParam, 'project');
    expect(filter('item_subcategory').dependsOnParam, 'category');
  });

  test('names an option from a label, a name or a company name', () {
    expect(ReportFilterOption.fromJson({'id': 1, 'label': 'A'}).name, 'A');
    expect(ReportFilterOption.fromJson({'id': 1, 'name': 'B'}).name, 'B');
    final company = ReportFilterOption.fromJson({
      'id': 5,
      'reference_id': 7,
      'company_name': 'Tanvir Ltd',
    });
    expect(company.name, 'Tanvir Ltd');
    expect(company.referenceId, '7');
  });

  test('keeps an HRM company id a number and an ERP one a UUID', () {
    expect(ReportProvider.parseCompanyId(3), 3);
    expect(ReportProvider.parseCompanyId('3'), 3);
    expect(ReportProvider.parseCompanyId(ownCompanyId), ownCompanyId);
    expect(ReportProvider.parseCompanyId(''), isNull);
    expect(ReportProvider.parseCompanyId(null), isNull);
  });

  testWidgets('lists the reports and runs one for the user\'s ERP company', (
    tester,
  ) async {
    final api = FakeReportApi();
    await _openCatalogue(tester, api);

    expect(find.text('Requisition Reports'), findsWidgets);
    expect(find.text('Registers & Documents'), findsOneWidget);
    expect(find.text('Item Requisition History'), findsOneWidget);

    await tap(tester, find.text('Requisition Register'));

    expect(find.text('REQ-001'), findsOneWidget);
    // HRM company 7 under its ERP id, and the dates start filled.
    expect(api.lastPreview['company_id'], ownCompanyId);
    expect(api.lastPreview['date_from'], '2026-11-10');
    expect(api.lastPreview['date_to'], '2026-12-10');
  });

  testWidgets('takes the first company when none mirrors the user\'s', (
    tester,
  ) async {
    final api = FakeReportApi()
      ..companies = [
        {
          'id': 'c84e0a19-2d7b-46f5-8b31-5a9e3c0d7f09',
          'reference_id': '99',
          'company_name': 'Elsewhere',
        },
      ];
    await _openReport(tester, api);

    expect(
      api.lastPreview['company_id'],
      'c84e0a19-2d7b-46f5-8b31-5a9e3c0d7f09',
    );
  });

  testWidgets('says so when the ERP lists no company', (tester) async {
    final api = FakeReportApi()..companies = [];
    await _openReport(tester, api);

    expect(find.text('Company unavailable'), findsOneWidget);
    expect(api.queriesTo(_preview), isEmpty);
  });

  testWidgets('retries a failed company lookup', (tester) async {
    final api = FakeReportApi()..failures[_utils] = 'ERP is down';
    await _openReport(tester, api);

    expect(find.text('ERP is down'), findsOneWidget);

    api.failures.clear();
    await tap(tester, find.text('Try again'));

    expect(find.text('REQ-001'), findsOneWidget);
  });

  testWidgets('searches projects on the server, a page at a time', (
    tester,
  ) async {
    final api = FakeReportApi();
    await _openReport(tester, api);
    await _openFilters(tester);

    // Nothing is fetched until the dropdown opens.
    expect(api.queriesTo(_lookup('projects')), isEmpty);
    await tap(tester, find.text('All Projects'));

    expect(api.queriesTo(_lookup('projects')).single, {
      'company_id': ownCompanyId,
      'page': 1,
    });
    await tap(tester, find.text('Load More'));
    expect(api.queriesTo(_lookup('projects')).last['page'], 2);
    expect(find.text('Gulshan Heights'), findsOneWidget);

    await tester.enterText(find.byType(TextField).last, 'gulshan');
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    expect(api.queriesTo(_lookup('projects')).last['search'], 'gulshan');
  });

  testWidgets('unlocks the cost center once a project is picked', (
    tester,
  ) async {
    final api = FakeReportApi();
    await _openReport(tester, api);
    await _openFilters(tester);

    expect(find.text('Select Project first'), findsOneWidget);

    await _pick(tester, 'All Projects', 'Rampura Tower');

    expect(find.text('Select Project first'), findsNothing);
    expect(api.lastPreview['project'], 'RMP');
    expect(api.queriesTo(_utils).last['project'], 'RMP');

    await _pick(tester, 'All Cost Centers', 'Civil Works RMP');
    expect(api.lastPreview['cost_center'], 'c-1');

    // Clearing the project takes the cost center with it.
    await _pick(tester, 'Rampura Tower', 'All Projects');

    expect(api.lastPreview.containsKey('project'), isFalse);
    expect(api.lastPreview.containsKey('cost_center'), isFalse);
    expect(find.text('Select Project first'), findsOneWidget);
  });

  testWidgets('narrows sub-categories by the category and drops a stale one', (
    tester,
  ) async {
    final api = FakeReportApi();
    await _openReport(tester, api);
    await _openFilters(tester);

    expect(find.text('Select Item Category first'), findsOneWidget);

    await _pick(tester, 'All Categories', 'Civil');
    await _pick(tester, 'All Sub-Categories', 'Cement');

    expect(
      api.queriesTo(_lookup('item-subcategories')).last['category'],
      'cat-1',
    );
    expect(api.lastPreview['item_subcategory'], 'sub-1');

    await _pick(tester, 'Civil', 'Electrical');

    expect(api.lastPreview['item_category'], 'cat-2');
    expect(api.lastPreview.containsKey('item_subcategory'), isFalse);
    expect(find.text('All Sub-Categories'), findsOneWidget);

    // The new category's list is fetched afresh.
    await tap(tester, find.text('All Sub-Categories'));
    expect(
      api.queriesTo(_lookup('item-subcategories')).last['category'],
      'cat-2',
    );
  });

  testWidgets('waits for the required item before running', (tester) async {
    final api = FakeReportApi();
    final history = ApiEndpoints.requisitionReportPreview('item-history');
    await _openReport(tester, api, title: 'Item Requisition History');

    expect(find.text('Choose Item to run this report.'), findsOneWidget);
    expect(api.queriesTo(history), isEmpty);

    await tap(tester, find.text('Open filters'));
    await _pick(tester, 'Search items', 'Civil -> Cement -> OPC');

    expect(api.queriesTo(history).single['item'], 'i-1');
  });

  testWidgets('a picked date replaces the default and clearing restores it', (
    tester,
  ) async {
    final api = FakeReportApi();
    await _openReport(tester, api);
    await _openFilters(tester);

    expect(find.text('2026-11-10'), findsOneWidget);
    expect(find.byTooltip('Clear From Date'), findsNothing);

    await tap(tester, find.text('2026-11-10'));
    await tap(tester, find.text('20'));
    await tap(tester, find.text('OK'));

    expect(api.lastPreview['date_from'], '2026-11-20');

    await tap(tester, find.byTooltip('Clear From Date'));

    expect(api.lastPreview['date_from'], '2026-11-10');
    expect(find.text('2026-11-10'), findsOneWidget);
  });

  testWidgets('reset clears the picks and puts the dates back', (tester) async {
    final api = FakeReportApi();
    await _openReport(tester, api);
    await _openFilters(tester);
    await _pick(tester, 'All Projects', 'Rampura Tower');

    await tap(tester, find.text('Reset Filters'));

    expect(api.lastPreview.containsKey('project'), isFalse);
    expect(api.lastPreview['date_from'], '2026-11-10');
  });

  testWidgets('reports a lookup that fails, and tries again on reopening', (
    tester,
  ) async {
    final api = FakeReportApi()
      ..failures[_lookup('projects')] = 'Lookup failed';
    await _openReport(tester, api);
    await _openFilters(tester);

    await tester.tap(find.text('All Projects'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Lookup failed'), findsOneWidget);
    await settleToasts(tester);

    api.failures.clear();
    // Shut the menu, then open it again.
    await tap(tester, find.text('All Projects').first);
    if (find.text('Rampura Tower').evaluate().isEmpty) {
      await tap(tester, find.text('All Projects').first);
    }

    expect(find.text('Rampura Tower'), findsOneWidget);
  });

  testWidgets('switching company drops the picks made for the old one', (
    tester,
  ) async {
    final api = FakeReportApi();
    await _openReport(tester, api);
    await _openFilters(tester);
    await _pick(tester, 'All Projects', 'Rampura Tower');

    await _pick(tester, 'Tanvir Ltd', 'Other Ltd');

    expect(api.lastPreview['company_id'], otherCompanyId);
    expect(api.lastPreview.containsKey('project'), isFalse);
    expect(find.text('Select Project first'), findsOneWidget);

    // Its projects are fetched afresh, not carried over.
    await tap(tester, find.text('All Projects'));
    expect(
      api.queriesTo(_lookup('projects')).last['company_id'],
      otherCompanyId,
    );
  });

  testWidgets('reports dependent options that fail to load', (tester) async {
    final api = FakeReportApi();
    await _openReport(tester, api);
    await _openFilters(tester);
    await tap(tester, find.text('All Projects'));

    api.failures[_utils] = 'No cost centers for you';
    await tester.tap(find.text('Rampura Tower').last);
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(find.text('No cost centers for you'), findsOneWidget);
    await settleToasts(tester);
  });

  testWidgets('shows why a report failed and retries it', (tester) async {
    final api = FakeReportApi()..failures[_preview] = 'Too many rows';
    await _openReport(tester, api);

    expect(find.text('Too many rows'), findsOneWidget);

    api.failures.clear();
    await tap(tester, find.text('Try again'));

    expect(find.text('REQ-001'), findsOneWidget);
  });

  testWidgets('draws a grouped chart from its series', (tester) async {
    await _openReport(tester, FakeReportApi());

    final chart = tester.widget<AppStackedColumnChart>(
      find.byType(AppStackedColumnChart),
    );
    expect(chart.categories, ['Nov 2026', 'Dec 2026']);
    expect(chart.series.map((s) => s.name), ['Approved', 'Rejected']);
    expect(chart.series.first.values, [3, 2]);
    expect(chart.series.last.values, [1, 0]);
  });

  testWidgets('exports the PDF and Excel with the same filters', (
    tester,
  ) async {
    final downloads = ReportDownloads();
    await _openReport(tester, FakeReportApi(), downloads: downloads);

    await tap(tester, find.byTooltip('Report actions'));
    await tap(tester, find.text('View PDF'));
    await tap(tester, find.byTooltip('Report actions'));
    await tester.tap(find.text('Download Excel'));
    await settleToasts(tester);

    const query =
        '?company_id=$ownCompanyId&date_from=2026-11-10&date_to=2026-12-10';
    expect(
      downloads.opened.single,
      'https://erp.test'
      '${ApiEndpoints.requisitionReportPdf('requisition-register')}$query',
    );
    expect(
      downloads.downloads.single.url,
      'https://erp.test'
      '${ApiEndpoints.requisitionReportExcel('requisition-register')}$query',
    );
    expect(
      downloads.downloads.single.fileName,
      'Tanvir_Requisition_Register.xlsx',
    );
  });

  testWidgets('hides export without the permission', (tester) async {
    await _openReport(tester, FakeReportApi(), denied: {'export'});

    expect(find.text('REQ-001'), findsOneWidget);
    expect(find.byTooltip('Report actions'), findsNothing);
  });

  testWidgets('shows nothing of the catalogue without view permission', (
    tester,
  ) async {
    final api = FakeReportApi();
    await _openCatalogue(tester, api, denied: {'view'});

    expect(find.text('Requisition Register'), findsNothing);
    expect(api.calls, isEmpty);
  });
}
