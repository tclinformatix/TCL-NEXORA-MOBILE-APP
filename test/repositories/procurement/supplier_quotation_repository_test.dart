import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/common/erp_utils_models.dart';
import 'package:nexora/models/procurementManagement/rfq_models.dart';
import 'package:nexora/models/procurementManagement/supplier_quotation_models.dart';
import 'package:nexora/repositories/procurementManagementRepositories/supplier_quotation_repository.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/utils/api_endpoints.dart';

import '../../helpers/repository_harness.dart';
import '../../helpers/rfq_fixtures.dart';
import '../../helpers/supplier_quotation_fixtures.dart';

const _erp = BackendSource.erp;
const _done = {'message': 'Done'};

/// A request to the ERP's supplier quotation endpoints.
ApiCase<SupplierQuotationRepository> _case(
  String name,
  Future<Object?> Function(SupplierQuotationRepository repo) call,
  String method,
  String path, {
  Map<String, Object?>? query,
  Object? body,
  Object? ok = const <String, dynamic>{},
  void Function(Object? result)? expect,
}) => ApiCase<SupplierQuotationRepository>(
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

const _prices = QuotationPrices(
  unitPrice: 480,
  vatPercentage: 5,
  aitPercentage: 2,
  discount: 100,
  notes: 'Delivered',
);

const _sent = {
  'unit_price': '480.000',
  'value_added_tax_percentage': '5.000',
  'advance_income_tax_percentage': '2.000',
  'discount_amount': '100.000',
  'notes': 'Delivered',
};

void main() {
  group('SupplierQuotationRepository', () {
    testRepository<SupplierQuotationRepository>(
      (api) => SupplierQuotationRepository(apiService: api),
      [
        _case(
          'fetchQuotations',
          (r) => r.fetchQuotations(
            companyId: 'C1',
            filters: {'status': 'VIEWED', 'supplier': 'S1', 'rfq': 'Q1'},
            search: 'REQ-0042',
            page: 2,
            pageSize: 10,
          ),
          'GET',
          ApiEndpoints.supplierQuotationList,
          query: {
            'company_id': 'C1',
            'status': 'VIEWED',
            'supplier': 'S1',
            'rfq': 'Q1',
            'search': 'REQ-0042',
            'page': 2,
            'page_size': 10,
          },
          ok: {
            'count': 1,
            'total_pages': 1,
            'current_page': 1,
            'results': [quotationRowJson()],
          },
          expect: (page) {
            final result = page as ErpPage<SupplierQuotationRow>;
            expect(result.results.single.quotationNo, 'PRJ-1-SQ-261212-1');
            expect(result.results.single.grandTotal, 26700);
          },
        ),
        _case(
          'fetchRecord',
          (r) => r.fetchRecord(quotationId),
          'GET',
          ApiEndpoints.supplierQuotationDetails(quotationId),
          ok: {'data': quotationRecordJson()},
          expect: (record) {
            final result = record as SupplierQuotationRecord;
            expect(result.rfqId, rfqId);
            expect(result.isOpen, isTrue);
            expect(result.canSubmit, isTrue);
            expect(result.canCancel, isFalse);
            expect(result.lines, hasLength(2));
            expect(result.lines.first.id, '$quotationLineId');
            expect(result.lines.first.subtotal, 25000);
            // The app's own sum agrees with the server's.
            expect(result.lines.first.prices.total(50), 25650);
          },
        ),
        _case(
          'updateTaxes',
          (r) => r.updateTaxes(
            quotationId,
            vatPercentage: 7.5,
            aitPercentage: 0,
            discount: 50,
          ),
          'PATCH',
          ApiEndpoints.supplierQuotationUpdate(quotationId),
          body: {
            'vat_percentage': '7.500',
            'ait_percentage': '0.000',
            'discount': '50.000',
          },
          ok: _done,
        ),
        _case(
          'submit',
          (r) => r.submit(quotationId),
          'POST',
          ApiEndpoints.supplierQuotationSubmit(quotationId),
          body: const <String, dynamic>{},
          ok: _done,
        ),
        _case(
          'cancel',
          (r) => r.cancel(quotationId),
          'POST',
          ApiEndpoints.supplierQuotationCancel(quotationId),
          body: const <String, dynamic>{},
          ok: _done,
        ),
        _case(
          'fetchUnquotedLines',
          (r) => r.fetchUnquotedLines(
            companyId: 'C1',
            rfqId: rfqId,
            quotationId: quotationId,
          ),
          'GET',
          ApiEndpoints.supplierQuotationLineUtils,
          query: {
            'company_id': 'C1',
            'rfq_lines': 'true',
            'rfq_id': rfqId,
            'supplier_quotation_id': quotationId,
          },
          ok: {
            'rfq_lines': [rfqLineJson(id: '3', name: 'Rod')],
          },
          expect: (lines) =>
              expect((lines as List<RfqLine>).single.itemName, 'Rod'),
        ),
        _case(
          'createLine',
          (r) => r.createLine(quotationId, rfqLineId: '3', prices: _prices),
          'POST',
          ApiEndpoints.supplierQuotationLineCreate,
          body: {
            'supplier_quotation_id': quotationId,
            'rfq_line_item_id': 3,
            ..._sent,
          },
          ok: _done,
        ),
        _case(
          'updateLine',
          (r) => r.updateLine('11', _prices),
          'PATCH',
          ApiEndpoints.supplierQuotationLineUpdate('11'),
          body: _sent,
          ok: _done,
        ),
        _case(
          'deleteLine',
          (r) => r.deleteLine('11'),
          'DELETE',
          ApiEndpoints.supplierQuotationLineDelete('11'),
          ok: _done,
        ),
        _case(
          'fetchStatic',
          (r) => r.fetchStatic(ApiEndpoints.supplierQuotationUtils),
          'GET',
          ApiEndpoints.supplierQuotationUtils,
          query: {'static': 'true'},
          ok: {
            'companies': [
              {'id': 'C1', 'reference_id': 7, 'company_name': 'Tanvir Ltd'},
            ],
            'status': {'PENDING': 'Pending', 'VIEWED': 'Viewed'},
          },
          expect: (choices) => expect((choices as ErpStatic).statuses.keys, [
            'PENDING',
            'VIEWED',
          ]),
        ),
        for (final (name, path) in [
          (
            'one quotation',
            ApiEndpoints.supplierQuotationHistoryById(quotationId),
          ),
          ('every quotation', ApiEndpoints.supplierQuotationHistory),
          ('one line', ApiEndpoints.supplierQuotationLineHistoryById('11')),
          ('every line', ApiEndpoints.supplierQuotationLineHistory),
        ])
          _case(
            'fetchHistory of $name',
            (r) => r.fetchHistory(path),
            'GET',
            path,
            ok: historyOk,
          ),
      ],
    );
  });
}
