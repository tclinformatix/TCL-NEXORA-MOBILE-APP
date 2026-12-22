import 'package:nexora/services/api_service.dart';
import 'package:nexora/utils/api_endpoints.dart';

import 'asset_setup_fixtures.dart';
import 'rfq_fixtures.dart';
import 'supplier_quotation_fixtures.dart';

const comparisonId = '9d4e1a73-5b28-4c60-8f17-2a6c0e9b3d85';

/// The id of the requisition the statement's RFQ was made from.
const comparisonRequisitionId = 'c3a8e5b0-21d4-47fa-8e6b-9d0f7a1c3e52';

/// Two quotations are compared: Acme's, and Zenith's.
const zenithQuotationId = 'sq-2';

/// A quotation line's id is a number.
const acmeCementPrice = 11;
const zenithCementPrice = 21;
const acmeSandPrice = 12;

Map<String, dynamic> comparisonRowJson({
  String id = comparisonId,
  String number = 'PRJ-1-CS-261215-1',
  String status = 'DRAFT',
  String statusLabel = 'Draft',
  int awarded = 0,
  int unawarded = 2,
}) => {
  'id': id,
  'comparison_no': number,
  'rfq': rfqId,
  'rfq_no': 'PRJ-1-RFQ-261210-1',
  'comparison_status': status,
  'status_display': statusLabel,
  'awards_count': awarded,
  'unawarded_count': unawarded,
  'compared_quotations_count': 2,
  'recommendation_notes': 'Zenith is cheaper',
  'created_by': '101',
  'created_by_name': 'Rahim Uddin',
  'created_at': '2026-12-15T09:30:00Z',
  'last_updated_at': '2026-12-15T09:30:00Z',
};

Map<String, dynamic> comparisonPriceJson({
  required int line,
  required String quotationNo,
  required String unitPrice,
  required String total,
}) => {
  'quotation_line_id': '$line',
  'quotation_no': quotationNo,
  'unit_price': unitPrice,
  'line_total': total,
  'vat_pct': '5.000',
  'ait_pct': '2.000',
  'discount': '0.000',
};

Map<String, dynamic> comparisonAwardJson({
  String supplierId = acmeId,
  String supplier = 'Acme Traders',
  int line = acmeCementPrice,
}) => {
  'award_id': 'award-1',
  'awarded_to_supplier_id': supplierId,
  'awarded_to_supplier_name': supplier,
  'awarded_quotation_line_id': '$line',
};

Map<String, dynamic> comparisonSignatoryJson({bool canDecide = true}) => {
  'pk': 5,
  'layer_final_status': 'Pending',
  'sequence_no': 1,
  'status': 'Pending',
  'role': 'Procurement Head',
  'can_approve': canDecide,
  'can_reject': canDecide,
  'can_override_approve': false,
  'can_override_reject': false,
  'sequence_approver_informtion': {
    'id': '102',
    'full_name': 'Karim Mia',
    'department_name': 'Procurement',
    'designation_title': 'Head',
    'comments': '',
    'layer_status': 'Pending',
  },
  'action_by_information': <String, dynamic>{},
  'action_at': null,
  'extra_informations': <String, dynamic>{},
};

