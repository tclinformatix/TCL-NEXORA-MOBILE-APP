import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/common/erp_utils_models.dart';
import 'package:nexora/models/procurementManagement/rfq_models.dart';
import 'package:nexora/repositories/procurementManagementRepositories/rfq_repository.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/utils/api_endpoints.dart';

import '../../helpers/raised_requisition_fixtures.dart';
import '../../helpers/repository_harness.dart';
import '../../helpers/rfq_fixtures.dart';

const _erp = BackendSource.erp;
const _done = {'message': 'Done'};

/// A request to the ERP's RFQ endpoints.
ApiCase<RfqRepository> _case(
  String name,
  Future<Object?> Function(RfqRepository repo) call,
  String method,
  String path, {
  Map<String, Object?>? query,
  Object? body,
  Object? ok = const <String, dynamic>{},
  void Function(Object? result)? expect,
}) => ApiCase<RfqRepository>(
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
  group('RfqRepository', () {
    testRepository<RfqRepository>((api) => RfqRepository(apiService: api), [
      _case(
        'fetchRfqs',
        (r) => r.fetchRfqs(
          companyId: 'C1',
          filters: {'status': 'DRAFT', 'supplier': 'S1'},
          search: 'REQ-0042',
          page: 2,
          pageSize: 10,
        ),
        'GET',
        ApiEndpoints.rfqList,
        query: {
          'company_id': 'C1',
          'status': 'DRAFT',
          'supplier': 'S1',
          'search': 'REQ-0042',
          'page': 2,
          'page_size': 10,
        },
        ok: {
          'count': 1,
          'total_pages': 1,
          'current_page': 1,
          'results': [rfqRowJson()],
        },
        expect: (page) {
          final result = page as ErpPage<RfqRow>;
          expect(result.results.single.rfqNo, 'PRJ-1-RFQ-261210-1');
          expect(result.results.single.supplierCount, 2);
        },
      ),
      _case(
        'fetchRecord',
        (r) => r.fetchRecord(rfqId),
        'GET',
        ApiEndpoints.rfqDetails(rfqId),
        ok: {'data': rfqRecordJson()},
        expect: (record) {
          final result = record as RfqRecord;
          expect(result.lines, hasLength(2));
          expect(result.lines.last.quantity, 10.5);
          expect(result.suppliers.first.name, 'Acme Traders');
          expect(result.raisedId, raisedRequisitionId);
          expect(result.canPublish, isTrue);
        },
      ),
      _case(
        'fetchCapableVendors for a raise',
        (r) => r.fetchCapableVendors(
          companyId: 'C1',
          raisedId: raisedRequisitionId,
        ),
        'GET',
        ApiEndpoints.rfqCapableVendors,
        query: {'company_id': 'C1', 'raised_for_po_id': raisedRequisitionId},
        ok: capableVendorsJson(),
        expect: (vendors) {
          final result = vendors as List<RfqVendor>;
          expect(result, hasLength(3));
          expect(result.first.matched, 2);
          expect(result.last.canDeliver, isFalse);
        },
      ),
      _case(
        'fetchCapableVendors for an RFQ',
        (r) => r.fetchCapableVendors(companyId: 'C1', rfqId: rfqId),
        'GET',
        ApiEndpoints.rfqCapableVendors,
        query: {'company_id': 'C1', 'rfq_id': rfqId},
        ok: capableVendorsJson(),
      ),
      _case(
        'raiseFromRequisition',
        // A numeric raise id is sent as the number it is.
        (r) => r.raiseFromRequisition(
          raisedId: '14',
          supplierIds: ['S1'],
          deadline: '2099-12-30',
          deliveryLocation: 'Site Office',
          notes: '',
        ),
        'POST',
        ApiEndpoints.rfqRaiseFromRequisition,
        body: {
          'raised_for_po_id': 14,
          'selected_supplier_ids': ['S1'],
          'deadline': '2099-12-30',
          'delivery_location': 'Site Office',
          'notes': null,
          'auto_populate_lines': true,
        },
        ok: {
          'message': 'RFQ raised successfully.',
          'data': {'id': rfqId, 'rfq_no': 'PRJ-1-RFQ-261210-1'},
        },
        expect: (result) {
          expect((result as RfqRaiseResult).id, rfqId);
        },
      ),
      _case(
        'fetchCapableVendors for a purchase order',
        (r) => r.fetchCapableVendors(companyId: 'C1', purchaseOrderId: orderId),
        'GET',
        ApiEndpoints.rfqCapableVendors,
        query: {'company_id': 'C1', 'po_id': orderId},
        ok: capableVendorsJson(),
      ),
      _case(
        'raiseFromPurchaseOrder',
        (r) => r.raiseFromPurchaseOrder(
          purchaseOrderId: orderId,
          supplierIds: ['S1'],
          deadline: '2099-12-30',
          deliveryLocation: 'Depot',
          notes: 'Soon',
          itemRequiredBy: '2099-12-20',
          termsId: '5',
          copyLines: false,
        ),
        'POST',
        ApiEndpoints.rfqRaiseFromPo,
        body: {
          'po_id': orderId,
          'selected_supplier_ids': ['S1'],
          'deadline': '2099-12-30',
          'delivery_location': 'Depot',
          'notes': 'Soon',
          'item_required_delivery_date': '2099-12-20',
          'terms_and_conditions_id': 5,
          'auto_populate_lines': false,
        },
        ok: {
          'message': 'RFQ raised.',
          'data': {'id': rfqId, 'rfq_no': 'PRJ-1-RFQ-261210-1'},
        },
        expect: (result) {
          expect((result as RfqRaiseResult).rfqNo, 'PRJ-1-RFQ-261210-1');
        },
      ),
      _case(
        'updateRfq',
        (r) => r.updateRfq(
          rfqId,
          supplierIds: ['S1'],
          deadline: '2099-12-30',
          deliveryLocation: 'Depot',
          notes: 'Soon',
        ),
        'PATCH',
        ApiEndpoints.rfqUpdate(rfqId),
        body: {
          'selected_supplier_ids': ['S1'],
          'deadline': '2099-12-30',
          'delivery_location': 'Depot',
          'notes': 'Soon',
          'item_required_delivery_date': null,
          'terms_and_conditions_id': null,
        },
        ok: _done,
      ),
      _case(
        'updateRfq for a purchase order',
        (r) => r.updateRfq(
          rfqId,
          supplierIds: ['S1'],
          deadline: '2099-12-30',
          deliveryLocation: 'Depot',
          notes: '',
          itemRequiredBy: '2099-12-20',
          termsId: '5',
        ),
        'PATCH',
        ApiEndpoints.rfqUpdate(rfqId),
        body: {
          'selected_supplier_ids': ['S1'],
          'deadline': '2099-12-30',
          'delivery_location': 'Depot',
          'notes': null,
          'item_required_delivery_date': '2099-12-20',
          'terms_and_conditions_id': 5,
        },
        ok: _done,
      ),
      _case(
        'publish',
        (r) => r.publish(rfqId),
        'POST',
        ApiEndpoints.rfqPublish(rfqId),
        ok: _done,
      ),
      _case(
        'cancel',
        (r) => r.cancel(rfqId),
        'POST',
        ApiEndpoints.rfqCancel(rfqId),
        ok: _done,
      ),
      _case(
        'updateLine',
        (r) => r.updateLine(rfqLineId, quantity: 45.5, description: 'Bags'),
        'PATCH',
        ApiEndpoints.rfqLineUpdate(rfqLineId),
        body: {'quantity': '45.500', 'description': 'Bags'},
        ok: _done,
      ),
      _case(
        'fetchStatic',
        (r) => r.fetchStatic(ApiEndpoints.rfqUtils),
        'GET',
        ApiEndpoints.rfqUtils,
        query: {'static': 'true'},
        ok: {
          'companies': [
            {'id': 'C1', 'reference_id': 7, 'company_name': 'Tanvir Ltd'},
          ],
          'status': {'DRAFT': 'Draft', 'PUBLISHED': 'Published'},
        },
        expect: (choices) {
          final result = choices as ErpStatic;
          expect(result.statuses['PUBLISHED'], 'Published');
        },
      ),
      _case(
        'fetchUtilsPage',
        (r) => r.fetchUtilsPage<RfqVendor>(
          endpoint: ApiEndpoints.rfqUtils,
          key: 'suppliers',
          companyId: 'C1',
          parse: RfqVendor.fromJson,
          searchText: (vendor) => vendor.label,
          search: 'Acme',
        ),
        'GET',
        ApiEndpoints.rfqUtils,
        query: {
          'company_id': 'C1',
          'suppliers': 'true',
          'suppliers_search': 'Acme',
        },
        ok: {
          'suppliers': {
            'count': 1,
            'next': null,
            'results': [
              {'id': acmeId, 'supplier_name': 'Acme Traders'},
            ],
          },
        },
        expect: (page) => expect((page as dynamic).results, hasLength(1)),
      ),
      for (final (name, path) in [
        ('one RFQ', ApiEndpoints.rfqHistoryById(rfqId)),
        ('every RFQ', ApiEndpoints.rfqHistory),
        ('one line', ApiEndpoints.rfqLineHistoryById(rfqLineId)),
        ('every line', ApiEndpoints.rfqLineHistory),
      ])
        _case(
          'fetchHistory of $name',
          (r) => r.fetchHistory(path),
          'GET',
          path,
          ok: historyOk,
        ),
    ]);
  });
}
