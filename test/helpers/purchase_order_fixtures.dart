import 'package:nexora/services/api_service.dart';
import 'package:nexora/utils/api_endpoints.dart';

import 'asset_setup_fixtures.dart';
import 'comparative_statement_fixtures.dart';
import 'raised_requisition_fixtures.dart';
import 'rfq_fixtures.dart';

/// [orderId] (from the RFQ fixtures) is the order's id, PO-0007.
const orderLineId = 'pol-1';
const orderSandLineId = 'pol-2';
const termsTemplateId = '5';
const bdtId = '1';
const usdId = '2';

/// The order's terms as the web's editor writes them.
const orderTermsHtml =
    '<p>Pay within 30 days.</p><ul><li>Goods at site</li><li>Prices fixed</li></ul>';

Map<String, dynamic> orderRowJson({
  String id = orderId,
  String number = 'PO-0007',
  String status = 'DRAFT',
  String statusLabel = 'Draft',
  String? supplier = 'Acme Traders',
  String settlement = 'SUPPLIER',
  String? employee,
}) => {
  'id': id,
  'po_no': number,
  'status': status,
  'status_display': statusLabel,
  'requisition_no': 'REQ-0042',
  'source_rfq_no': 'PRJ-1-RFQ-261210-1',
  'supplier_name': supplier ?? '',
  'supplier_code': supplier == null ? '' : 'SUP-1',
  'settlement_mode': settlement,
  'settlement_employee_name': employee ?? '',
  'line_items_count': 2,
  'subtotal': '26050.000',
  'grand_total': '26697.000',
  'purchase_currency_code': 'BDT',
  'expected_delivery_date': '2099-12-30',
  'created_at': '2026-12-18T09:30:00Z',
};

Map<String, dynamic> orderLineJson({
  String id = orderLineId,
  int number = 1,
  String name = 'Cement',
  String quantity = '50.000',
  String unitPrice = '500.000',
  String vatPercentage = '5.000',
  String vat = '1245.000',
  String aitPercentage = '2.000',
  String ait = '498.000',
  String discount = '100.000',
  String total = '25647.000',
  String received = '0.000',
  String billed = '0.000',
  String? taggedLine = 'line-1',
}) => {
  'id': id,
  'line_no': number,
  'item': 'item-$number',
  'item_name': name,
  'item_sku': 'SKU-$number',
  'order_unit': 'uom-1',
  'unit_name': 'Bag',
  'unit_symbol': 'bag',
  'description': 'Grade 43',
  'ordered_quantity': quantity,
  'unit_price': unitPrice,
  'value_added_tax_percentage': vatPercentage,
  'value_added_tax_amount': vat,
  'vat_code': '',
  'advance_income_tax_percentage': aitPercentage,
  'advance_income_tax_amount': ait,
  'ait_code': '',
  'discount_amount': discount,
  'line_total': total,
  'received_quantity': received,
  'billed_quantity': billed,
  'tagged_requisition_line': taggedLine,
  'source_comparison_award': null,
  'shop_name': null,
};

/// A requisition line the order did not take.
Map<String, dynamic> orderSourceLineJson({
  String id = 'line-3',
  int item = 3,
  String name = 'Gravel',
  String quantity = '20.000',
  String ordered = '5.000',
}) => {
  'id': id,
  'item_id': 'item-$item',
  'item_name': name,
  'item_sku': 'SKU-$item',
  'uom_id': 'uom-1',
  'unit_name': 'Bag',
  'unit_symbol': 'bag',
  'requisition_quantity': quantity,
  'ordered_quantity': ordered,
  'unit_price': '80.000',
  'specification': 'Washed',
};

Map<String, dynamic> orderSignatoryJson({bool canDecide = true}) =>
    comparisonSignatoryJson(canDecide: canDecide);

