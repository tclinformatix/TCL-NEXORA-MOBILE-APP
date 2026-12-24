import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/common/erp_utils_models.dart';
import 'package:nexora/models/procurementManagement/vendor_adjustment_models.dart';
import 'package:nexora/repositories/procurementManagementRepositories/vendor_adjustment_repository.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/utils/api_endpoints.dart';

import '../../helpers/repository_harness.dart';
import '../../helpers/requisition_report_fixtures.dart' show ownCompanyId;
import '../../helpers/vendor_adjustment_fixtures.dart';

const _erp = BackendSource.erp;

const _draft = VendorAdjustmentDraft(
  supplierId: '31',
  date: '2026-12-15',
  narration: 'Use the advance',
  lines: [
    AdjustmentLineEntry(advanceId: '71', billId: '7', amount: 1000),
    AdjustmentLineEntry(advanceId: '72', billId: '8', amount: 500.5),
  ],
);

const _draftBody = {
  'supplier': '31',
  'adjustment_date': '2026-12-15',
  'narration': 'Use the advance',
  'lines': [
    {'advance': '71', 'vendor_bill': '7', 'amount': 1000},
    {'advance': '72', 'vendor_bill': '8', 'amount': 500.5},
  ],
};

/// A request to the ERP's vendor adjustment endpoints.
ApiCase<VendorAdjustmentRepository> _case(
  String name,
  Future<Object?> Function(VendorAdjustmentRepository repo) call,
  String method,
  String path, {
  Map<String, Object?>? query,
  Object? body,
  Object? ok = const <String, dynamic>{},
  void Function(Object? result)? expect,
}) => ApiCase<VendorAdjustmentRepository>(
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
  group('VendorAdjustmentRepository', () {
    testRepository<VendorAdjustmentRepository>(
      (api) => VendorAdjustmentRepository(apiService: api),
      [
        _case(
          'fetchAdjustments',
          (r) => r.fetchAdjustments(
            companyId: ownCompanyId,
            filters: {'status': 'POSTED', 'supplier': '31'},
            search: 'Delta',
            page: 2,
            pageSize: 20,
          ),
          'GET',
          ApiEndpoints.vendorAdjustmentList,
          query: {
            'company': ownCompanyId,
            'status': 'POSTED',
            'supplier': '31',
            'search': 'Delta',
            'page': 2,
            'page_size': 20,
          },
          ok: {
            'count': 1,
            'next': null,
            'results': [adjustmentRowJson()],
          },
          expect: (page) {
            final rows = (page as ErpPage<VendorAdjustmentRow>).results;
            expect(rows.single.adjustmentNo, 'TCL-VADJ-261215-0001');
            expect(rows.single.supplierName, 'Delta Traders');
            expect(rows.single.totalAmount, 1500);
            expect(rows.single.isDraft, isTrue);
          },
        ),
        _case(
          'fetchRecord',
          (r) => r.fetchRecord(vendorAdjustmentId),
          'GET',
          ApiEndpoints.vendorAdjustmentDetails(vendorAdjustmentId),
          // The detail is not wrapped in `data`.
          ok: adjustmentJson(),
          expect: (record) {
            final adjustment = record as VendorAdjustmentRecord;
            expect(adjustment.id, vendorAdjustmentId);
            expect(adjustment.lines, hasLength(2));
            expect(adjustment.lines.first.advanceNo, 'ADV-0001');
            expect(adjustment.steps, isNotEmpty);
          },
        ),
        _case(
          'fetchSuppliers',
          (r) => r.fetchSuppliers(companyId: ownCompanyId, search: 'Delta'),
          'GET',
          ApiEndpoints.vendorAdjustmentLookupSuppliers,
          query: {'company_id': ownCompanyId, 'search': 'Delta'},
          ok: {
            'results': [
              {'id': '31', 'label': 'Delta Traders'},
            ],
          },
          expect: (suppliers) {
            final list = suppliers as List<AdjustmentSupplier>;
            expect(list.single.id, '31');
            expect(list.single.label, 'Delta Traders');
          },
        ),
        _case(
          'fetchOpenBills',
          (r) => r.fetchOpenBills(
            supplierId: '31',
            excludeAdjustment: vendorAdjustmentId,
          ),
          'GET',
          ApiEndpoints.vendorAdjustmentLookupOpenBills,
          query: {'supplier': '31', 'exclude_adjustment': vendorAdjustmentId},
          ok: {'results': openBillsJson},
          expect: (bills) {
            final list = bills as List<OpenBill>;
            expect(list, hasLength(2));
            expect(list.first.billNo, 'TCL-BILL-261210-0001');
            expect(list.last.onHold, isTrue);
          },
        ),
        _case(
          'fetchOpenBills of a new adjustment leaves nothing out',
          (r) => r.fetchOpenBills(supplierId: '31'),
          'GET',
          ApiEndpoints.vendorAdjustmentLookupOpenBills,
          query: {'supplier': '31'},
          ok: {'results': openBillsJson},
        ),
        _case(
          'fetchOpenCredits',
          (r) => r.fetchOpenCredits(
            supplierId: '31',
            excludeAdjustment: vendorAdjustmentId,
          ),
          'GET',
          ApiEndpoints.vendorAdjustmentLookupOpenCredits,
          query: {'supplier': '31', 'exclude_adjustment': vendorAdjustmentId},
          ok: {'results': openCreditsJson},
          expect: (credits) {
            final list = credits as List<OpenCredit>;
            expect(list, hasLength(2));
            expect(list.first.available, 1200);
            expect(list.last.kind, 'AP_CREDIT');
          },
        ),
        _case(
          'suggest',
          (r) => r.suggest('7'),
          'GET',
          ApiEndpoints.vendorAdjustmentSuggest,
          query: {'bill': '7'},
          ok: {
            'results': [
              {
                'advance': 71,
                'vendor_bill': 7,
                'amount': '1000.000',
                'ait_released': '50.000',
                'ap_settled': '950.000',
              },
            ],
          },
          expect: (found) {
            final list = found as List<SuggestedLine>;
            expect(list.single.advanceId, '71');
            expect(list.single.billId, '7');
            expect(list.single.amount, 1000);
          },
        ),
        _case(
          'create',
          (r) => r.create(_draft),
          'POST',
          ApiEndpoints.vendorAdjustmentCreate,
          body: _draftBody,
          ok: {'id': '63', 'adjustment_no': 'TCL-VADJ-261223-0003'},
          expect: (made) {
            final created = made as VendorAdjustmentCreated;
            expect(created.id, '63');
            expect(created.adjustmentNo, 'TCL-VADJ-261223-0003');
          },
        ),
        _case(
          'update is a POST',
          (r) => r.update(vendorAdjustmentId, _draft),
          'POST',
          ApiEndpoints.vendorAdjustmentUpdate(vendorAdjustmentId),
          body: _draftBody,
        ),
        _case(
          'submit',
          (r) => r.submit(vendorAdjustmentId),
          'POST',
          ApiEndpoints.vendorAdjustmentSubmit(vendorAdjustmentId),
        ),
        _case(
          'approve',
          (r) => r.approve(vendorAdjustmentId),
          'POST',
          ApiEndpoints.vendorAdjustmentApprove(vendorAdjustmentId),
        ),
        _case(
          'reject',
          (r) => r.reject(vendorAdjustmentId, reason: 'Wrong bill'),
          'POST',
          ApiEndpoints.vendorAdjustmentReject(vendorAdjustmentId),
          body: {'rejection_reason': 'Wrong bill'},
        ),
        _case(
          'cancel',
          (r) => r.cancel(vendorAdjustmentId, reason: 'Not needed'),
          'POST',
          ApiEndpoints.vendorAdjustmentCancel(vendorAdjustmentId),
          body: {'reason': 'Not needed'},
        ),
        _case(
          'post',
          (r) => r.post(vendorAdjustmentId),
          'POST',
          ApiEndpoints.vendorAdjustmentPost(vendorAdjustmentId),
        ),
        _case(
          'reverse',
          (r) => r.reverse(
            vendorAdjustmentId,
            reversalDate: '2026-12-20',
            reason: 'Duplicate',
          ),
          'POST',
          ApiEndpoints.vendorAdjustmentReverse(vendorAdjustmentId),
          body: {'reversal_date': '2026-12-20', 'reason': 'Duplicate'},
        ),
        _case(
          'fetchStatic',
          (r) => r.fetchStatic(ApiEndpoints.vendorAdjustmentLookupCompanies),
          'GET',
          ApiEndpoints.vendorAdjustmentLookupCompanies,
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
            expect(statics.choice('status').keys, [
              'DRAFT',
              'SUBMITTED',
              'APPROVED',
              'POSTED',
              'REVERSED',
              'REJECTED',
              'CANCELLED',
            ]);
          },
        ),
        _case(
          'fetchHistory',
          (r) => r.fetchHistory(
            ApiEndpoints.vendorAdjustmentHistoryById(vendorAdjustmentId),
          ),
          'GET',
          ApiEndpoints.vendorAdjustmentHistoryById(vendorAdjustmentId),
          ok: historyOk,
        ),
      ],
    );
  });
}
