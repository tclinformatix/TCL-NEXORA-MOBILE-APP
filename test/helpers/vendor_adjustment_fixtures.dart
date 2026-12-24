import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/providers/signatory_details_provider.dart';
import 'package:nexora/repositories/erpSignatoryRepositories/erp_signatory_approvals_repository.dart';
import 'package:nexora/repositories/procurementManagementRepositories/vendor_adjustment_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import 'asset_setup_fixtures.dart';
import 'requisition_report_fixtures.dart' show ReportAuthProvider;
import 'requisition_test_app.dart' show RequisitionPermissions;

const vendorAdjustmentId = '61';

const vendorAdjustmentStatusWords = {
  'DRAFT': 'Draft',
  'SUBMITTED': 'Submitted',
  'APPROVED': 'Approved',
  'POSTED': 'Posted',
  'REVERSED': 'Reversed',
  'REJECTED': 'Rejected',
  'CANCELLED': 'Cancelled',
};

/// What the list answers for one adjustment.
Map<String, dynamic> adjustmentRowJson({
  String id = vendorAdjustmentId,
  String adjustmentNo = 'TCL-VADJ-261215-0001',
  String status = 'DRAFT',
  String supplier = 'Delta Traders',
  String total = '1500.000',
  bool suggested = false,
}) => {
  'id': id,
  'adjustment_no': adjustmentNo,
  'company': ownCompanyId,
  'supplier': 31,
  'supplier_name': supplier,
  'adjustment_date': '2026-12-15',
  'status': status,
  'status_display': vendorAdjustmentStatusWords[status] ?? status,
  'total_amount': total,
  'is_system_suggested': suggested,
  'created_at': '2026-12-15T10:00:00+06:00',
};

/// One signatory of the chain, waiting to decide.
Map<String, dynamic> adjustmentSignatoryJson() => {
  'pk': 5,
  'layer_final_status': 'Pending',
  'sequence_no': 1,
  'status': 'Pending',
  'role': 'Finance Head',
  'can_approve': true,
  'can_reject': true,
  'can_override_approve': false,
  'can_override_reject': false,
  'sequence_approver_informtion': {
    'id': '102',
    'full_name': 'Karim Mia',
    'department_name': 'Finance',
    'designation_title': 'Head',
    'comments': '',
    'layer_status': 'Pending',
  },
  'action_by_information': <String, dynamic>{},
  'action_at': null,
  'extra_informations': <String, dynamic>{},
};

/// What the detail answers (not wrapped in `data`).
Map<String, dynamic> adjustmentJson({
  String status = 'DRAFT',
  bool signatories = false,
  String rejectionReason = '',
  String journalEntryNo = '',
  bool suggested = false,
}) => {
  ...adjustmentRowJson(status: status, suggested: suggested),
  'narration': 'Use the advance paid on the PO',
  'suggested_for_bill': null,
  'journal_entry': journalEntryNo.isEmpty ? null : 88,
  'journal_entry_no': journalEntryNo,
  'reversal_entry': null,
  'created_by': 5,
  'submitted_by': null,
  'approved_by': null,
  'rejection_reason': rejectionReason,
  'posted_at': status == 'POSTED' ? '2026-12-16T09:00:00+06:00' : null,
  'reversed_at': null,
  'lines': [
    {
      'id': 1,
      'sequence': 1,
      'advance': 71,
      'advance_no': 'ADV-0001',
      'advance_kind': 'ADVANCE',
      'vendor_bill': 7,
      'bill_no': 'TCL-BILL-261210-0001',
      'supplier_invoice_no': 'SUP-INV-100',
      'po_no': 'PO-2026-0041',
      'amount': '1000.000',
      'ait_released': '50.000',
      'ap_settled': '950.000',
      'cost_center': null,
    },
    {
      'id': 2,
      'sequence': 2,
      'advance': 72,
      'advance_no': 'CR-0007',
      'advance_kind': 'AP_CREDIT',
      'vendor_bill': 8,
      'bill_no': 'TCL-BILL-261211-0002',
      'supplier_invoice_no': 'SUP-INV-101',
      'po_no': '',
      'amount': '500.000',
      'ait_released': '0.000',
      'ap_settled': '500.000',
      'cost_center': null,
    },
  ],
  'status_history': [
    {
      'from_status': '',
      'to_status': 'DRAFT',
      'action_note': 'Created',
      'acted_at': '2026-12-15T10:00:00+06:00',
    },
    if (status != 'DRAFT')
      {
        'from_status': 'DRAFT',
        'to_status': status,
        'action_note': 'Moved on',
        'acted_at': '2026-12-15T11:00:00+06:00',
      },
  ],
  'signatory_details': signatories
      ? {
          '1': [adjustmentSignatoryJson()],
        }
      : <String, dynamic>{},
  'signatory_history': {'count': 0, 'results': const <Object>[]},
};