/// An order as the details endpoint sends it, inside `data`: Cement and Sand
/// from Acme, VAT 5% and AIT 2%, and one freight charge.
Map<String, dynamic> orderRecordJson({
  String status = 'DRAFT',
  String statusLabel = 'Draft',
  String mode = 'from_requisition',
  String? supplier = 'Acme Traders',
  bool withRfq = true,
  List<Map<String, dynamic>> excluded = const [],
  List<Map<String, dynamic>>? adjustments,
  bool received = false,
  String terms = orderTermsHtml,
  String templateTerms = orderTermsHtml,
  Map<String, dynamic>? intercompany,
}) {
  final decided = status == 'PENDING_APPROVAL' || status == 'APPROVED';
  return {
    ...orderRowJson(
      status: status,
      statusLabel: statusLabel,
      supplier: supplier,
    ),
    'po_creation_mode': mode,
    'requisition_detail': {
      'requisition_id': comparisonRequisitionId,
      'requisition_no': 'REQ-0042',
    },
    'source_rfq': withRfq ? rfqId : null,
    'source_rfq_no': withRfq ? 'PRJ-1-RFQ-261210-1' : null,
    'shop_bills': const <Object>[],
    'supplier': supplier == null ? null : acmeId,
    'purchaser_name': 'Rahim Uddin',
    'created_by_name': 'Rahim Uddin',
    'approved_by_name': status == 'APPROVED' ? 'Karim Mia' : '',
    'approved_at': status == 'APPROVED' ? '2026-12-19T10:00:00Z' : null,
    'last_updated_by_name': 'Rahim Uddin',
    'last_updated_at': '2026-12-18T09:45:00Z',
    'purchase_currency': 1,
    'purchase_currency_code': 'BDT',
    'exchange_currency': 1,
    'exchange_currency_code': 'BDT',
    'exchange_rate': '1.000',
    'default_value_added_tax_percentage': '5.000',
    'default_advance_income_tax_percentage': '2.000',
    'advance_recovery_percent': null,
    'value_added_tax_amount': '1295.000',
    'advance_income_tax_amount': '518.000',
    'discount_amount': '100.000',
    'lines_total': '26697.000',
    'subtotal_after_vat': '27345.000',
    'grand_total': '26897.000',
    'adjustments':
        adjustments ??
        [
          {
            'id': 'adj-1',
            'name': 'Freight',
            'direction': 'ADD',
            'amount': '200.000',
            'in_item_cost': true,
          },
        ],
    'delivery_address': 'Site Office, Dhaka',
    'delivery_contact_person': '101',
    'delivery_contact_person_name': 'Rahim Uddin',
    'delivery_contact_person_contact_no': '01711234567',
    'remarks': 'Deliver in the morning',
    'terms_and_conditions_id': 5,
    'terms_and_conditions_title': 'Standard supply terms',
    'terms_and_conditions_text': terms,
    'terms_and_conditions_template_text': templateTerms,
    'line_items': [
      orderLineJson(received: received ? '20.000' : '0.000'),
      orderLineJson(
        id: orderSandLineId,
        number: 2,
        name: 'Sand',
        quantity: '10.500',
        unitPrice: '100.000',
        vat: '52.500',
        ait: '21.000',
        discount: '0.000',
        total: '1081.500',
        taggedLine: 'line-2',
      ),
    ],
    'excluded_lines': excluded,
    // As the server splits it: the freight is shared over the lines by their
    // discounted value.
    'cost_allocation': {
      orderLineId: {
        'discount': '100.000',
        'taxable': '24900.000',
        'item_cost_adjustment': '947.000',
        'other_adjustment': '0.000',
        'item_cost': '25847.000',
        'unit_item_cost': '516.940000',
        'adjustments': [
          {
            'id': 'adj-1',
            'name': 'Freight',
            'direction': 'ADD',
            'in_item_cost': true,
            'amount': '947.000',
          },
        ],
      },
      orderSandLineId: {
        'discount': '0.000',
        'taxable': '1050.000',
        'item_cost_adjustment': '31.500',
        'other_adjustment': '0.000',
        'item_cost': '1081.500',
        'unit_item_cost': '103.000000',
        'adjustments': [
          {
            'id': 'adj-1',
            'name': 'Freight',
            'direction': 'ADD',
            'in_item_cost': true,
            'amount': '31.500',
          },
        ],
      },
    },
    'intercompany': ?intercompany,
    'can_submit': status == 'DRAFT' && supplier != null,
    'can_resubmit': status == 'REJECTED',
    'can_cancel': status == 'DRAFT' || status == 'PENDING_APPROVAL',
    'can_raise_for_rfq': status == 'PENDING_APPROVAL' && !withRfq,
    'signatory_details': decided
        ? {
            '1': [orderSignatoryJson()],
          }
        : <String, dynamic>{},
    'signatory_history': {'count': 0, 'results': const <Object>[]},
  };
}

