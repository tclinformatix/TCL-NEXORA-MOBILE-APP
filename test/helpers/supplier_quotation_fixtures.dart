import 'package:nexora/utils/api_endpoints.dart';

import 'asset_setup_fixtures.dart';
import 'rfq_fixtures.dart';

const quotationId = '6c1d9a84-2f37-4b5e-8a90-3e7b5d21c4f6';

/// A quotation line's id is a number.
const quotationLineId = 11;

Map<String, dynamic> quotationRowJson({
  String id = quotationId,
  String number = 'PRJ-1-SQ-261212-1',
  String status = 'VIEWED',
  String statusLabel = 'Viewed',
  String supplier = 'Acme Traders',
  String code = 'SUP-1',
}) => {
  'id': id,
  'quotation_no': number,
  'rfq': rfqId,
  'rfq_no': 'PRJ-1-RFQ-261210-1',
  'supplier': acmeId,
  'supplier_name': supplier,
  'supplier_code': code,
  'quotation_status': status,
  'status_display': statusLabel,
  'subtotal': '26050.000',
  'value_added_tax_amount': '1250.000',
  'advance_income_tax_amount': '500.000',
  'discount_amount': '100.000',
  'grand_total': '26700.000',
  'quotation_date': null,
  'validity_date': null,
  'proposed_delivery_date': null,
  'line_items_count': 2,
  'submitted_at': null,
  'submitted_by': null,
  'submitted_by_name': null,
  'created_by': '101',
  'created_by_name': 'Rahim Uddin',
  'created_at': '2026-12-12T09:30:00Z',
  'last_updated_at': '2026-12-12T09:30:00Z',
};

Map<String, dynamic> quotationLineJson({
  int id = quotationLineId,
  int number = 1,
  String name = 'Cement',
  String quantity = '50.000',
  String unitPrice = '500.000',
  double subtotal = 25000,
  String vatPercentage = '5.000',
  String vat = '1250.000',
  String aitPercentage = '2.000',
  String ait = '500.000',
  String discount = '100.000',
  String total = '25650.000',
  String notes = 'Delivered price',
}) => {
  'id': id,
  'supplier_quotation': quotationId,
  'line_no': number,
  'rfq_line_item': number,
  'rfq_line_item_line_no': number,
  'tagged_requisition_line': 'line-$number',
  'tagged_po_line': null,
  'item_id': 'item-$number',
  'item_name': name,
  'item_sku': 'SKU-$number',
  'quoted_quantity': quantity,
  'quoted_unit': 'bag',
  'unit_price': unitPrice,
  'line_sub_total': subtotal,
  'value_added_tax_percentage': vatPercentage,
  'value_added_tax_amount': vat,
  'advance_income_tax_percentage': aitPercentage,
  'advance_income_tax_amount': ait,
  'discount_amount': discount,
  'line_total': total,
  'notes': notes,
};

/// A quotation as the details endpoint sends it, inside `data`. The server
/// allows cancelling only one already cancelled, which is its fault.
Map<String, dynamic> quotationRecordJson({
  String status = 'VIEWED',
  String statusLabel = 'Viewed',
}) {
  final open = status == 'PENDING' || status == 'VIEWED';
  return {
    ...quotationRowJson(status: status, statusLabel: statusLabel),
    'exchange_rate': '1.0000',
    'quotation_currency': 1,
    'quotation_currency_code': 'BDT',
    'quotation_date': '2026-12-11',
    'validity_date': '2099-01-31',
    'proposed_delivery_date': '2099-01-15',
    'delivery_terms': 'Delivered to site',
    'payment_terms': '30 days',
    'value_added_tax_percentage': '0.000',
    'advance_income_tax_percentage': '0.000',
    'terms_and_conditions_id': null,
    'notes': 'Prices hold for a month',
    'last_updated_by': null,
    'last_updated_by_name': null,
    'submitted_by_name': status == 'SUBMITTED' ? 'Karim Ali' : null,
    'submitted_at': status == 'SUBMITTED' ? '2026-12-13T10:00:00Z' : null,
    'line_items': [
      quotationLineJson(),
      quotationLineJson(
        id: 12,
        number: 2,
        name: 'Sand',
        quantity: '10.500',
        unitPrice: '100.000',
        subtotal: 1050,
        vatPercentage: '0.000',
        vat: '0.000',
        aitPercentage: '0.000',
        ait: '0.000',
        discount: '0.000',
        total: '1050.000',
        notes: '',
      ),
    ],
    'can_submit': open,
    'can_cancel': status == 'CANCELLED',
    'can_edit': open,
  };
}

/// The ERP's supplier quotation endpoints, over the RFQs they answer.
class FakeQuotationApi extends FakeRfqApi {
  FakeQuotationApi({super.legacy});

  List<Map<String, dynamic>> quotations = [
    quotationRowJson(),
    quotationRowJson(
      id: 'sq-2',
      number: 'PRJ-1-SQ-261212-2',
      status: 'SUBMITTED',
      statusLabel: 'Submitted',
      supplier: 'Zenith Supply',
      code: 'SUP-2',
    ),
  ];

  Map<String, dynamic> quotation = quotationRecordJson();

  /// The RFQ's items with no price yet.
  List<Map<String, dynamic>> unquoted = [
    rfqLineJson(id: '3', number: 3, name: 'Rod', quantity: '20.000'),
  ];

  Map<String, dynamic> _list(List<Map<String, dynamic>> rows) => {
    'count': rows.length,
    'next': null,
    'results': rows,
  };

  @override
  dynamic answer(String endpoint, Map<String, dynamic> query) {
    if (endpoint == ApiEndpoints.supplierQuotationUtils) {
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
            'PENDING': 'Pending',
            'VIEWED': 'Viewed',
            'SUBMITTED': 'Submitted',
            'CANCELLED': 'Cancelled',
          },
        },
        if (query['suppliers'] == 'true')
          'suppliers': _list(const [
            {'id': acmeId, 'supplier_name': 'Acme Traders'},
            {'id': zenithId, 'supplier_name': 'Zenith Supply'},
          ]),
        if (query['rfqs'] == 'true')
          'rfqs': _list(const [
            {'id': rfqId, 'rfq_no': 'PRJ-1-RFQ-261210-1'},
          ]),
      };
    }
    if (endpoint == ApiEndpoints.supplierQuotationLineUtils) {
      return {'rfq_lines': unquoted};
    }
    if (endpoint == ApiEndpoints.supplierQuotationList) {
      return {
        'count': quotations.length,
        'total_pages': 1,
        'current_page': 1,
        'next': null,
        'results': quotations,
      };
    }
    if (endpoint == ApiEndpoints.supplierQuotationDetails(quotationId)) {
      return {'data': quotation};
    }
    return super.answer(endpoint, query);
  }
}
