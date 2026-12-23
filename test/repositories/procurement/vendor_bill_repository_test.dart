import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/common/erp_utils_models.dart';
import 'package:nexora/models/procurementManagement/vendor_bill_models.dart';
import 'package:nexora/repositories/procurementManagementRepositories/vendor_bill_repository.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/utils/api_endpoints.dart';

import '../../helpers/repository_harness.dart';
import '../../helpers/requisition_report_fixtures.dart' show ownCompanyId;
import '../../helpers/vendor_bill_fixtures.dart';

const _erp = BackendSource.erp;

const _draft = VendorBillDraft(
  supplierId: '31',
  purchaseOrderId: 'po41',
  billType: 'GOODS',
  invoiceNo: ' INV-77 ',
  invoiceDate: '2026-12-10',
  invoiceReceivedDate: '2026-12-11',
  exchangeRate: 1.5,
  otherCharges: 12,
  remarks: 'Weekly',
  lines: [
    BillLineEntry(
      grnLineId: 'gl1',
      billedQuantity: 10,
      invoiceUnitPrice: 100,
      vatPercentage: 15,
      discount: 5,
    ),
    BillLineEntry(grnLineId: 'gl2', billedQuantity: 4, invoiceUnitPrice: 200),
  ],
  adjustmentAmounts: {'adj9': 120},
);