/// The ERP's purchase order endpoints, over the comparative statements.
/// Two shops' bills, Cement bought on the first and Sand on the second, paid by
/// Salma Akter in cash.
Map<String, dynamic> employeePaidOrderJson({String status = 'DRAFT'}) {
  final base = orderRecordJson(status: status, supplier: null, mode: 'direct');
  final lines = [
    {
      ...orderLineJson(),
      'challan': 'sb-1',
      'challan_document_no': 'CH-114',
      'shop_name': 'Rahman Hardware',
      'advance_income_tax_percentage': '0.000',
      'advance_income_tax_amount': '0.000',
    },
    {
      ...orderLineJson(id: orderSandLineId, number: 2, name: 'Sand'),
      'challan': 'sb-2',
      'challan_document_no': 'MEMO-9',
      'shop_name': 'Karim Traders',
      'advance_income_tax_percentage': '0.000',
      'advance_income_tax_amount': '0.000',
    },
  ];
  return {
    ...base,
    ...orderRowJson(
      status: status,
      supplier: null,
      settlement: 'EMPLOYEE',
      employee: 'Salma Akter',
    ),
    'po_creation_mode': 'direct',
    'supplier': null,
    'settlement_mode': 'EMPLOYEE',
    'settlement_employee': '103',
    'settlement_employee_name': 'Salma Akter',
    'shop_bills': [
      {
        'id': 'sb-1',
        'supplier': 'shop-1',
        'shop_name': 'Rahman Hardware',
        'is_local_shop': true,
        'challan_no': '114',
        'invoice_no': '',
        'document_no': 'CH-114',
        'challan_date': '2026-12-17',
        'line_count': 1,
      },
      {
        'id': 'sb-2',
        'supplier': 'shop-2',
        'shop_name': 'Karim Traders',
        'is_local_shop': false,
        'challan_no': '',
        'invoice_no': 'MEMO-9',
        'document_no': 'MEMO-9',
        'challan_date': '2026-12-18',
        'line_count': 1,
      },
    ],
    'line_items': lines,
  };
}

/// The panels of the analytics tab, as the server answers them.
Map<String, dynamic> orderBudgetJson() => {
  'has_any_budget': true,
  'currency_code': 'BDT',
  'summary': {
    'planned_value': '24000.000',
    'actual_value': '26050.000',
    'variance': '2050.000',
    'variance_pct': '8.54',
    'budgeted_line_count': 1,
    'over_budget_line_count': 1,
    'unbudgeted_line_count': 1,
  },
  'lines': [
    {
      'line_id': orderLineId,
      'item_name': 'Cement',
      'order_uom': 'bag',
      'has_budget': true,
      'planned_rate': '450.000',
      'unit_price_base': '500.000',
      'variance': '50.000',
      'variance_pct': '11.11',
      'uom_mismatch': false,
      'budget_uom': 'bag',
    },
    {
      'line_id': orderSandLineId,
      'item_name': 'Sand',
      'order_uom': 'bag',
      'has_budget': false,
      'planned_rate': '0.000',
      'unit_price_base': '100.000',
      'variance': '0.000',
      'variance_pct': null,
      'uom_mismatch': false,
      'budget_uom': '',
    },
  ],
};

