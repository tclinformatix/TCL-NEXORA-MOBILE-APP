import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/repositories/procurementManagementRepositories/vendor_bill_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import 'asset_setup_fixtures.dart';
import 'requisition_report_fixtures.dart' show ReportAuthProvider;
import 'requisition_test_app.dart' show RequisitionPermissions;

const vendorBillId = '7';

/// What the list answers for one bill.
Map<String, dynamic> billRowJson({
  String id = vendorBillId,
  String billNo = 'TCL-BILL-261210-0001',
  String status = 'DRAFT',
  String matchStatus = 'VARIANCE',
  String invoiceNo = 'SUP-INV-100',
  String supplier = 'Delta Traders',
  String total = '1520.500',
}) => {
  'id': id,
  'bill_no': billNo,
  'bill_type': 'GOODS',
  'bill_type_display': 'Goods',
  'supplier_invoice_no': invoiceNo,
  'supplier_invoice_date': '2026-12-10',
  'status': status,
  'status_display': vendorBillStatusWords[status] ?? status,
  'match_status': matchStatus,
  'match_status_display': matchStatus == 'MATCHED'
      ? 'Matched'
      : matchStatus == 'EXCEPTION'
      ? 'Exception'
      : 'Variance',
  'supplier': 31,
  'supplier_name': supplier,
  'purchase_order': 41,
  'po_no': 'PO-2026-0041',
  'total_payable': total,
  'total_payable_base': total,
  'currency': 1,
  'created_at': '2026-12-10T10:00:00+06:00',
};

const vendorBillStatusWords = {
  'DRAFT': 'Draft',
  'PENDING_APPROVAL': 'Pending Approval',
  'POSTED': 'Posted',
  'REJECTED': 'Rejected',
  'REVERSED': 'Reversed',
};

Map<String, dynamic> billLineJson({
  String id = '101',
  int no = 1,
  String item = 'Steel Rod 12mm',
  String grn = 'GRN-0001',
  String billed = '10.000',
  String invoicePrice = '100.000',
  String poPrice = '100.000',
  String discount = '0.000',
  String match = 'MATCHED',
}) => {
  'id': id,
  'line_no': no,
  'charge_type': 'GOODS',
  'charge_type_display': 'Goods',
  'grn_line': 'g$id',
  'grn_no': grn,
  'po_line': 'p$id',
  'item': 5,
  'item_name': item,
  'item_sku': 'SR-12',
  'po_unit_price': poPrice,
  'received_quantity': '10.000',
  'billed_quantity': billed,
  'invoice_unit_price': invoicePrice,
  'vat_percentage': '15.000',
  'vat_amount': '150.000',
  'ait_percentage': '5.000',
  'ait_amount': '50.000',
  'discount_amount': discount,
  'line_total': '1000.000',
  'expected_discount_amount': '0.000',
  'line_match_status': match,
  'match_status_display': match == 'MATCHED' ? 'Matched' : 'Variance',
  'net_amount': '1120.000',
  'adjustment_shares': {'61': '120.000'},
};

