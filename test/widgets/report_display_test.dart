import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/common_properties_model.dart';
import 'package:nexora/models/reports/report_catalogue_models.dart';
import 'package:nexora/models/reports/report_models.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/common_properties_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/repositories/reportRepositories/report_catalogue_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/attendance/widgets/analytics_kpi_tile.dart';
import 'package:nexora/screens/salaryAdvance/salary_advance_reports_screen.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/widgets/reports/report_data_table.dart';
import 'package:provider/provider.dart';

import '../helpers/requisition_report_fixtures.dart' show ReportAuthProvider;
import '../helpers/requisition_test_app.dart' show RequisitionPermissions;

class _CommonProperties extends ChangeNotifier
    implements CommonPropertiesProvider {
  @override
  CommonPropertiesCompany get company =>
      CommonPropertiesCompany.fromJson({'id': 3, 'name': 'Tanvir Ltd'});

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Repository extends Fake implements ReportCatalogueRepository {
  @override
  Future<ReportUtilsResponse> fetchUtils({
    required String endpoint,
    required BackendSource backend,
    Object? companyId,
    Map<String, dynamic> params = const {},
  }) async => const ReportUtilsResponse(optionsBySource: {});

  @override
  Future<ReportPreviewResponse> fetchPreview({
    required String endpoint,
    required BackendSource backend,
    required Object companyId,
    required int page,
    required int pageSize,
    String? search,
    Map<String, dynamic> filters = const {},
    CancelToken? cancelToken,
  }) async => ReportPreviewResponse.fromJson({
    'report': 'Emergency Payout Register',
    'sections': [
      {
        'kind': 'cards',
        'header': 'Summary',
        'items': [
          {'label': 'Skipped', 'value': 0, 'fmt': 'int', 'color': 'muted'},
        ],
      },
      {
        'kind': 'info',
        'header': 'Report Parameters',
        'data': {
          'As At': '10 Dec 2026',
          'Late Threshold': '1 minute(s)',
          'item_type': 'All',
        },
      },
    ],
  });
}

Future<void> _open(
  WidgetTester tester,
  Widget screen, {
  Set<String> denied = const {},
}) async {
  // The summary cards size themselves for a phone's pixel density.
  tester.view.devicePixelRatio = 2.875;
  tester.view.physicalSize = const Size(420, 1800) * 2.875;
  addTearDown(tester.view.reset);
  final report = ReportCatalogueItem.fromJson({
    'slug': 'emergency-payout-register',
    'title': 'Emergency Payout Register',
  });
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: ReportAuthProvider()),
        ChangeNotifierProvider<PermissionsProvider>.value(
          value: RequisitionPermissions(denied),
        ),
        ChangeNotifierProvider<CommonPropertiesProvider>.value(
          value: _CommonProperties(),
        ),
        Provider<ReportCatalogueRepository>.value(value: _Repository()),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        navigatorKey: AppRoutes.navigatorKey,
        onGenerateRoute: (_) => MaterialPageRoute<void>(
          settings: RouteSettings(name: '/', arguments: report),
          builder: (_) => screen,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  test('shows a percentage of one or less as it is, not times a hundred', () {
    String percent(num value) => ReportValueFormatter.format(value, 'percent');

    expect(percent(0.8), '0.8%');
    expect(percent(1), '1.0%');
    expect(percent(-0.5), '-0.5%');
    expect(percent(42.5), '42.5%');
  });

  test('does not repeat an employee code the name already carries', () {
    String shown(String name, String code) =>
        ReportFilterOption(id: code, name: name, code: code).displayName;

    expect(shown('Rahim Uddin (EMP001)', 'EMP001'), 'Rahim Uddin (EMP001)');
    expect(shown('Civil Works', 'C'), 'C — Civil Works');
  });

  testWidgets('words the report parameters, and greys a muted card', (
    tester,
  ) async {
    await _open(tester, const EmergencyPayoutReportScreen());

    for (final label in ['As At', 'Late Threshold', 'Item Type']) {
      expect(
        find.textContaining(label, findRichText: true),
        findsOneWidget,
        reason: label,
      );
    }
    expect(
      tester.widget<AnalyticsKpiTile>(find.byType(AnalyticsKpiTile)).color,
      Colors.blueGrey,
    );
  });

  testWidgets('lets someone who can view emergency payouts export them', (
    tester,
  ) async {
    await _open(
      tester,
      const EmergencyPayoutReportScreen(),
      denied: {'export'},
    );

    expect(find.byTooltip('Report actions'), findsOneWidget);
  });

  testWidgets('still asks the salary advance hub for the export permission', (
    tester,
  ) async {
    await _open(tester, const SalaryAdvanceReportScreen(), denied: {'export'});

    expect(find.textContaining('As At', findRichText: true), findsOneWidget);
    expect(find.byTooltip('Report actions'), findsNothing);
  });

  testWidgets('offers no export to someone who cannot view', (tester) async {
    await _open(tester, const EmergencyPayoutReportScreen(), denied: {'view'});

    expect(find.byTooltip('Report actions'), findsNothing);
    expect(find.byType(AnalyticsKpiTile), findsNothing);
  });
}
