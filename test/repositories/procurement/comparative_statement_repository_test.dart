import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/common/erp_utils_models.dart';
import 'package:nexora/models/procurementManagement/comparative_statement_models.dart';
import 'package:nexora/repositories/procurementManagementRepositories/comparative_statement_repository.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/utils/api_endpoints.dart';

import '../../helpers/comparative_statement_fixtures.dart';
import '../../helpers/repository_harness.dart';
import '../../helpers/rfq_fixtures.dart';
import '../../helpers/supplier_quotation_fixtures.dart';

const _erp = BackendSource.erp;
const _done = {'message': 'Done'};

/// A request to the ERP's comparative statement endpoints.
ApiCase<ComparativeStatementRepository> _case(
  String name,
  Future<Object?> Function(ComparativeStatementRepository repo) call,
  String method,
  String path, {
  Map<String, Object?>? query,
  Object? body,
  Object? ok = const <String, dynamic>{},
  void Function(Object? result)? expect,
}) => ApiCase<ComparativeStatementRepository>(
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
  group('ComparativeStatementRepository', () {
    testRepository<ComparativeStatementRepository>(
      (api) => ComparativeStatementRepository(apiService: api),
      [
        _case(
          'fetchComparisons',
          (r) => r.fetchComparisons(
            companyId: 'C1',
            filters: {'status': 'DRAFT', 'rfq': 'Q1'},
            search: 'CS-1',
            page: 2,
            pageSize: 10,
          ),
          'GET',
          ApiEndpoints.comparisonList,
          query: {
            'company_id': 'C1',
            'status': 'DRAFT',
            'rfq': 'Q1',
            'search': 'CS-1',
            'page': 2,
            'page_size': 10,
          },
          ok: {
            'count': 1,
            'total_pages': 1,
            'current_page': 1,
            'results': [comparisonRowJson(awarded: 1, unawarded: 1)],
          },
          expect: (page) {
            final row = (page as ErpPage<ComparisonRow>).results.single;
            expect(row.comparisonNo, 'PRJ-1-CS-261215-1');
            expect(row.rfqNo, 'PRJ-1-RFQ-261210-1');
            expect(row.quotationCount, 2);
            expect(row.awardedCount, 1);
            expect(row.unawardedCount, 1);
          },
        ),
        _case(
          'fetchRecord',
          (r) => r.fetchRecord(comparisonId),
          'GET',
          ApiEndpoints.comparisonDetails(comparisonId),
          ok: {
            'data': comparisonRecordJson(
              cementAward: comparisonAwardJson(),
              orders: const [
                {'po': 'po-1', 'po_no': 'PO-0007'},
              ],
            ),
          },
          expect: (record) {
            final result = record as ComparisonRecord;
            expect(result.rfqId, rfqId);
            expect(result.requisitionId, comparisonRequisitionId);
            expect(result.isDraft, isTrue);
            expect(result.isCancellable, isTrue);
            expect(result.canSubmit, isTrue);
            expect(result.canReDraft, isFalse);
            expect(result.quotations.map((q) => q.supplierName), [
              'Acme Traders',
              'Zenith Supply',
            ]);
            expect(result.quotationOf(zenithId)?.id, zenithQuotationId);
            expect(result.quotationOf('nobody'), isNull);
            expect(result.orders.single.poNo, 'PO-0007');
            expect(result.supplierTotals.single.lineCount, 1);
            expect(result.supplierTotals.single.total, 1050);
            // Cement went to Acme; Sand has no award yet.
            final cement = result.lines.first;
            expect(cement.award?.supplierName, 'Acme Traders');
            expect(cement.isAwardedTo(acmeId), isTrue);
            expect(cement.isAwardedTo(zenithId), isFalse);
            expect(result.lines.last.award, isNull);
            expect(result.unawardedLineNumbers, [2]);
          },
        ),
        _case(
          'create',
          (r) => r.create(
            rfqId: rfqId,
            quotationIds: [quotationId, zenithQuotationId],
            notes: 'Close call',
          ),
          'POST',
          ApiEndpoints.comparisonCreate,
          body: {
            'rfq_id': rfqId,
            'compared_quotation_ids': [quotationId, zenithQuotationId],
            'recommendation_notes': 'Close call',
          },
          ok: {
            'message': 'Created.',
            'data': {'id': comparisonId, 'comparison_no': 'PRJ-1-CS-261217-1'},
          },
          expect: (created) {
            final result = created as ComparisonCreated;
            expect(result.id, comparisonId);
            expect(result.comparisonNo, 'PRJ-1-CS-261217-1');
          },
        ),
        _case(
          'awardLine',
          (r) => r.awardLine(
            comparisonId,
            rfqLineId: '1',
            quotationLineId: '$zenithCementPrice',
            notes: 'Lowest',
          ),
          'POST',
          ApiEndpoints.comparisonAwardLine(comparisonId),
          // The ids are numbers, as the grid sends them.
          body: {
            'rfq_line_item_id': 1,
            'supplier_quotation_line_id': zenithCementPrice,
            'award_notes': 'Lowest',
          },
          ok: _done,
        ),
        _case(
          'awardLine takes an award back',
          (r) =>
              r.awardLine(comparisonId, rfqLineId: '1', quotationLineId: null),
          'POST',
          ApiEndpoints.comparisonAwardLine(comparisonId),
          body: {
            'rfq_line_item_id': 1,
            'supplier_quotation_line_id': null,
            'award_notes': '',
          },
          ok: _done,
        ),
        _case(
          'awardAll',
          (r) => r.awardAll(
            comparisonId,
            quotationId: quotationId,
            notes: 'One delivery',
          ),
          'POST',
          ApiEndpoints.comparisonAwardAll(comparisonId),
          body: {
            'supplier_quotation_id': quotationId,
            'award_notes': 'One delivery',
          },
          ok: _done,
        ),
        _case(
          'submit',
          (r) => r.submit(comparisonId),
          'POST',
          ApiEndpoints.comparisonSubmit(comparisonId),
          body: const <String, dynamic>{},
          ok: _done,
        ),
        _case(
          'redraft',
          (r) => r.redraft(comparisonId),
          'POST',
          ApiEndpoints.comparisonRedraft(comparisonId),
          body: const <String, dynamic>{},
          ok: _done,
        ),
        _case(
          'cancel',
          (r) => r.cancel(comparisonId),
          'POST',
          ApiEndpoints.comparisonCancel(comparisonId),
          body: const <String, dynamic>{},
          ok: _done,
        ),
        _case(
          'fetchStatic',
          (r) => r.fetchStatic(ApiEndpoints.comparisonUtils),
          'GET',
          ApiEndpoints.comparisonUtils,
          query: {'static': 'true'},
          ok: {
            'companies': [
              {'id': 'C1', 'reference_id': 7, 'company_name': 'Tanvir Ltd'},
            ],
            'status': {'DRAFT': 'Draft', 'APPROVED': 'Approved'},
          },
          expect: (choices) => expect((choices as ErpStatic).statuses.keys, [
            'DRAFT',
            'APPROVED',
          ]),
        ),
        for (final (name, path) in [
          ('one statement', ApiEndpoints.comparisonHistoryById(comparisonId)),
          ('every statement', ApiEndpoints.comparisonHistory),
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

    test('exportPdfUrl names the statement to export', () {
      final repository = ComparativeStatementRepository(
        apiService: FakeComparisonApi(),
      );

      expect(
        repository.exportPdfUrl(comparisonId),
        'https://erp.test${ApiEndpoints.comparisonExportPdf}'
        '?comparison_id=$comparisonId',
      );
    });
  });

  group('ComparisonLine', () {
    ComparisonLine line(Map<String, String> unitPrices) => ComparisonLine(
      rfqLineId: '1',
      prices: {
        for (final entry in unitPrices.entries)
          entry.key: ComparisonPrice(
            quotationLineId: entry.key,
            unitPrice: double.parse(entry.value),
          ),
      },
    );

    test('has the lowest price, the first of equal ones', () {
      expect(line({'a': '5', 'b': '3', 'c': '3'}).lowestSupplierId, 'b');
    });

    test('does not count a price of nothing', () {
      expect(line({'a': '0', 'b': '4'}).lowestSupplierId, 'b');
      expect(line({'a': '0'}).lowestSupplierId, isNull);
      expect(line({}).lowestSupplierId, isNull);
    });

    test('is awarded to nobody without an award', () {
      expect(line({'a': '5'}).isAwardedTo('a'), isFalse);
    });
  });
}