Map<String, dynamic> orderAccountingJson() => {
  'payment_progress': {
    'total_payable_base': '26897.000',
    'billed_amount': '20000.000',
    'settled_amount': '5000.000',
    'outstanding': '15000.000',
  },
  'grns': [
    {
      'grn_id': 'grn-1',
      'grn_no': 'GRN-0001',
      'status': 'POSTED',
      'grn_value_base': '12000.000',
      'journal_entry_id': 'je-1',
      'journal_doc_no': 'JV-0001',
      'journal_status': 'POSTED',
    },
  ],
  'vendor_bills': [
    {
      'bill_id': 'bill-1',
      'bill_no': 'VB-0001',
      'supplier_invoice_no': 'INV-77',
      'payment_status': 'PARTIAL',
      'total_payable_base': '20000.000',
      'settled_amount': '5000.000',
      'journal_entry_id': 'je-2',
      'journal_doc_no': 'JV-0002',
    },
  ],
};

Map<String, dynamic> orderConsumptionJson() => {
  'rows': [
    {
      'material_issue_id': 'mi-1',
      'issue_no': 'MI-0001',
      'issue_date': '2026-12-20',
      'status': 'POSTED',
      'warehouse_name': 'Main Store',
      'cost_center_name': 'Site A',
      'item_sku': 'SKU-1',
      'item_name': 'Cement',
      'grn_no': 'GRN-0001',
      'quantity': '10.000',
      'unit_cost': '516.940',
      'total_cost': '5169.400',
      'journal_entry': 'je-3',
      'journal_doc_no': 'JV-0003',
      'journal_entry_status': 'POSTED',
    },
  ],
  'totals': {'total_quantity': '10.000', 'total_value': '5169.400'},
};

Map<String, dynamic> orderMovementJson() => {
  'rows': [
    {
      'stock_transfer_id': 'st-1',
      'transfer_no': 'ST-0001',
      'transfer_date': '2026-12-21',
      'status': 'COMPLETED',
      'status_display': 'Completed',
      'source_warehouse_name': 'Main Store',
      'destination_warehouse_name': 'Site Store',
      'item_sku': 'SKU-2',
      'item_name': 'Sand',
      'grn_no': 'GRN-0001',
      'quantity': '4.000',
      'total_cost': '412.000',
      'is_reversed': false,
      'journal_entry': 'je-4',
      'journal_doc_no': 'JV-0004',
      'journal_entry_status': 'POSTED',
    },
  ],
  'totals': {'total_quantity': '4.000', 'total_value': '412.000'},
};

Map<String, dynamic> orderSettlementJson() => {
  'settlement_employee': {'employee_full_name': 'Salma Akter'},
  'grand_total': '26897.000',
  'employee_balance': {
    'amount_to_settle': '26897.000',
    'company_owes_employee': true,
    'employee_holds_advance': false,
    'total_debit': '0.000',
    'total_credit': '26897.000',
  },
  'shop_bills': [
    {
      'shop': 'Rahman Hardware',
      'is_local_shop': true,
      'challan_no': '114',
      'invoice_no': '',
      'challan_date': '2026-12-17',
      'line_count': 1,
      'ordered_total': '25647.000',
      'value_added_tax_amount': '1245.000',
      'received_total': '0.000',
      'fully_received': false,
    },
  ],
  'vouchers': [
    {
      'grn_no': 'GRN-0001',
      'grn_status': 'POSTED',
      'voucher_date': '2026-12-20',
      'journal_entry_id': 'je-5',
      'voucher_no': 'JV-0005',
      'voucher_status': 'POSTED',
    },
  ],
  'payments': [
    {
      'payment_no': 'PAY-0001',
      'payment_date': '2026-12-22',
      'payment_method': 'Cash',
      'status': 'PAID',
      'amount': '10000.000',
    },
  ],
};

