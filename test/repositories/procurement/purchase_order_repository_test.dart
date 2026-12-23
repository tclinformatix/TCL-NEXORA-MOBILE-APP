import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/common/erp_utils_models.dart';
import 'package:nexora/models/procurementManagement/purchase_order_analytics_models.dart';
import 'package:nexora/models/procurementManagement/purchase_order_models.dart';
import 'package:nexora/repositories/procurementManagementRepositories/purchase_order_repository.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/utils/api_endpoints.dart';

import '../../helpers/comparative_statement_fixtures.dart'
    show comparisonRequisitionId;
import '../../helpers/purchase_order_fixtures.dart';
import '../../helpers/repository_harness.dart';
import '../../helpers/rfq_fixtures.dart';

const _erp = BackendSource.erp;
const _done = {'message': 'Done'};

/// A request to the ERP's purchase order endpoints.
ApiCase<PurchaseOrderRepository> _case(
  String name,
  Future<Object?> Function(PurchaseOrderRepository repo) call,
  String method,
  String path, {
  Map<String, Object?>? query,
  Object? body,
  Object? ok = const <String, dynamic>{},
  void Function(Object? result)? expect,
}) => ApiCase<PurchaseOrderRepository>(
  name,
  call,
  method: method,
  path: path,
  query: query,
  body: body,
  backend: _erp,
  ok: ok,
  expect: expect,
);

const _line = PoLineInput(
  itemId: 'item-1',
  unitId: 'uom-1',
  quantity: 12.5,
  unitPrice: 80,
  description: 'Grade 43',
  vatPercentage: 5,
  aitPercentage: 2,
  discount: 10,
  taggedRequisitionLineId: '31',
);

const _lineSent = {
  'item_id': 'item-1',
  'order_unit_id': 'uom-1',
  'ordered_quantity': '12.500',
  'unit_price': '80.000',
  'description': 'Grade 43',
  'value_added_tax_percentage': '5.000',
  'advance_income_tax_percentage': '2.000',
  'discount_amount': '10.000',
  // The server holds the requisition line's id as a number.
  'tagged_requisition_line_id': 31,
};

const _freight = PoAdjustment(name: ' Freight ', amount: 200);

const _adjustmentSent = {
  'name': 'Freight',
  'direction': 'ADD',
  'amount': '200.000',
  'in_item_cost': true,
};

PurchaseOrderDraft _draft(String mode, {String? sourceId}) =>
    PurchaseOrderDraft(
      companyId: 'C1',
      mode: mode,
      sourceId: sourceId,
      supplierId: acmeId,
      purchaseCurrencyId: '1',
      exchangeCurrencyId: '2',
      exchangeRate: 110.5,
      defaultVatPercentage: 15,
      defaultAitPercentage: 5,
      adjustments: const [_freight],
      expectedDeliveryDate: '2099-12-30',
      deliveryAddress: 'Site Office',
      deliveryContactPersonId: '101',
      deliveryContactNo: '01711',
      termsId: '5',
      termsText: '<p>Net 30</p>',
      remarks: 'Urgent',
      advanceRecoveryPercent: 40,
      lines: const [_line],
    );

PurchaseOrderDraft _cashDraft() => const PurchaseOrderDraft(
  companyId: 'C1',
  mode: 'direct',
  // A supplier left over from before is not sent for a cash purchase.
  supplierId: acmeId,
  purchaseCurrencyId: '1',
  exchangeCurrencyId: '1',
  exchangeRate: 1,
  defaultVatPercentage: 15,
  defaultAitPercentage: 0,
  expectedDeliveryDate: '2099-12-30',
  deliveryAddress: 'Site Office',
  termsId: '5',
  termsText: '<p>Net 30</p>',
  settlementMode: PurchaseOrderSettlement.employee,
  settlementEmployeeId: '103',
  shopBills: [
    PoShopBillInput(
      ref: 'bill-a',
      shopId: 'shop-1',
      challanNo: ' 114 ',
      challanDate: '2026-12-17',
    ),
    PoShopBillInput(ref: 'bill-b', shopId: 'shop-2', invoiceNo: 'MEMO-9'),
  ],
  lines: [
    PoLineInput(
      itemId: 'item-1',
      unitId: 'uom-1',
      quantity: 2,
      unitPrice: 100,
      vatPercentage: 15,
      aitPercentage: 0,
      shopBillRef: 'bill-a',
    ),
  ],
);