/// A request to the ERP's vendor bill endpoints.
ApiCase<VendorBillRepository> _case(
  String name,
  Future<Object?> Function(VendorBillRepository repo) call,
  String method,
  String path, {
  Map<String, Object?>? query,
  Object? body,
  Object? ok = const <String, dynamic>{},
  void Function(Object? result)? expect,
}) => ApiCase<VendorBillRepository>(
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

void main() {
  group('VendorBillRepository', () {
    testRepository<VendorBillRepository>(
      (api) => VendorBillRepository(apiService: api),
      [
        _case(
          'fetchBills',
          (r) => r.fetchBills(
            filters: {'status': 'POSTED', 'supplier': '31'},
            search: 'INV',
            page: 2,
            pageSize: 20,
          ),
          'GET',
          ApiEndpoints.vendorBillList,
          // The list is not scoped to a company.
          query: {
            'status': 'POSTED',
            'supplier': '31',
            'search': 'INV',
            'page': 2,
            'page_size': 20,
          },
          ok: {
            'count': 1,
            'next': null,
            'results': [billRowJson()],
          },
          expect: (page) {
            final bills = (page as ErpPage<VendorBillRow>).results;
            expect(bills.single.billNo, 'TCL-BILL-261210-0001');
            expect(bills.single.supplierName, 'Delta Traders');
            expect(bills.single.isDraft, isTrue);
          },
        ),
        _case(
          'fetchRecord',
          (r) => r.fetchRecord(vendorBillId),
          'GET',
          ApiEndpoints.vendorBillDetails(vendorBillId),
          ok: {'data': billJson()},
          expect: (record) {
            final bill = record as VendorBillRecord;
            expect(bill.id, vendorBillId);
            expect(bill.lines, hasLength(2));
            expect(bill.adjustments.single.name, 'Freight');
          },
        ),
        _case(
          'fetchMatch',
          (r) => r.fetchMatch(vendorBillId),
          'GET',
          ApiEndpoints.vendorBillMatch(vendorBillId),
          ok: {'data': vendorBillMatchJson},
          expect: (match) {
            final result = match as VendorBillMatchResult;
            expect(result.matchStatus, 'VARIANCE');
            expect(result.totalLines, 2);
            expect(result.breakdown?.unitPrice, 50);
          },
        ),
        _case(
          'fetchSuppliers',
          (r) => r.fetchSuppliers(companyId: ownCompanyId, search: 'Delta'),
          'GET',
          ApiEndpoints.vendorBillLookupSuppliers,
          query: {'company_id': ownCompanyId, 'search': 'Delta'},
          ok: {
            'results': [
              {'id': '31', 'label': 'Delta Traders'},
            ],
          },
          expect: (suppliers) {
            final list = suppliers as List<BillSupplier>;
            expect(list.single.id, '31');
            expect(list.single.label, 'Delta Traders');
          },
        ),
        _case(
          'fetchBillableLines',
          (r) => r.fetchBillableLines(supplierId: '31'),
          'GET',
          ApiEndpoints.vendorBillBillableGrns,
          query: {'supplier': '31'},
          ok: {'data': billableLinesJson},
          expect: (lines) {
            final list = lines as List<BillableGrnLine>;
            expect(list, hasLength(3));
            expect(list.first.expectedAdjustments.single.name, 'Freight');
          },
        ),
        _case(
          'create',
          (r) => r.create(_draft),
          'POST',
          ApiEndpoints.vendorBillCreate,
          body: {
            'purchase_order': 'po41',
            'bill_type': 'GOODS',
            'supplier': '31',
            'supplier_invoice_no': 'INV-77',
            'supplier_invoice_date': '2026-12-10',
            'supplier_invoice_received_date': '2026-12-11',
            'exchange_rate': 1.5,
            'other_charges': 12,
            'remarks': 'Weekly',
            'line_items': [
              {
                'grn_line': 'gl1',
                'billed_quantity': 10,
                'invoice_unit_price': 100,
                'vat_percentage': 15,
                'discount_amount': 5,
              },
              {
                'grn_line': 'gl2',
                'billed_quantity': 4,
                'invoice_unit_price': 200,
              },
            ],
            'adjustments': [
              {'po_adjustment': 'adj9', 'amount': 120},
            ],
          },
          ok: {
            'message': 'created',
            'data': {'id': '9', 'bill_no': 'TCL-BILL-261223-0002'},
          },
          expect: (made) {
            final created = made as VendorBillCreated;
            expect(created.id, '9');
            expect(created.billNo, 'TCL-BILL-261223-0002');
          },
        ),
        _case(
          'update',
          (r) => r.update(vendorBillId, {'remarks': 'New'}),
          'PUT',
          ApiEndpoints.vendorBillUpdate(vendorBillId),
          body: {'remarks': 'New'},
        ),
        _case(
          'submit',
          (r) => r.submit(vendorBillId),
          'POST',
          ApiEndpoints.vendorBillSubmit(vendorBillId),
        ),
        _case(
          'reject',
          (r) => r.reject(vendorBillId, reason: 'Wrong supplier'),
          'POST',
          ApiEndpoints.vendorBillReject(vendorBillId),
          body: {'rejection_reason': 'Wrong supplier'},
        ),
        _case(
          'reverse',
          (r) => r.reverse(
            vendorBillId,
            reversalDate: '2026-12-20',
            reason: 'Duplicate',
          ),
          'POST',
          ApiEndpoints.vendorBillReverse(vendorBillId),
          body: {'reversal_date': '2026-12-20', 'reason': 'Duplicate'},
        ),
        _case(
          'setPaymentHold to hold',
          (r) => r.setPaymentHold(vendorBillId, hold: true, reason: 'Dispute'),
          'POST',
          ApiEndpoints.vendorBillPaymentHold(vendorBillId),
          body: {'hold': true, 'reason': 'Dispute'},
        ),
        _case(
          'setPaymentHold to release',
          (r) => r.setPaymentHold(vendorBillId, hold: false),
          'POST',
          ApiEndpoints.vendorBillPaymentHold(vendorBillId),
          body: {'hold': false, 'reason': ''},
        ),
        _case(
          'fetchStatic',
          (r) => r.fetchStatic(ApiEndpoints.vendorBillLookupCompanies),
          'GET',
          ApiEndpoints.vendorBillLookupCompanies,
          ok: {
            'results': [
              {'id': 'C1', 'label': 'Tanvir Ltd'},
            ],
          },
          expect: (choices) {
            final statics = choices as ErpStatic;
            expect(statics.companies.single.id, 'C1');
            expect(statics.companies.single.companyName, 'Tanvir Ltd');
            expect(statics.choice('status')['POSTED'], 'Posted');
            expect(statics.choice('match_status').keys, [
              'MATCHED',
              'VARIANCE',
              'EXCEPTION',
            ]);
            expect(statics.choice('bill_type').keys, ['GOODS', 'FREIGHT']);
          },
        ),
        _case(
          'fetchHistory',
          (r) =>
              r.fetchHistory(ApiEndpoints.vendorBillHistoryById(vendorBillId)),
          'GET',
          ApiEndpoints.vendorBillHistoryById(vendorBillId),
          ok: historyOk,
        ),
        _case(
          'fetchHistory of every change',
          (r) => r.fetchHistory(ApiEndpoints.vendorBillHistory),
          'GET',
          ApiEndpoints.vendorBillHistory,
          ok: historyOk,
        ),
      ],
    );
  });
}
