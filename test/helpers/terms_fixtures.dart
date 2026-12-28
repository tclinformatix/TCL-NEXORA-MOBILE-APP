import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/repositories/procurementManagementRepositories/terms_and_conditions_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import 'asset_setup_fixtures.dart';
import 'requisition_report_fixtures.dart' show ReportAuthProvider;
import 'requisition_test_app.dart' show RequisitionPermissions;

const termsId = '7b1e4c52-93a0-4d6f-8c1d-2e5f9a0b3c64';

Map<String, dynamic> termsRowJson({
  String id = termsId,
  String title = 'Standard Purchase Terms',
  bool active = true,
}) => {
  'id': id,
  'company_name': 'Tanvir Ltd',
  'title': title,
  'is_active': active,
  'created_at': '2026-12-01T09:30:00+06:00',
};

Map<String, dynamic> termsRecordJson({
  String id = termsId,
  String title = 'Standard Purchase Terms',
  String text =
      '<p><strong>Payment</strong> within 30 days.</p>'
      '<ul><li>Goods must match the sample</li><li>Delivery to site</li></ul>',
  bool active = true,
  List<Map<String, dynamic>> suppliers = const [
    {'id': 'sup-1', 'supplier_name': 'Acme Traders'},
  ],
  bool updated = true,
}) => {
  'id': id,
  'company_name': 'Tanvir Ltd',
  'company_id': ownCompanyId,
  'title': title,
  'terms_and_conditions': text,
  'for_supplier': suppliers,
  'is_active': active,
  'created_at': '2026-12-01T09:30:00+06:00',
  'created_by_name': 'Rahim Uddin',
  'updated_at': updated ? '2026-12-05T14:00:00+06:00' : null,
  'updated_by_name': updated ? 'Salma Akter' : null,
};

class FakeTermsApi extends FakeAssetApi {
  FakeTermsApi({super.legacy});

  List<Map<String, dynamic>> rows = [
    termsRowJson(),
    termsRowJson(id: 'terms-2', title: 'Import Terms', active: false),
  ];

  Map<String, dynamic> record = termsRecordJson();

  /// What creating answers with.
  Map<String, dynamic> created = termsRecordJson(
    id: 'terms-9',
    title: 'Created Terms',
    updated: false,
  );

  static const List<Map<String, dynamic>> _suppliers = [
    {'id': 'sup-1', 'supplier_name': 'Acme Traders'},
    {'id': 'sup-2', 'supplier_name': 'Bright Supplies'},
  ];

  Map<String, dynamic> _utils(Map<String, dynamic> query) => {
    if (legacy || query['static'] == 'true')
      'companies': [
        {'id': otherCompanyId, 'reference_id': 3, 'company_name': 'Other Ltd'},
        {'id': ownCompanyId, 'reference_id': 7, 'company_name': 'Tanvir Ltd'},
      ],
    if (query['suppliers'] == 'true')
      'suppliers': legacy
          ? _suppliers
          : {'count': 2, 'next': null, 'results': _suppliers},
  };

  @override
  dynamic answer(String endpoint, Map<String, dynamic> query) {
    if (endpoint == ApiEndpoints.termsUtils) return _utils(query);
    if (endpoint == ApiEndpoints.termsList) {
      final active = query['is_active'];
      final shown = [
        for (final row in rows)
          if (active == null || '${row['is_active']}' == active) row,
      ];
      return {
        'count': shown.length,
        'total_pages': 1,
        'current_page': 1,
        'next': null,
        'results': shown,
      };
    }
    if (endpoint == ApiEndpoints.termsDetails(termsId)) return record;
    return super.answer(endpoint, query);
  }

  @override
  dynamic written(String method, String endpoint) =>
      endpoint == ApiEndpoints.termsCreate
      ? created
      : super.written(method, endpoint);
}

/// Pumps [home] on a phone-wide, very tall screen, signed in to the company
/// with reference 7. Pushed named routes show their name and argument.
Future<void> openTermsPage(
  WidgetTester tester,
  FakeTermsApi api,
  Widget home, {
  Set<String> denied = const {},
}) async {
  tester.view.physicalSize = const Size(420, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: ReportAuthProvider()),
        ChangeNotifierProvider<PermissionsProvider>.value(
          value: RequisitionPermissions(denied),
        ),
        Provider<ApiService>.value(value: api),
        Provider(create: (_) => TermsAndConditionsRepository(apiService: api)),
      ],
      child: ToastificationWrapper(
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          navigatorKey: AppRoutes.navigatorKey,
          home: home,
          onGenerateRoute: (settings) => MaterialPageRoute<void>(
            settings: settings,
            builder: (_) => Scaffold(
              body: Text('opened ${settings.name} ${settings.arguments}'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}