void main() {
  group('PurchaseOrderRepository', () {
    testRepository<
      PurchaseOrderRepository
    >((api) => PurchaseOrderRepository(apiService: api), [
      _case(
        'fetchOrders',
        (r) => r.fetchOrders(
          companyId: 'C1',
          filters: {'status': 'DRAFT', 'supplier': 'S1'},
          search: 'PO-7',
          page: 2,
          pageSize: 10,
        ),
        'GET',
        ApiEndpoints.purchaseOrderList,
        query: {
          'company_id': 'C1',
          'status': 'DRAFT',
          'supplier': 'S1',
          'search': 'PO-7',
          'page': 2,
          'page_size': 10,
        },
        ok: {
          'count': 2,
          'total_pages': 1,
          'current_page': 1,
          'results': [
            orderRowJson(),
            orderRowJson(
              id: 'po-3',
              number: 'PO-0009',
              supplier: null,
              settlement: 'EMPLOYEE',
              employee: 'Salma Akter',
            ),
          ],
        },
        expect: (page) {
          final rows = (page as ErpPage<PurchaseOrderRow>).results;
          expect(rows.first.poNo, 'PO-0007');
          expect(rows.first.supplierName, 'Acme Traders');
          expect(rows.first.lineCount, 2);
          expect(rows.first.grandTotal, 26697);
          expect(rows.first.currencyCode, 'BDT');
          expect(rows.first.isEmployeeSettled, isFalse);
          expect(rows.last.isEmployeeSettled, isTrue);
          expect(rows.last.settlementEmployeeName, 'Salma Akter');
        },
      ),
      _case(
        'fetchRecord',
        (r) => r.fetchRecord(orderId),
        'GET',
        ApiEndpoints.purchaseOrderDetails(orderId),
        ok: {
          'data': orderRecordJson(excluded: [orderSourceLineJson()]),
        },
        expect: (record) {
          final result = record as PurchaseOrderRecord;
          expect(result.poNo, 'PO-0007');
          expect(result.isDraft, isTrue);
          expect(result.isEditable, isTrue);
          expect(result.linesEditable, isTrue);
          expect(result.isDirect, isFalse);
          expect(result.needsSupplier, isFalse);
          expect(result.hasFulfilment, isFalse);
          expect(result.supplierName, 'Acme Traders');
          expect(result.requisition?.requisitionNo, 'REQ-0042');
          expect(result.rfqNo, 'PRJ-1-RFQ-261210-1');
          expect(result.grandTotal, 26897);
          expect(result.adjustments.single.name, 'Freight');
          expect(result.adjustmentsAdded, 200);
          expect(result.adjustmentsDeducted, 0);
          expect(result.lines.map((l) => l.itemName), ['Cement', 'Sand']);
          expect(result.lines.first.isFromSource, isTrue);
          expect(result.lines.first.unit, 'bag');
          expect(result.excludedLines.single.itemName, 'Gravel');
          expect(result.excludedLines.single.suggestedQuantity, 15);
          expect(result.stockCostTotal, 26928.5);
          expect(result.termsModified, isFalse);
          expect(result.canSubmit, isTrue);
          expect(result.canResubmit, isFalse);
          expect(result.canCancel, isTrue);
          expect(result.canRaiseRfq, isFalse);
        },
      ),
      _case(
        'fetchRecord of an answer without data',
        (r) => r.fetchRecord(orderId),
        'GET',
        ApiEndpoints.purchaseOrderDetails(orderId),
        ok: orderRecordJson(status: 'PENDING_APPROVAL', supplier: null),
        expect: (record) {
          final result = record as PurchaseOrderRecord;
          expect(result.needsSupplier, isTrue);
          expect(result.isEditable, isFalse);
          expect(result.linesEditable, isFalse);
          expect(result.signatoryDetails, isNotEmpty);
        },
      ),
      _case(
        'fetchSourceLines of a requisition',
        (r) => r.fetchSourceLines(
          companyId: 'C1',
          mode: PurchaseOrderMode.fromRequisition,
          sourceId: comparisonRequisitionId,
        ),
        'GET',
        ApiEndpoints.purchaseOrderUtils,
        query: {
          'company_id': 'C1',
          'requisition_lines': 'true',
          'po_creation_type': 'from_requisition',
          'requisition_pk': comparisonRequisitionId,
        },
        ok: {
          'requisition_lines': [orderSourceLineJson()],
        },
        expect: (lines) {
          final result = lines as List<PoSourceLine>;
          expect(result.single.id, 'line-3');
          expect(result.single.itemName, 'Gravel');
          expect(result.single.unit, 'bag');
          expect(result.single.unitPrice, 80);
        },
      ),
      _case(
        'fetchSourceLines of a raise',
        (r) => r.fetchSourceLines(
          companyId: 'C1',
          mode: PurchaseOrderMode.fromRaisedOrder,
          sourceId: '7',
        ),
        'GET',
        ApiEndpoints.purchaseOrderUtils,
        query: {
          'company_id': 'C1',
          'requisition_lines': 'true',
          'po_creation_type': 'from_raised_po',
          'raised_for_po_id': '7',
        },
        ok: {
          'requisition_lines': [
            {...orderSourceLineJson(), 'remaining_po_quantity': '4.000'},
          ],
        },
        expect: (lines) =>
            expect((lines as List<PoSourceLine>).single.suggestedQuantity, 4),
      ),
      _case(
        'create from a raise',
        (r) => r.create(_draft('from_raised_po', sourceId: '7')),
        'POST',
        ApiEndpoints.purchaseOrderCreate,
        body: {
          'company_id': 'C1',
          'po_creation_type': 'from_raised_po',
          // A raise's id is a number.
          'raised_for_po_id': 7,
          'requisition_id': null,
          'requisition_pk': null,
          'supplier_id': acmeId,
          'settlement_mode': 'SUPPLIER',
          'purchase_currency_id': 1,
          'exchange_currency_id': 2,
          'exchange_rate': '110.500',
          'default_value_added_tax_percentage': '15.000',
          'default_advance_income_tax_percentage': '5.000',
          'adjustments': [_adjustmentSent],
          'expected_delivery_date': '2099-12-30',
          'delivery_address': 'Site Office',
          'delivery_contact_person': '101',
          'delivery_contact_person_contact_no': '01711',
          'terms_and_conditions_id': 5,
          'terms_and_conditions_text': '<p>Net 30</p>',
          'remarks': 'Urgent',
          'advance_recovery_percent': '40.000',
          'line_items': [_lineSent],
        },
        ok: {
          'message': 'Created.',
          'data': {'id': orderId, 'po_no': 'PO-0010'},
        },
        expect: (created) {
          final result = created as PurchaseOrderCreated;
          expect(result.id, orderId);
          expect(result.poNo, 'PO-0010');
        },
      ),
      _case(
        'create from a requisition',
        (r) => r.create(
          _draft('from_requisition', sourceId: comparisonRequisitionId),
        ),
        'POST',
        ApiEndpoints.purchaseOrderCreate,
        body: {
          'company_id': 'C1',
          'po_creation_type': 'from_requisition',
          'raised_for_po_id': null,
          'requisition_id': comparisonRequisitionId,
          'requisition_pk': comparisonRequisitionId,
          'supplier_id': acmeId,
          'settlement_mode': 'SUPPLIER',
          'purchase_currency_id': 1,
          'exchange_currency_id': 2,
          'exchange_rate': '110.500',
          'default_value_added_tax_percentage': '15.000',
          'default_advance_income_tax_percentage': '5.000',
          'adjustments': [_adjustmentSent],
          'expected_delivery_date': '2099-12-30',
          'delivery_address': 'Site Office',
          'delivery_contact_person': '101',
          'delivery_contact_person_contact_no': '01711',
          'terms_and_conditions_id': 5,
          'terms_and_conditions_text': '<p>Net 30</p>',
          'remarks': 'Urgent',
          'advance_recovery_percent': '40.000',
          'line_items': [_lineSent],
        },
        // An answer without `data` holds the order itself.
        ok: {'id': orderId, 'po_no': 'PO-0011'},
        expect: (created) {
          final result = created as PurchaseOrderCreated;
          expect(result.id, orderId);
          expect(result.poNo, 'PO-0011');
        },
      ),
      _case(
        'create a cash purchase',
        (r) => r.create(_cashDraft()),
        'POST',
        ApiEndpoints.purchaseOrderCreate,
        body: {
          'company_id': 'C1',
          'po_creation_type': 'direct',
          'supplier_id': null,
          'settlement_mode': 'EMPLOYEE',
          'settlement_employee_id': '103',
          'shop_bills': [
            {
              'ref': 'bill-a',
              'supplier_id': 'shop-1',
              'challan_no': '114',
              'invoice_no': null,
              'challan_date': '2026-12-17',
            },
            {
              'ref': 'bill-b',
              'supplier_id': 'shop-2',
              'challan_no': null,
              'invoice_no': 'MEMO-9',
              'challan_date': null,
            },
          ],
          'line_items': [
            {
              'item_id': 'item-1',
              'order_unit_id': 'uom-1',
              'ordered_quantity': '2.000',
              'unit_price': '100.000',
              'description': null,
              'value_added_tax_percentage': '15.000',
              'advance_income_tax_percentage': '0.000',
              'discount_amount': '0.000',
              'shop_bill_ref': 'bill-a',
            },
          ],
        },
        ok: {
          'data': {'id': orderId, 'po_no': 'PO-0010'},
        },
      ),
      _case(
        'update an order an employee paid for',
        (r) => r.update(
          orderId,
          const PurchaseOrderHeaderInput(
            settlementEmployeeId: '103',
            termsId: '5',
            termsText: '<p>Net 30</p>',
            expectedDeliveryDate: '2099-12-30',
            exchangeRate: 1,
            purchaseCurrencyId: '1',
            exchangeCurrencyId: '1',
            defaultVatPercentage: 0,
            defaultAitPercentage: 0,
          ),
        ),
        'PATCH',
        ApiEndpoints.purchaseOrderUpdate(orderId),
        body: {'supplier_id': null, 'settlement_employee_id': '103'},
        ok: _done,
      ),
      _case(
        'fetchBudgetComparison',
        (r) => r.fetchBudgetComparison(orderId),
        'GET',
        ApiEndpoints.purchaseOrderBudgetComparison(orderId),
        ok: {'data': orderBudgetJson()},
        expect: (budget) {
          expect((budget as PoBudgetComparison).summary.variance, 2050);
        },
      ),
      _case(
        'fetchBudgetComparison of an answer without data',
        (r) => r.fetchBudgetComparison(orderId),
        'GET',
        ApiEndpoints.purchaseOrderBudgetComparison(orderId),
        ok: orderBudgetJson(),
        expect: (budget) {
          expect((budget as PoBudgetComparison).hasAnyBudget, isTrue);
        },
      ),
      _case(
        'fetchAccountingSummary',
        (r) => r.fetchAccountingSummary(orderId),
        'GET',
        ApiEndpoints.purchaseOrderAccountingSummary(orderId),
        ok: {'data': orderAccountingJson()},
        expect: (summary) {
          expect(
            (summary as PoAccountingSummary).bills.single.billNo,
            'VB-0001',
          );
        },
      ),
      _case(
        'fetchEmployeeSettlement',
        (r) => r.fetchEmployeeSettlement(orderId),
        'GET',
        ApiEndpoints.purchaseOrderEmployeeSettlement(orderId),
        ok: {'data': orderSettlementJson()},
        expect: (settlement) {
          expect(
            (settlement as PoEmployeeSettlement).employeeName,
            'Salma Akter',
          );
        },
      ),
      _case(
        'fetchConsumption',
        (r) => r.fetchConsumption(orderId),
        'GET',
        ApiEndpoints.purchaseOrderMaterialIssues(orderId),
        ok: {'data': orderConsumptionJson()},
        expect: (consumption) {
          expect((consumption as PoConsumption).rows.single.issueNo, 'MI-0001');
        },
      ),
      _case(
        'fetchMovement',
        (r) => r.fetchMovement(orderId),
        'GET',
        ApiEndpoints.purchaseOrderStockTransfers(orderId),
        ok: {'data': orderMovementJson()},
        expect: (movement) {
          expect((movement as PoMovement).rows.single.transferNo, 'ST-0001');
        },
      ),
      _case(
        'fetchItemPriceHistory',
        (r) => r.fetchItemPriceHistory('item-1', excludeOrderId: orderId),
        'GET',
        ApiEndpoints.purchaseOrderItemPriceHistory,
        query: {'item_id': 'item-1', 'exclude_po_id': orderId, 'limit': 20},
        ok: {'data': orderPriceHistoryJson()},
        expect: (history) {
          expect((history as PoPriceHistory).best, 450);
        },
      ),
      _case(
        'fetchItemPriceHistory leaves out no order unless asked',
        (r) => r.fetchItemPriceHistory('item-1'),
        'GET',
        ApiEndpoints.purchaseOrderItemPriceHistory,
        query: {'item_id': 'item-1', 'limit': 20},
        ok: {'data': orderPriceHistoryJson()},
      ),
      _case(
        'createLocalShop',
        (r) => r.createLocalShop(
          name: 'Nur Cement Depot',
          phone: '01711',
          address: 'Mirpur',
        ),
        'POST',
        ApiEndpoints.vendorQuickCreateLocalShop,
        body: {
          'vendor_name': 'Nur Cement Depot',
          'contact_no': '01711',
          'address': 'Mirpur',
        },
        ok: {
          'id': 'shop-9',
          'vendor_name': 'Nur Cement Depot',
          'reused': false,
        },
        expect: (shop) {
          final created = shop as PoShopCreated;
          expect(created.id, 'shop-9');
          expect(created.name, 'Nur Cement Depot');
          expect(created.reused, isFalse);
        },
      ),
      _case(
        'createLocalShop leaves out what was not given and names a shop found',
        (r) => r.createLocalShop(name: 'Nur Cement Depot'),
        'POST',
        ApiEndpoints.vendorQuickCreateLocalShop,
        body: {
          'vendor_name': 'Nur Cement Depot',
          'contact_no': null,
          'address': null,
        },
        ok: {'id': 'shop-9', 'reused': true},
        expect: (shop) {
          final found = shop as PoShopCreated;
          expect(found.name, 'Nur Cement Depot');
          expect(found.reused, isTrue);
        },
      ),
      _case(
        'update',
        (r) => r.update(
          orderId,
          const PurchaseOrderHeaderInput(
            supplierId: acmeId,
            termsId: '5',
            termsText: '<p>Net 30</p>',
            expectedDeliveryDate: '2099-12-30',
            deliveryAddress: 'Depot',
            deliveryContactPersonId: '101',
            deliveryContactNo: '01711',
            remarks: 'Urgent',
            advanceRecoveryPercent: 25,
            exchangeRate: 1,
            purchaseCurrencyId: '1',
            exchangeCurrencyId: '1',
            defaultVatPercentage: 7.5,
            defaultAitPercentage: 0,
            adjustments: [_freight],
          ),
        ),
        'PATCH',
        ApiEndpoints.purchaseOrderUpdate(orderId),
        body: {
          'supplier_id': acmeId,
          'terms_and_conditions_id': 5,
          'terms_and_conditions_text': '<p>Net 30</p>',
          'expected_delivery_date': '2099-12-30',
          'delivery_address': 'Depot',
          'delivery_contact_person': '101',
          'delivery_contact_person_contact_no': '01711',
          'remarks': 'Urgent',
          'advance_recovery_percent': '25.000',
          'exchange_rate': '1.000',
          'purchase_currency_id': 1,
          'exchange_currency_id': 1,
          'adjustments': [_adjustmentSent],
          'default_value_added_tax_percentage': '7.500',
          'default_advance_income_tax_percentage': '0.000',
        },
        ok: _done,
      ),
      _case(
        'update leaves out what is empty',
        (r) => r.update(
          orderId,
          const PurchaseOrderHeaderInput(
            termsId: '',
            termsText: 'Net 30',
            expectedDeliveryDate: '2099-12-30',
            exchangeRate: 1,
            purchaseCurrencyId: '1',
            exchangeCurrencyId: '1',
            defaultVatPercentage: 0,
            defaultAitPercentage: 0,
          ),
        ),
        'PATCH',
        ApiEndpoints.purchaseOrderUpdate(orderId),
        body: {
          'supplier_id': null,
          'terms_and_conditions_id': null,
          'terms_and_conditions_text': 'Net 30',
          'expected_delivery_date': '2099-12-30',
          'delivery_address': null,
          'delivery_contact_person': null,
          'delivery_contact_person_contact_no': null,
          'remarks': null,
          'advance_recovery_percent': null,
          'exchange_rate': '1.000',
          'purchase_currency_id': 1,
          'exchange_currency_id': 1,
          'adjustments': const <Object>[],
          'default_value_added_tax_percentage': '0.000',
          'default_advance_income_tax_percentage': '0.000',
        },
        ok: _done,
      ),
      _case(
        'submit',
        (r) => r.submit(orderId),
        'POST',
        ApiEndpoints.purchaseOrderSubmit(orderId),
        body: const <String, dynamic>{},
        ok: _done,
      ),
      _case(
        'cancel',
        (r) => r.cancel(orderId),
        'POST',
        ApiEndpoints.purchaseOrderCancel(orderId),
        body: const <String, dynamic>{},
        ok: _done,
      ),
      _case(
        'assignSupplier',
        (r) => r.assignSupplier(orderId, zenithId),
        'POST',
        ApiEndpoints.purchaseOrderAssignSupplier(orderId),
        body: {'supplier_id': zenithId},
        ok: _done,
      ),
      _case(
        'fetchStatusLog',
        (r) => r.fetchStatusLog(orderId),
        'GET',
        ApiEndpoints.purchaseOrderStatusHistory(orderId),
        ok: FakePurchaseOrderApi().statusLog,
        expect: (log) {
          final result = log as PoStatusLog;
          expect(result.poNo, 'PO-0007');
          expect(result.currentStatus, 'Draft');
          expect(result.entries.single.transaction, 'Created');
          expect(result.entries.single.performedBy, 'Rahim Uddin');
        },
      ),
      _case(
        'createLine',
        (r) => r.createLine(orderId, _line),
        'POST',
        ApiEndpoints.purchaseOrderLineCreate,
        body: {
          'purchase_order_id': orderId,
          ..._lineSent,
          'discount': '10.000',
        },
        ok: _done,
      ),
      _case(
        'createLines',
        (r) => r.createLines(orderId, [_line]),
        'POST',
        ApiEndpoints.purchaseOrderLineBulkCreate,
        body: {
          'purchase_order_id': orderId,
          'line_items': [_lineSent],
        },
        ok: _done,
      ),
      _case(
        'updateLine',
        (r) => r.updateLine(orderId, orderLineId, _line),
        'PATCH',
        ApiEndpoints.purchaseOrderLineUpdate(orderLineId),
        body: {
          'purchase_order_id': orderId,
          ..._lineSent,
          'discount': '10.000',
        },
        ok: _done,
      ),
      _case(
        'updateLine of a cash purchase names the bill it was bought on',
        (r) => r.updateLine(
          orderId,
          orderLineId,
          const PoLineInput(
            itemId: 'item-1',
            unitId: 'uom-1',
            quantity: 2,
            unitPrice: 100,
            vatPercentage: 15,
            aitPercentage: 0,
            challanId: 'sb-2',
          ),
        ),
        'PATCH',
        ApiEndpoints.purchaseOrderLineUpdate(orderLineId),
        body: {
          'purchase_order_id': orderId,
          'challan_id': 'sb-2',
          'advance_income_tax_percentage': '0.000',
        },
        ok: _done,
      ),
      _case(
        'updateLineRates sends only the rate asked for',
        (r) => r.updateLineRates(orderLineId, vatPercentage: 7),
        'PATCH',
        ApiEndpoints.purchaseOrderLineUpdate(orderLineId),
        body: {'value_added_tax_percentage': '7.000'},
        ok: _done,
      ),
      _case(
        'updateLineRates sends both',
        (r) =>
            r.updateLineRates(orderLineId, vatPercentage: 7, aitPercentage: 3),
        'PATCH',
        ApiEndpoints.purchaseOrderLineUpdate(orderLineId),
        body: {
          'value_added_tax_percentage': '7.000',
          'advance_income_tax_percentage': '3.000',
        },
        ok: _done,
      ),
      _case(
        'deleteLine',
        (r) => r.deleteLine(orderLineId),
        'DELETE',
        ApiEndpoints.purchaseOrderLineDelete(orderLineId),
        ok: _done,
      ),
      _case(
        'fetchStatic',
        (r) => r.fetchStatic(ApiEndpoints.purchaseOrderUtils),
        'GET',
        ApiEndpoints.purchaseOrderUtils,
        query: {'static': 'true'},
        ok: {
          'companies': [
            {'id': 'C1', 'reference_id': 7, 'company_name': 'Tanvir Ltd'},
          ],
          'purchase_order_status': {'DRAFT': 'Draft', 'APPROVED': 'Approved'},
          'po_creation_type': {'direct': 'Direct Purchase'},
        },
        expect: (choices) {
          final result = choices as ErpStatic;
          expect(result.statuses.keys, ['DRAFT', 'APPROVED']);
          expect(result.choice('po_creation_type').keys, ['direct']);
        },
      ),
      _case(
        'fetchUtilsPage searches items by their own parameter',
        (r) => r.fetchUtilsPage<ErpOption>(
          endpoint: ApiEndpoints.purchaseOrderUtils,
          key: 'items',
          companyId: 'C1',
          parse: (json) =>
              ErpOption(id: '${json['id']}', label: '${json['name']}'),
          searchText: (option) => option.label,
          search: 'cem',
          searchParam: 'item_search',
        ),
        'GET',
        ApiEndpoints.purchaseOrderUtils,
        query: {'company_id': 'C1', 'items': 'true', 'item_search': 'cem'},
        ok: {
          'items': {
            'count': 1,
            'next': null,
            'results': [
              {'id': 'item-1', 'name': 'Cement'},
            ],
          },
        },
        expect: (page) => expect((page as dynamic).results, hasLength(1)),
      ),
      for (final (name, path) in [
        ('one order', ApiEndpoints.purchaseOrderHistoryById(orderId)),
        ('every order', ApiEndpoints.purchaseOrderHistory),
        ('one line', ApiEndpoints.purchaseOrderLineHistoryById(orderLineId)),
        ('every line', ApiEndpoints.purchaseOrderLineHistory),
      ])
        _case(
          'fetchHistory of $name',
          (r) => r.fetchHistory(path),
          'GET',
          path,
          ok: historyOk,
        ),
    ]);

    test('exportPdfUrl and exportExcelUrl name the order to export', () {
      final repository = PurchaseOrderRepository(
        apiService: FakePurchaseOrderApi(),
      );

      expect(
        repository.exportPdfUrl(orderId),
        'https://erp.test${ApiEndpoints.purchaseOrderExportPdf}'
        '?purchase_order_id=$orderId',
      );
      expect(
        repository.exportExcelUrl(orderId),
        'https://erp.test${ApiEndpoints.purchaseOrderExportExcel}'
        '?purchase_order_id=$orderId',
      );
    });
  });
}
