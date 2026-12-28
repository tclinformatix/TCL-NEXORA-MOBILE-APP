import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/providers/signatory_details_provider.dart';
import 'package:nexora/services/download_manager.dart';
import 'package:nexora/repositories/erpSignatoryRepositories/erp_signatory_approvals_repository.dart';
import 'package:nexora/repositories/procurementManagementRepositories/comparative_statement_repository.dart';
import 'package:nexora/repositories/procurementManagementRepositories/purchase_order_repository.dart';
import 'package:nexora/repositories/procurementManagementRepositories/raised_requisition_repository.dart';
import 'package:nexora/repositories/procurementManagementRepositories/rfq_repository.dart'
    show RfqRepository;
import 'package:nexora/repositories/procurementManagementRepositories/supplier_quotation_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import 'asset_setup_fixtures.dart';
import 'requisition_fixtures.dart' show FakeDownloadManager;
import 'requisition_report_fixtures.dart' show ReportAuthProvider;
import 'requisition_test_app.dart' show RequisitionPermissions;

const raisedRequisitionId = '5d1f0c2e-7a64-4b19-9a3e-0b8f6c4d2a11';
const approvedRequisitionId = 'c3a8e5b0-21d4-47fa-8e6b-9d0f7a1c3e52';

Map<String, dynamic> raisedRowJson({
  String id = raisedRequisitionId,
  String number = 'RFP-0001',
  String status = 'PENDING',
  String statusLabel = 'Pending',
  String project = 'Bridge Works',
  String remarks = 'Urgent for site',
  int lines = 2,
}) => {
  'id': id,
  'raise_no': number,
  'requisition_no': approvedRequisitionId,
  'requisition_no_display': 'REQ-0042',
  'requisition_id': approvedRequisitionId,
  'project_code': 'PRJ-1',
  'project_name': project,
  'status': status,
  'status_display': statusLabel,
  'remarks': remarks,
  'line_items_count': lines,
  'created_by': '101',
  'created_by_name': 'Rahim Uddin',
  'created_at': '2026-12-10T09:30:00Z',
  'last_updated_at': '2026-12-10T09:30:00Z',
};

Map<String, dynamic> raisedLineJson({
  String id = 'line-1',
  int number = 1,
  String name = 'Cement',
  num quantity = 50,
  num price = 600,
}) => {
  'id': id,
  'line_no': number,
  'requisition_item': 'item-$number',
  'item_name': name,
  'item_sku': 'SKU-$number',
  'requisition_item_type': 'GENERAL_ITEMS',
  'item_type_display': 'General Item',
  'requisition_quantity': '$quantity',
  'unit': 'unit-1',
  'unit_name': 'Bag',
  'unit_symbol': 'bag',
  'unit_price': '$price',
  'line_total': '${quantity * price}',
  'ordered_quantity': '0.000',
  'received_quantity': '0.000',
  'order_status': 'NOT_ORDERED',
  'order_status_display': 'Not Ordered',
  'receive_status': 'NOT_RECEIVED',
  'receive_status_display': 'Not Received',
  'requisition_remarks': '',
  'specification': number == 1 ? 'Grade 43' : '',
};

/// A raise as the details endpoint sends it.
Map<String, dynamic> raisedRecordJson({
  String status = 'PENDING',
  String statusLabel = 'Pending',
}) => {
  ...raisedRowJson(status: status, statusLabel: statusLabel),
  'requisition_info': {
    'id': approvedRequisitionId,
    'requisition_no': 'REQ-0042',
    'project_code': 'PRJ-1',
    'project_name': 'Bridge Works',
    'requisition_status': 'APPROVED',
    'status_display': 'Approved',
    'total_amount': '36000.00',
    'required_by_date': '2026-12-30',
    'raised_for_purchase_order': true,
    'requested_by_name': 'Salma Akter',
  },
  'line_items': [
    raisedLineJson(),
    raisedLineJson(id: 'line-2', number: 2, name: 'Sand', quantity: 10),
  ],
  'created_by_employee_id': '101',
  'last_updated_by_name': 'Karim Mia',
  'can_edit': status == 'PENDING',
  'can_delete': status == 'PENDING',
  'can_raise_for_rfq': true,
  'can_create_po': status != 'CANCELLED',
};