/// What the detail answers (inside `data`).
Map<String, dynamic> billJson({
  String status = 'DRAFT',
  String matchStatus = 'VARIANCE',
  bool hold = false,
  bool withLines = true,
}) => {
  'id': vendorBillId,
  'bill_no': 'TCL-BILL-261210-0001',
  'bill_type': 'GOODS',
  'bill_type_display': 'Goods (clears GR-IR / supplier AP)',
  'supplier_invoice_no': 'SUP-INV-100',
  'supplier_invoice_date': '2026-12-10',
  'supplier_invoice_received_date': '2026-12-11',
  'status': status,
  'status_display': vendorBillStatusWords[status] ?? status,
  'match_status': matchStatus,
  'match_status_display': 'Variance',
  'payment_status': 'UNPAID',
  'payment_status_display': 'Unpaid',
  'company': ownCompanyId,
  'purchase_order': 41,
  'po_no': 'PO-2026-0041',
  'supplier': 31,
  'supplier_name': 'Delta Traders',
  'gross_amount': '2000.000',
  'discount_amount': '0.000',
  'vat_amount': '300.000',
  'ait_amount': '100.000',
  'adjustment_added_amount': '120.000',
  'adjustment_deducted_amount': '0.000',
  'other_charges': '0.000',
  'total_payable': '2320.000',
  'price_variance_amount': '20.000',
  'exchange_rate': '1.000000',
  'settled_amount': status == 'POSTED' ? '500.000' : '0.000',
  'credited_amount': '0.000',
  'advance_adjusted_amount': '0.000',
  'open_amount': status == 'POSTED' ? '1820.000' : '2320.000',
  'payment_hold': hold,
  'hold_reason': hold ? 'Disputed delivery' : '',
  'journal_entry': status == 'POSTED' ? 88 : null,
  'journal_doc_no': status == 'POSTED' ? 'JV-0088' : null,
  'journal_entry_status': status == 'POSTED' ? 'POSTED' : null,
  'remarks': 'December delivery',
  'rejection_reason': status == 'REJECTED' ? 'Totals do not match' : '',
  'rejected_at': status == 'REJECTED' ? '2026-12-12T09:00:00+06:00' : null,
  'created_at': '2026-12-10T10:00:00+06:00',
  'last_updated_at': '2026-12-11T10:00:00+06:00',
  'tax_summary': {
    'lines': [
      {
        'tax_code': 'VAT15',
        'tax_type': 'VAT_INPUT',
        'is_withholding': false,
        'rate': '15.000',
        'base': '2000.000',
        'amount': '300.000',
      },
      {
        'tax_code': 'AIT5',
        'tax_type': 'WITHHOLDING_AIT',
        'is_withholding': true,
        'rate': '5.000',
        'base': '2000.000',
        'amount': '100.000',
      },
    ],
    'total_tax_added': '300.000',
    'total_tax_withheld': '100.000',
  },
  'line_items': withLines
      ? [
          billLineJson(),
          billLineJson(
            id: '102',
            no: 2,
            item: 'Cement 50kg',
            grn: 'GRN-0002',
            invoicePrice: '105.000',
            match: 'VARIANCE',
          ),
        ]
      : <Map<String, dynamic>>[],
  'adjustments': [
    {
      'id': 61,
      'po_adjustment': 9,
      'sequence': 1,
      'name': 'Freight',
      'direction': 'ADD',
      'in_item_cost': false,
      'expected_amount': '100.000',
      'amount': '120.000',
      'amount_overridden': true,
    },
  ],
  'settlement_history': {
    'events': [
      {
        'date': '2026-12-10',
        'kind': 'BILL',
        'document': 'TCL-BILL-261210-0001',
        'document_id': vendorBillId,
        'description': 'Supplier invoice SUP-INV-100',
        'amount': '2320.000',
        'balance': '2320.000',
      },
      if (status == 'POSTED')
        {
          'date': '2026-12-15',
          'kind': 'PAYMENT',
          'document': 'PAY-0009',
          'document_id': '9',
          'description': 'Bank Transfer',
          'amount': '-500.000',
          'balance': '1820.000',
        },
      if (status == 'POSTED')
        {
          'date': '2026-12-16',
          'kind': 'ADJUSTMENT',
          'document': 'VADJ-0003',
          'document_id': '33',
          'description': 'Adjustment of advance',
          'amount': '-200.000',
          'balance': '1620.000',
        },
      if (status == 'POSTED')
        {
          'date': '2026-12-17',
          'kind': 'REVERSAL',
          'document': 'VADJ-0003',
          'document_id': '33',
          'description': 'Adjustment reversed',
          'amount': '200.000',
          'balance': '1820.000',
        },
    ],
    'pending': [
      if (status == 'POSTED')
        {
          'kind': 'PAYMENT',
          'document': 'PAY-0010',
          'document_id': '10',
          'status': 'PENDING_APPROVAL',
          'amount': '300.000',
        },
    ],
    'closing_balance': '1820.000',
  },
  'signatory_details': <String, dynamic>{},
  'signatory_history': {'count': 0, 'results': const <Object>[]},
};

/// What `match/` answers (inside `data`).
const vendorBillMatchJson = <String, dynamic>{
  'bill_id': vendorBillId,
  'match_status': 'VARIANCE',
  'tolerance_percentage': '5.000',
  'summary': {
    'po_value': '2000.000',
    'received_value': '2000.000',
    'invoice_value': '2050.000',
    'price_variance_amount': '50.000',
    'variance_breakdown': {
      'unit_price': '50.000',
      'discount': '0.000',
      'adjustments': '20.000',
      'other_charges': '0.000',
      'total': '70.000',
      'fx_and_rounding_base': '0.000',
      'ppv_base': '70.000',
    },
    'po_expected_payable': '2300.000',
    'difference_from_po': '20.000',
    'matched_lines': 1,
    'variance_lines': 1,
    'exception_lines': 0,
    'total_lines': 2,
  },
};

