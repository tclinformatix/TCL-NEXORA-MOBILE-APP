import 'package:nexora/utils/api_endpoints.dart';

import 'asset_setup_fixtures.dart';
import 'raised_requisition_fixtures.dart';

const rfqId = '8b2f6d1a-3c94-4e57-a0d2-6f41b7c9e815';
const rfqLineId = '1e9c4b7a-52d8-4f36-b1a9-7c0d3e8f2a64';
const acmeId = 'sup-acme';
const zenithId = 'sup-zenith';
const orderId = '4a7e2c91-6b3d-4f58-9c02-e1d8a5f37b46';

Map<String, dynamic> rfqRowJson({
  String id = rfqId,
  String number = 'PRJ-1-RFQ-261210-1',
  String status = 'DRAFT',
  String statusLabel = 'Draft',
  String location = 'Site Office',
}) => {
  'id': id,
  'rfq_no': number,
  'status': status,
  'status_display': statusLabel,
  'deadline': '2099-12-30',
  'delivery_location': location,
  'item_required_delivery_date': null,
  'notes': 'Quote delivered prices',
  'terms_and_conditions_id': null,
  'raised_requisition_for_po_id': raisedRequisitionId,
  'po_id': null,
  'supplier_count': 2,
  'line_items_count': 2,
  'quotation_count': 2,
  'created_by': '101',
  'created_by_name': 'Rahim Uddin',
  'created_at': '2026-12-10T09:30:00Z',
  'last_updated_by': null,
  'last_updated_by_name': null,
  'last_updated_at': '2026-12-10T09:30:00Z',
};

Map<String, dynamic> rfqLineJson({
  String id = rfqLineId,
  int number = 1,
  String name = 'Cement',
  String quantity = '50.000',
  String description = 'Grade 43',
}) => {
  'id': id,
  'rfq': rfqId,
  'line_no': number,
  'tagged_requisition_line': 'line-$number',
  'tagged_po_line': null,
  'source_type': 'REQUISITION',
  'item_id': 'item-$number',
  'item_name': name,
  'item_sku': 'SKU-$number',
  'quantity': quantity,
  'source_quantity': quantity,
  'description': description,
};

/// An RFQ as the details endpoint sends it, inside `data`.
Map<String, dynamic> rfqRecordJson({
  String status = 'DRAFT',
  String statusLabel = 'Draft',
}) => {
  ...rfqRowJson(status: status, statusLabel: statusLabel),
  'line_items': [
    rfqLineJson(),
    rfqLineJson(
      id: 'rfq-line-2',
      number: 2,
      name: 'Sand',
      quantity: '10.500',
      description: '',
    ),
  ],
  'selected_suppliers_info': [
    {
      'id': acmeId,
      'supplier_name': 'Acme Traders',
      'supplier_quotation_pk': 'sq-1',
    },
    {
      'id': zenithId,
      'supplier_name': 'Zenith Supply',
      'supplier_quotation_pk': 'sq-2',
    },
  ],
  'active_comparison_id': null,
  'submitted_quotation_count': 1,
  'can_publish': status == 'DRAFT',
  'can_cancel': status != 'CANCELLED',
  'raised_requisition_for_po_code': 'RFP-0001',
  'raised_requisition_for_po_pk': raisedRequisitionId,
  'requisition_no': 'REQ-0042',
  'requisition_pk': approvedRequisitionId,
};

/// An RFQ raised from a purchase order: no raise or requisition behind it.
Map<String, dynamic> rfqFromOrderJson() => {
  ...rfqRecordJson(),
  'po_id': orderId,
  'po_no': 'PO-0007',
  'raised_requisition_for_po_id': null,
  'raised_requisition_for_po_code': null,
  'raised_requisition_for_po_pk': null,
  'requisition_no': null,
  'requisition_pk': null,
  'item_required_delivery_date': '2099-12-20',
  'terms_and_conditions_id': 5,
  'line_items': [
    {...rfqLineJson(), 'source_type': 'PO'},
  ],
};

/// The capable-vendors answer: one covers everything, one part, one nothing.
Map<String, dynamic> capableVendorsJson() => {
  'items': [
    {'id': 'item-1', 'label': 'Cement', 'sku': 'SKU-1'},
    {'id': 'item-2', 'label': 'Sand', 'sku': 'SKU-2'},
  ],
  'suppliers': [
    _match(acmeId, 'Acme Traders', ['Cement', 'Sand']),
    _match(zenithId, 'Zenith Supply', ['Sand']),
    _match('sup-nova', 'Nova Stationers', const []),
  ],
};

Map<String, dynamic> _match(String id, String name, List<String> items) => {
  'id': id,
  'vendor_name': name,
  'supplier_name': name,
  'matched_count': items.length,
  'total_items': 2,
  'matched_items': [
    for (final item in items) {'label': item, 'via': 'ITEM'},
  ],
};

/// The ERP's RFQ endpoints, over the raised requisitions they are made from.
class FakeRfqApi extends FakeRaisedApi {
  FakeRfqApi({super.legacy});

  List<Map<String, dynamic>> rfqs = [
    rfqRowJson(),
    rfqRowJson(
      id: 'rfq-2',
      number: 'PRJ-2-RFQ-261211-1',
      status: 'PUBLISHED',
      statusLabel: 'Published',
      location: 'Central Store',
    ),
  ];

  Map<String, dynamic> rfq = rfqRecordJson();

  static const List<Map<String, dynamic>> _suppliers = [
    {'id': acmeId, 'supplier_name': 'Acme Traders'},
    {'id': zenithId, 'supplier_name': 'Zenith Supply'},
  ];

  static const List<Map<String, dynamic>> _raises = [
    {
      'id': raisedRequisitionId,
      'raised_no': 'RFP-0001',
      'requisition_no': 'REQ-0042',
    },
  ];

  Map<String, dynamic> _list(List<Map<String, dynamic>> rows) => {
    'count': rows.length,
    'next': null,
    'results': rows,
  };

  @override
  dynamic answer(String endpoint, Map<String, dynamic> query) {
    if (endpoint == ApiEndpoints.rfqUtils) {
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
            'PUBLISHED': 'Published',
            'CANCELLED': 'Cancelled',
          },
        },
        if (query['suppliers'] == 'true') 'suppliers': _list(_suppliers),
        if (query['raised_requisitions_for_po'] == 'true')
          'raised_requisitions_for_po': _list(_raises),
        if (query['purchase_orders'] == 'true')
          'purchase_orders': _list(const [
            {'id': orderId, 'po_no': 'PO-0007'},
          ]),
        if (query['terms_and_conditions'] == 'true')
          'terms_and_conditions': _list(const [
            {'id': 5, 'title': 'Standard supply terms'},
          ]),
      };
    }
    if (endpoint == ApiEndpoints.rfqCapableVendors) {
      return capableVendorsJson();
    }
    if (endpoint == ApiEndpoints.rfqList) {
      return {
        'count': rfqs.length,
        'total_pages': 1,
        'current_page': 1,
        'next': null,
        'results': rfqs,
      };
    }
    if (endpoint == ApiEndpoints.rfqDetails(rfqId)) return {'data': rfq};
    return super.answer(endpoint, query);
  }

  @override
  dynamic written(String method, String endpoint) =>
      endpoint == ApiEndpoints.rfqRaiseFromRequisition ||
          endpoint == ApiEndpoints.rfqRaiseFromPo
      ? {
          'message': 'RFQ raised successfully.',
          'data': {'id': 'rfq-9', 'rfq_no': 'PRJ-1-RFQ-261220-9'},
        }
      : super.written(method, endpoint);
}