Map<String, dynamic> orderPriceHistoryJson() => {
  'summary': {
    'best_price_base': '450.000',
    'avg_price_base': '480.000',
    'worst_price_base': '520.000',
    'purchase_count': 3,
    'supplier_count': 2,
  },
  'by_supplier': [
    {'supplier_name': 'Acme Traders', 'last_price_base': '450.000'},
    {'supplier_name': 'Zenith Supply', 'last_price_base': '520.000'},
  ],
  'points': [
    {
      'po_id': 'po-old-1',
      'po_no': 'PO-0001',
      'supplier_name': 'Zenith Supply',
      'purchased_at': '2026-10-01',
      'quantity': '10.000',
      'uom': 'bag',
      'currency_code': 'BDT',
      'unit_price': '520.000',
      'unit_price_base': '520.000',
    },
    {
      'po_id': 'po-old-2',
      'po_no': 'PO-0002',
      'supplier_name': 'Acme Traders',
      'purchased_at': '2026-11-15',
      'quantity': '20.000',
      'uom': 'bag',
      'currency_code': 'BDT',
      'unit_price': '470.000',
      'unit_price_base': '470.000',
    },
    {
      'po_id': 'po-old-3',
      'po_no': 'PO-0003',
      'supplier_name': 'Acme Traders',
      'purchased_at': '2026-12-01',
      'quantity': '5.000',
      'uom': 'bag',
      'currency_code': 'BDT',
      'unit_price': '450.000',
      'unit_price_base': '450.000',
    },
  ],
};

class FakePurchaseOrderApi extends FakeComparisonApi {
  FakePurchaseOrderApi({super.legacy});

  List<Map<String, dynamic>> orders = [
    orderRowJson(),
    orderRowJson(
      id: 'po-2',
      number: 'PO-0008',
      status: 'APPROVED',
      statusLabel: 'Approved',
    ),
    orderRowJson(
      id: 'po-3',
      number: 'PO-0009',
      supplier: null,
      settlement: 'EMPLOYEE',
      employee: 'Salma Akter',
    ),
  ];

  Map<String, dynamic> order = orderRecordJson();

  /// What the analytics panels are told; a value in [failures] makes one fail.
  Map<String, dynamic> budget = orderBudgetJson();
  Map<String, dynamic> accounting = orderAccountingJson();
  Map<String, dynamic> consumption = orderConsumptionJson();
  Map<String, dynamic> movement = orderMovementJson();
  Map<String, dynamic> settlement = orderSettlementJson();
  Map<String, dynamic> priceHistory = orderPriceHistoryJson();

  /// What the requisition or raise being ordered from offers.
  List<Map<String, dynamic>> sourceLines = [
    orderSourceLineJson(
      id: 'line-1',
      item: 1,
      name: 'Cement',
      quantity: '50.000',
      ordered: '0.000',
    ),
    orderSourceLineJson(
      id: 'line-2',
      item: 2,
      name: 'Sand',
      quantity: '10.500',
      ordered: '0.000',
    ),
  ];

  Map<String, dynamic> statusLog = {
    'po_no': 'PO-0007',
    'current_status': 'Draft',
    'history': const <Object>[],
    'transaction_log': [
      {
        'transaction_type_display': 'Created',
        'description': 'Purchase order created',
        'performed_by_name': 'Rahim Uddin',
        'performed_at': '2026-12-18T09:30:00Z',
        'ip_address': '10.0.0.1',
      },
    ],
  };

  Map<String, dynamic> _paged(List<Map<String, dynamic>> rows) => {
    'count': rows.length,
    'next': null,
    'results': rows,
  };