const openCreditsJson = [
  {
    'id': 71,
    'advance_no': 'ADV-0001',
    'kind': 'ADVANCE',
    'po_no': 'PO-2026-0041',
    'advance_date': '2026-12-01',
    'available': '1200.000',
  },
  {
    'id': 72,
    'advance_no': 'CR-0007',
    'kind': 'AP_CREDIT',
    'po_no': '',
    'advance_date': '2026-12-05',
    'available': '500.000',
  },
];

const openBillsJson = [
  {
    'id': 7,
    'bill_no': 'TCL-BILL-261210-0001',
    'supplier_invoice_no': 'SUP-INV-100',
    'supplier_invoice_date': '2026-12-10',
    'po_no': 'PO-2026-0041',
    'remaining': '1520.500',
    'available': '1520.500',
    'payment_hold': false,
  },
  {
    'id': 8,
    'bill_no': 'TCL-BILL-261211-0002',
    'supplier_invoice_no': 'SUP-INV-101',
    'supplier_invoice_date': '2026-12-11',
    'po_no': '',
    'remaining': '800.000',
    'available': '0.000',
    'payment_hold': true,
  },
];

class FakeAdjustmentApi extends FakeAssetApi {
  FakeAdjustmentApi({super.legacy});

  List<Map<String, dynamic>> adjustments = [adjustmentRowJson()];
  Map<String, dynamic> adjustment = adjustmentJson();
  List<Map<String, dynamic>> credits = [
    for (final c in openCreditsJson) {...c},
  ];
  List<Map<String, dynamic>> bills = [
    for (final b in openBillsJson) {...b},
  ];

  /// What the suggestion for a bill answers.
  List<Map<String, dynamic>> suggestion = [
    {
      'advance': 71,
      'vendor_bill': 7,
      'amount': '1000.000',
      'ait_released': '50.000',
      'ap_settled': '950.000',
    },
  ];

  /// Whether the next list has a second page.
  bool moreAdjustments = false;

  Map<String, dynamic> _list(Map<String, dynamic> query) {
    final page = int.tryParse('${query['page'] ?? 1}') ?? 1;
    final more = moreAdjustments && page == 1;
    return {
      'count': adjustments.length + (more ? 1 : 0),
      'next': more ? 'http://x/?page=2' : null,
      'current_page': page,
      'total_pages': more ? 2 : 1,
      'results': page == 1
          ? adjustments
          : [
              adjustmentRowJson(
                id: '62',
                adjustmentNo: 'TCL-VADJ-261216-0002',
                supplier: 'Second Page Ltd',
              ),
            ],
    };
  }

  @override
  dynamic answer(String endpoint, Map<String, dynamic> query) {
    if (endpoint == ApiEndpoints.vendorAdjustmentLookupCompanies) {
      return {
        'results': [
          {'id': otherCompanyId, 'label': 'Other Ltd'},
          {'id': ownCompanyId, 'label': 'Tanvir Ltd'},
        ],
      };
    }
    if (endpoint == ApiEndpoints.vendorAdjustmentLookupSuppliers) {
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
    if (endpoint == ApiEndpoints.vendorAdjustmentLookupOpenCredits) {
      return {'results': credits};
    }
    if (endpoint == ApiEndpoints.vendorAdjustmentLookupOpenBills) {
      return {'results': bills};
    }
    if (endpoint == ApiEndpoints.vendorAdjustmentSuggest) {
      return {'results': suggestion};
    }
    if (endpoint == ApiEndpoints.vendorAdjustmentList) return _list(query);
    if (endpoint == ApiEndpoints.vendorAdjustmentDetails(vendorAdjustmentId)) {
      return adjustment;
    }
    return super.answer(endpoint, query);
  }

  @override
  dynamic written(String method, String endpoint) {
    if (endpoint == ApiEndpoints.vendorAdjustmentCreate) {
      return {'id': '63', 'adjustment_no': 'TCL-VADJ-261223-0003'};
    }
    return adjustment;
  }
}

/// Pumps [home] on a phone-wide, very tall screen, signed in to the company
/// with reference 7. Pushed named routes show their name and argument.
Future<void> openAdjustmentPage(
  WidgetTester tester,
  FakeAdjustmentApi api,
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
        Provider(create: (_) => VendorAdjustmentRepository(apiService: api)),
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
