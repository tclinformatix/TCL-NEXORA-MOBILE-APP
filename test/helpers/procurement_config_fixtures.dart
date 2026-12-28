import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/repositories/procurementManagementRepositories/procurement_accounting_config_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import 'asset_setup_fixtures.dart';
import 'requisition_report_fixtures.dart' show ReportAuthProvider;
import 'requisition_test_app.dart' show RequisitionPermissions;

const configId = '5';

const configAccounts = <Map<String, dynamic>>[
  {'id': 11, 'code': '1.01.001', 'name': 'GR-IR Clearing'},
  {'id': 12, 'code': '2.01.001', 'name': 'Accounts Payable'},
  {'id': 13, 'code': '5.02.001', 'name': 'Rejected Goods Loss'},
  {'id': 14, 'code': '5.02.002', 'name': 'Purchase Price Variance'},
  {'id': 15, 'code': '2.01.002', 'name': 'Landed Cost Clearing'},
  {'id': 16, 'code': '1.02.001', 'name': 'Input VAT'},
  {'id': 17, 'code': '2.02.001', 'name': 'AIT Payable'},
  {'id': 18, 'code': '1.03.001', 'name': 'Employee Purchase Advance'},
  {'id': 19, 'code': '5.03.001', 'name': 'Other PO Charges'},
];

const configJournals = <Map<String, dynamic>>[
  {'id': 21, 'code': 'GRN', 'name': 'GRN Journal'},
  {'id': 22, 'code': 'DBN', 'name': 'Debit Note Journal'},
  {'id': 23, 'code': 'VB', 'name': 'Vendor Bill Journal'},
];

/// What `get-config` answers for a configured company.
Map<String, dynamic> configJson({
  bool? subledgerReady = true,
  String tolerance = '5.000',
  bool withEmployee = true,
}) => {
  'id': configId,
  'company': ownCompanyId,
  'company_name': 'Tanvir Ltd',
  'default_ap_account': 11,
  'default_ap_account_code': '1.01.001',
  'default_ap_account_name': 'GR-IR Clearing',
  'grni_ap_account': 12,
  'grni_ap_account_code': '2.01.001',
  'grni_ap_account_name': 'Accounts Payable',
  'rejected_goods_loss_account': 13,
  'rejected_goods_loss_account_code': '5.02.001',
  'rejected_goods_loss_account_name': 'Rejected Goods Loss',
  'purchase_price_variance_account': 14,
  'purchase_price_variance_account_code': '5.02.002',
  'purchase_price_variance_account_name': 'Purchase Price Variance',
  'landed_cost_clearing_account': 15,
  'landed_cost_clearing_account_code': '2.01.002',
  'landed_cost_clearing_account_name': 'Landed Cost Clearing',
  'input_vat_account': 16,
  'input_vat_account_code': '1.02.001',
  'input_vat_account_name': 'Input VAT',
  'ait_payable_account': 17,
  'ait_payable_account_code': '2.02.001',
  'ait_payable_account_name': 'AIT Payable',
  'employee_purchase_account': withEmployee ? 18 : null,
  'employee_purchase_account_code': withEmployee ? '1.03.001' : null,
  'employee_purchase_account_name': withEmployee
      ? 'Employee Purchase Advance'
      : null,
  'employee_purchase_account_subledger_ready': withEmployee
      ? subledgerReady
      : null,
  'employee_purchase_account_subledger_strictness':
      withEmployee && subledgerReady == true ? 'REQUIRED' : null,
  'other_po_charges_account': null,
  'purchase_returns_account': null,
  'default_grn_journal': 21,
  'default_grn_journal_name': 'GRN Journal',
  'default_grn_journal_category': 'PURCHASE',
  'debit_note_journal': 22,
  'debit_note_journal_name': 'Debit Note Journal',
  'debit_note_journal_category': 'PURCHASE',
  'vendor_bill_journal': 23,
  'vendor_bill_journal_name': 'Vendor Bill Journal',
  'vendor_bill_journal_category': 'PURCHASE',
  'price_tolerance_percentage': tolerance,
  'created_at': '2026-12-01T09:30:00+06:00',
  'updated_at': '2026-12-05T14:00:00+06:00',
};

class FakeConfigApi extends FakeAssetApi {
  FakeConfigApi({super.legacy});

  Map<String, dynamic>? config = configJson();

  /// The company has none, which the server says with a 400.
  void withoutConfig() {
    config = null;
    failures[ApiEndpoints.procurementConfigGet] =
        'No procurement accounting config found for company $ownCompanyId.';
  }

  /// Reading the configuration fails the way a dropped connection does, which
  /// is not "none yet".
  bool configBroken = false;

  /// The company has no accounting configuration, so the accounts list is the
  /// one row that says so.
  bool noAccounting = false;

  Object? _page(List<Map<String, dynamic>> all, String? search) {
    final shown = [
      for (final row in all)
        if (search == null ||
            '${row['code']} ${row['name']}'.toLowerCase().contains(
              search.toLowerCase(),
            ))
          row,
    ];
    return legacy
        ? shown
        : {'count': shown.length, 'next': null, 'results': shown};
  }

  Map<String, dynamic> _utils(Map<String, dynamic> query) => {
    if (legacy || query['static'] == 'true')
      'companies': [
        {'id': otherCompanyId, 'reference_id': 3, 'company_name': 'Other Ltd'},
        {'id': ownCompanyId, 'reference_id': 7, 'company_name': 'Tanvir Ltd'},
      ],
    if (query['accounts'] == 'true')
      'accounts': noAccounting
          ? _page(const [
              {
                'id': '-1',
                'code': 'N/A',
                'name': 'No Accounting Configuration Set',
              },
            ], null)
          : _page(configAccounts, query['accounts_search'] as String?),
    if (query['journal'] == 'true')
      'journal': _page(configJournals, query['journal_search'] as String?),
  };

  @override
  dynamic answer(String endpoint, Map<String, dynamic> query) {
    if (endpoint == ApiEndpoints.procurementConfigUtils) return _utils(query);
    if (endpoint == ApiEndpoints.procurementConfigGet) {
      if (configBroken) throw Exception('connection dropped');
      return config;
    }
    return super.answer(endpoint, query);
  }

  @override
  dynamic written(String method, String endpoint) =>
      endpoint == ApiEndpoints.procurementConfigSet
      ? (config ?? configJson())
      : super.written(method, endpoint);
}

/// Pumps [home] on a phone-wide, very tall screen, signed in to the company
/// with reference 7. Pushed named routes show their name and argument.
Future<void> openConfigPage(
  WidgetTester tester,
  FakeConfigApi api,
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
        Provider(
          create: (_) => ProcurementAccountingConfigRepository(apiService: api),
        ),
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