/// The received lines still to bill: two on one order, one on another.
const billableLinesJson = <Map<String, dynamic>>[
  {
    'grn_line': 'gl1',
    'grn': 'grn1',
    'grn_no': 'GRN-0001',
    'purchase_order': 'po41',
    'po_no': 'PO-2026-0041',
    'po_line': 'pl1',
    'item': 5,
    'item_name': 'Steel Rod 12mm',
    'po_unit_price': '100.000',
    'received_quantity': '10.000',
    'available_to_bill': '10.000',
    'po_discount_amount': '0.000',
    'expected_discount': '50.000',
    'expected_adjustments': [
      {
        'po_adjustment': 'adj9',
        'name': 'Freight',
        'direction': 'ADD',
        'in_item_cost': false,
        'amount': '100.000',
      },
    ],
    'vat_percentage': '15.000',
    'ait_percentage': '5.000',
  },
  {
    'grn_line': 'gl2',
    'grn': 'grn2',
    'grn_no': 'GRN-0002',
    'purchase_order': 'po41',
    'po_no': 'PO-2026-0041',
    'po_line': 'pl2',
    'item': 6,
    'item_name': 'Cement 50kg',
    'po_unit_price': '200.000',
    'received_quantity': '4.000',
    'available_to_bill': '4.000',
    'po_discount_amount': '0.000',
    'expected_discount': '0.000',
    'expected_adjustments': <Map<String, dynamic>>[],
    'vat_percentage': '15.000',
    'ait_percentage': '0.000',
  },
  {
    'grn_line': 'gl3',
    'grn': 'grn3',
    'grn_no': 'GRN-0003',
    'purchase_order': 'po42',
    'po_no': 'PO-2026-0042',
    'po_line': 'pl3',
    'item': 7,
    'item_name': 'Paint 5L',
    'po_unit_price': '30.000',
    'received_quantity': '6.000',
    'available_to_bill': '6.000',
    'po_discount_amount': '0.000',
    'expected_discount': '0.000',
    'expected_adjustments': <Map<String, dynamic>>[],
    'vat_percentage': '15.000',
    'ait_percentage': '0.000',
  },
];

class FakeBillApi extends FakeAssetApi {
  FakeBillApi({super.legacy});

  List<Map<String, dynamic>> bills = [billRowJson()];
  Map<String, dynamic> bill = billJson();

  /// Whether the next list has a second page.
  bool moreBills = false;

  Map<String, dynamic> _list(Map<String, dynamic> query) {
    final page = int.tryParse('${query['page'] ?? 1}') ?? 1;
    final more = moreBills && page == 1;
    return {
      'count': bills.length + (more ? 1 : 0),
      'next': more ? 'http://x/?page=2' : null,
      'current_page': page,
      'total_pages': more ? 2 : 1,
      'results': page == 1
          ? bills
          : [
              billRowJson(
                id: '8',
                billNo: 'TCL-BILL-261211-0002',
                supplier: 'Second Page Ltd',
              ),
            ],
    };
  }

  @override
  dynamic answer(String endpoint, Map<String, dynamic> query) {
    if (endpoint == ApiEndpoints.vendorBillLookupCompanies) {
      return {
        'results': [
          {'id': otherCompanyId, 'label': 'Other Ltd'},
          {'id': ownCompanyId, 'label': 'Tanvir Ltd'},
        ],
      };
    }
    if (endpoint == ApiEndpoints.vendorBillLookupSuppliers) {
      final search = (query['search'] as String?)?.toLowerCase();
      return {
        'results': [
          for (final s in const [
            {'id': '31', 'label': 'Delta Traders'},
            {'id': '32', 'label': 'Omega Supplies'},
          ])
            if (search == null ||
                (s['label'] as String).toLowerCase().contains(search))
              s,
        ],
      };
    }
    if (endpoint == ApiEndpoints.vendorBillList) return _list(query);
    if (endpoint == ApiEndpoints.vendorBillDetails(vendorBillId)) {
      return {'data': bill};
    }
    if (endpoint == ApiEndpoints.vendorBillMatch(vendorBillId)) {
      return {'data': vendorBillMatchJson};
    }
    if (endpoint == ApiEndpoints.vendorBillBillableGrns) {
      return {
        'data': query['supplier'] == '31'
            ? billableLinesJson
            : const <Object>[],
      };
    }
    return super.answer(endpoint, query);
  }

  @override
  dynamic written(String method, String endpoint) {
    if (endpoint == ApiEndpoints.vendorBillCreate) {
      return {
        'message': 'Vendor Bill TCL-BILL-261223-0002 created.',
        'data': {'id': '9', 'bill_no': 'TCL-BILL-261223-0002'},
      };
    }
    return {'message': 'done'};
  }
}

/// Pumps [home] on a phone-wide, very tall screen, signed in to the company
/// with reference 7. Pushed named routes show their name and argument.
Future<void> openBillPage(
  WidgetTester tester,
  FakeBillApi api,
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
        Provider(create: (_) => VendorBillRepository(apiService: api)),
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