/// The ERP's raised-for-PO endpoints.
class FakeRaisedApi extends FakeAssetApi {
  FakeRaisedApi({super.legacy});

  List<Map<String, dynamic>> rows = [
    raisedRowJson(),
    raisedRowJson(
      id: 'raise-2',
      number: 'RFP-0002',
      status: 'PO_CREATED',
      statusLabel: 'PO Created',
      project: 'Road Works',
      remarks: '',
    ),
  ];

  Map<String, dynamic> record = raisedRecordJson();

  /// What raising answers with; a message here is the server's note about
  /// lines it left out.
  Map<String, dynamic> raiseReply = {'id': 'raise-9', 'raise_no': 'RFP-0009'};

  static const Map<String, dynamic> _statistics = {
    'total_count': 2,
    'status_breakdown': {
      'PENDING': {'label': 'Pending', 'count': 1},
      'RFQ': {'label': 'RFQ In Progress', 'count': 0},
      'PO_CREATED': {'label': 'PO Created', 'count': 1},
    },
  };

  static const List<Map<String, dynamic>> _requisitions = [
    {'id': approvedRequisitionId, 'requisition_no': 'REQ-0042'},
    {'id': 'other-req', 'requisition_no': 'REQ-0043'},
  ];

  Map<String, dynamic> _utils(Map<String, dynamic> query) => {
    if (legacy || query['static'] == 'true') ...{
      'companies': [
        {'id': otherCompanyId, 'reference_id': 3, 'company_name': 'Other Ltd'},
        {'id': ownCompanyId, 'reference_id': 7, 'company_name': 'Tanvir Ltd'},
      ],
      'raised_for_po_status': {
        'PENDING': 'Pending',
        'RFQ': 'RFQ In Progress',
        'PO_CREATED': 'PO Created',
        'PO_APPROVED': 'PO Approved',
        'CANCELLED': 'Cancelled',
      },
    },
    if (query['requisitions'] == 'true')
      'requisitions': legacy
          ? _requisitions
          : {'count': 2, 'next': null, 'results': _requisitions},
    if (query['requisition_lines'] == 'true')
      'requisition_lines': [
        raisedLineJson(),
        raisedLineJson(id: 'line-2', number: 2, name: 'Sand', quantity: 10),
        // Adjusted down to nothing, so it cannot be raised.
        raisedLineJson(id: 'line-3', number: 3, name: 'Gravel', quantity: 0),
      ],
  };

  @override
  dynamic answer(String endpoint, Map<String, dynamic> query) {
    if (endpoint == ApiEndpoints.raisedForPoUtils) return _utils(query);
    if (endpoint == ApiEndpoints.raisedForPoList) {
      return {
        'count': rows.length,
        'total_pages': 1,
        'current_page': 1,
        'next': null,
        'results': rows,
        'statistics': _statistics,
      };
    }
    if (endpoint == ApiEndpoints.raisedForPoDetails(raisedRequisitionId)) {
      return record;
    }
    return super.answer(endpoint, query);
  }

  @override
  dynamic written(String method, String endpoint) =>
      endpoint == ApiEndpoints.raisedForPoRaise
      ? raiseReply
      : super.written(method, endpoint);
}

/// Pumps [home] on a phone-wide, very tall screen, signed in to the company
/// with reference 7. Pushed named routes show their name and argument.
Future<void> openRaisedPage(
  WidgetTester tester,
  FakeRaisedApi api,
  Widget home, {
  Set<String> denied = const {},
  FakeDownloadManager? downloads,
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
        Provider(create: (_) => RaisedRequisitionRepository(apiService: api)),
        Provider(create: (_) => RfqRepository(apiService: api)),
        Provider(create: (_) => SupplierQuotationRepository(apiService: api)),
        Provider(
          create: (_) => ComparativeStatementRepository(apiService: api),
        ),
        Provider(create: (_) => PurchaseOrderRepository(apiService: api)),
        Provider<DownloadManager>.value(
          value: downloads ?? FakeDownloadManager(),
        ),
        ChangeNotifierProvider(
          create: (_) => SignatoryDetailsProvider(
            repository: ErpSignatoryApprovalsRepository(apiService: api),
          ),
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