/// A statement as the details endpoint sends it, inside `data`. Cement is
/// quoted by both suppliers, Zenith's price the lower; Sand by Acme alone.
Map<String, dynamic> comparisonRecordJson({
  String status = 'DRAFT',
  String statusLabel = 'Draft',

  /// The award on Cement, and whether Sand is awarded to Acme as well.
  Map<String, dynamic>? cementAward,
  bool sandAwarded = false,
  List<Map<String, dynamic>> orders = const [],
}) {
  final awarded = (cementAward == null ? 0 : 1) + (sandAwarded ? 1 : 0);
  final decided = status == 'PENDING_APPROVAL' || status == 'APPROVED';
  return {
    ...comparisonRowJson(
      status: status,
      statusLabel: statusLabel,
      awarded: awarded,
      unawarded: 2 - awarded,
    ),
    'requisition': comparisonRequisitionId,
    'requisition_no': 'REQ-0042',
    'rejection_reason': status == 'REJECTED' ? 'Prices too high' : null,
    'approved_at': status == 'APPROVED' ? '2026-12-16T10:00:00Z' : null,
    'approved_by': null,
    'approved_by_name': status == 'APPROVED' ? 'Karim Mia' : null,
    'rejected_at': null,
    'rejected_by': null,
    'rejected_by_name': null,
    'last_updated_by': null,
    'last_updated_by_name': 'Rahim Uddin',
    'can_submit': status == 'DRAFT',
    'can_re_draft': status == 'REJECTED',
    'can_re_submit': status == 'DRAFT',
    'po': orders,
    'compared_quotations_info': [
      {
        'id': quotationId,
        'quotation_no': 'PRJ-1-SQ-261212-1',
        'supplier_id': acmeId,
        'supplier_name': 'Acme Traders',
        'grand_total': '26700.000',
        'status': 'SUBMITTED',
      },
      {
        'id': zenithQuotationId,
        'quotation_no': 'PRJ-1-SQ-261212-2',
        'supplier_id': zenithId,
        'supplier_name': 'Zenith Supply',
        'grand_total': '24900.000',
        'status': 'SUBMITTED',
      },
    ],
    'comparison_grid': [
      {
        'rfq_line_item_id': '1',
        'line_no': 1,
        'item_id': 'item-1',
        'item_name': 'Cement',
        'quantity': '50.000',
        'supplier_prices': {
          acmeId: comparisonPriceJson(
            line: acmeCementPrice,
            quotationNo: 'PRJ-1-SQ-261212-1',
            unitPrice: '500.000',
            total: '25650.000',
          ),
          zenithId: comparisonPriceJson(
            line: zenithCementPrice,
            quotationNo: 'PRJ-1-SQ-261212-2',
            unitPrice: '480.000',
            total: '24900.000',
          ),
        },
        'current_award': cementAward,
      },
      {
        'rfq_line_item_id': '2',
        'line_no': 2,
        'item_id': 'item-2',
        'item_name': 'Sand',
        'quantity': '10.500',
        'supplier_prices': {
          acmeId: comparisonPriceJson(
            line: acmeSandPrice,
            quotationNo: 'PRJ-1-SQ-261212-1',
            unitPrice: '100.000',
            total: '1050.000',
          ),
        },
        'current_award': sandAwarded
            ? comparisonAwardJson(line: acmeSandPrice)
            : null,
      },
    ],
    'supplier_summary': [
      if (awarded > 0)
        {
          'supplier_id': acmeId,
          'supplier_name': 'Acme Traders',
          'total_awarded_lines': awarded,
          'awarded_grand_total': awarded == 2 ? '26700.000' : '1050.000',
        },
    ],
    'line_awards': const <Map<String, dynamic>>[],
    'signatory_details': decided
        ? {
            '1': [comparisonSignatoryJson()],
          }
        : <String, dynamic>{},
    'signatory_history': {'count': 0, 'results': const <Object>[]},
  };
}

/// The ERP's comparative statement endpoints, over the quotations they compare.
class FakeComparisonApi extends FakeQuotationApi {
  FakeComparisonApi({super.legacy});

  List<Map<String, dynamic>> comparisons = [
    comparisonRowJson(),
    comparisonRowJson(
      id: 'cs-2',
      number: 'PRJ-1-CS-261216-1',
      status: 'APPROVED',
      statusLabel: 'Approved',
      awarded: 2,
      unawarded: 0,
    ),
  ];

  Map<String, dynamic> comparison = comparisonRecordJson();

  /// The submitted quotations of the RFQ, which a new statement compares.
  List<Map<String, dynamic>> comparable = [
    {
      'id': quotationId,
      'quotation_no': 'PRJ-1-SQ-261212-1',
      'supplier_name': 'Acme Traders',
    },
    {
      'id': zenithQuotationId,
      'quotation_no': 'PRJ-1-SQ-261212-2',
      'supplier_name': 'Zenith Supply',
    },
  ];

  Map<String, dynamic> _page(List<Map<String, dynamic>> rows) => {
    'count': rows.length,
    'next': null,
    'results': rows,
  };

  @override
  dynamic answer(String endpoint, Map<String, dynamic> query) {
    if (endpoint == ApiEndpoints.comparisonUtils) {
      return {
        if (query['static'] == 'true') ...{
          'companies': [
            {
              'id': otherCompanyId,
              'reference_id': 3,
              'company_name': 'Other Ltd',
            },
            {
              'id': ownCompanyId,
              'reference_id': 7,
              'company_name': 'Tanvir Ltd',
            },
          ],
          'status': {
            'DRAFT': 'Draft',
            'PENDING_APPROVAL': 'Pending Approval',
            'APPROVED': 'Approved',
            'REJECTED': 'Rejected',
            'CANCELLED': 'Cancelled',
          },
        },
        if (query['request_for_quotations'] == 'true')
          'request_for_quotations': _page(const [
            {'id': rfqId, 'rfq_no': 'PRJ-1-RFQ-261210-1'},
          ]),
        if (query['supplier_quotations'] == 'true' && query['rfq_id'] != null)
          'supplier_quotations': _page(comparable),
      };
    }
    if (endpoint == ApiEndpoints.comparisonList) {
      return {
        'count': comparisons.length,
        'total_pages': 1,
        'current_page': 1,
        'next': null,
        'results': comparisons,
      };
    }
    if (endpoint == ApiEndpoints.comparisonDetails(comparisonId)) {
      return {'data': comparison};
    }
    return super.answer(endpoint, query);
  }

  @override
  String absoluteUrl({
    required BackendSource backend,
    required String endpoint,
  }) => 'https://erp.test$endpoint';

  @override
  dynamic written(String method, String endpoint) =>
      endpoint == ApiEndpoints.comparisonCreate
      ? {
          'message': 'Comparative Statement PRJ-1-CS-261217-1 created.',
          'data': {'id': comparisonId, 'comparison_no': 'PRJ-1-CS-261217-1'},
        }
      : super.written(method, endpoint);
}