  @override
  dynamic answer(String endpoint, Map<String, dynamic> query) {
    if (endpoint == ApiEndpoints.purchaseOrderUtils) {
      if (query['requisition_lines'] == 'true') {
        return {'requisition_lines': sourceLines};
      }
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
          'purchase_order_status': {
            'DRAFT': 'Draft',
            'PENDING_APPROVAL': 'Pending Approval',
            'APPROVED': 'Approved',
            'REJECTED': 'Rejected',
            'CANCELLED': 'Cancelled',
          },
          'po_creation_type': {
            'direct': 'Direct Purchase',
            'from_requisition': 'From Requisition',
            'from_raised_po': 'From Raised Requisition',
          },
        },
        if (query['suppliers'] == 'true')
          'suppliers': _paged(const [
            {'id': acmeId, 'supplier_name': 'Acme Traders'},
            {'id': zenithId, 'supplier_name': 'Zenith Supply'},
          ]),
        if (query['rfq'] == 'true')
          'rfq': _paged(const [
            {'id': rfqId, 'rfq_no': 'PRJ-1-RFQ-261210-1'},
          ]),
        if (query['raised_for_po'] == 'true')
          'raised_for_po': _paged(const [
            {
              'id': raisedRequisitionId,
              'raised_no': 'RFP-0001',
              'requisition_no': 'REQ-0042',
            },
          ]),
        if (query['requisitions'] == 'true')
          'requisitions': _paged(const [
            {'id': comparisonRequisitionId, 'requisition_no': 'REQ-0042'},
          ]),
        if (query['currencies'] == 'true')
          'currencies': _paged(const [
            {'id': 1, 'code': 'BDT', 'name': 'Taka'},
            {'id': 2, 'code': 'USD', 'name': 'US Dollar'},
          ]),
        if (query['employees'] == 'true')
          'employees': _paged(const [
            {'employee_id': '101', 'employee_full_name': 'Rahim Uddin'},
            {'employee_id': '103', 'employee_full_name': 'Salma Akter'},
          ]),
        if (query['terms_and_conditions'] == 'true')
          'terms_and_conditions': _paged(const [
            {
              'id': 5,
              'title': 'Standard supply terms',
              'terms_and_conditions': orderTermsHtml,
            },
            {
              'id': 6,
              'title': 'Import terms',
              'terms_and_conditions': '<p>LC at sight.</p>',
            },
          ]),
        if (query['items'] == 'true')
          'items': _paged(const [
            {'id': 'item-1', 'name': 'Cement', 'sku': 'SKU-1'},
            {'id': 'item-2', 'name': 'Sand', 'sku': 'SKU-2'},
          ]),
        if (query['uom'] == 'true')
          'uom': _paged(const [
            {'id': 'uom-1', 'name': 'Bag', 'symbol': 'bag'},
            {'id': 'uom-2', 'name': 'Tonne', 'symbol': 't'},
          ]),
      };
    }
    if (endpoint == ApiEndpoints.purchaseOrderList) {
      return {
        'count': orders.length,
        'total_pages': 1,
        'current_page': 1,
        'next': null,
        'results': orders,
      };
    }
    if (endpoint == ApiEndpoints.purchaseOrderDetails(orderId)) {
      return {'data': order};
    }
    if (endpoint == ApiEndpoints.purchaseOrderStatusHistory(orderId)) {
      return statusLog;
    }
    if (endpoint == ApiEndpoints.purchaseOrderBudgetComparison(orderId)) {
      return {'data': budget};
    }
    if (endpoint == ApiEndpoints.purchaseOrderAccountingSummary(orderId)) {
      return {'data': accounting};
    }
    if (endpoint == ApiEndpoints.purchaseOrderMaterialIssues(orderId)) {
      return {'data': consumption};
    }
    if (endpoint == ApiEndpoints.purchaseOrderStockTransfers(orderId)) {
      return {'data': movement};
    }
    if (endpoint == ApiEndpoints.purchaseOrderEmployeeSettlement(orderId)) {
      return {'data': settlement};
    }
    if (endpoint == ApiEndpoints.purchaseOrderItemPriceHistory) {
      return {'data': priceHistory};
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
      endpoint == ApiEndpoints.vendorQuickCreateLocalShop
      ? {'id': 'shop-9', 'vendor_name': 'Nur Cement Depot', 'reused': false}
      : endpoint == ApiEndpoints.purchaseOrderCreate
      ? {
          'message': 'Purchase Order PO-0010 created.',
          'data': {'id': orderId, 'po_no': 'PO-0010'},
        }
      : super.written(method, endpoint);
}
