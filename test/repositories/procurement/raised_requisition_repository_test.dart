import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/common/erp_utils_models.dart';
import 'package:nexora/models/procurementManagement/raised_requisition_models.dart';
import 'package:nexora/repositories/procurementManagementRepositories/raised_requisition_repository.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/utils/api_endpoints.dart';

import '../../helpers/raised_requisition_fixtures.dart';
import '../../helpers/repository_harness.dart';

const _erp = BackendSource.erp;
const _done = {'message': 'Done'};

/// A request to the ERP's raised-for-PO endpoints.
ApiCase<RaisedRequisitionRepository> _case(
  String name,
  Future<Object?> Function(RaisedRequisitionRepository repo) call,
  String method,
  String path, {
  Map<String, Object?>? query,
  Object? body,
  Object? ok = const <String, dynamic>{},
  void Function(Object? result)? expect,
}) => ApiCase<RaisedRequisitionRepository>(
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
  group('RaisedRequisitionRepository', () {
    testRepository<RaisedRequisitionRepository>(
      (api) => RaisedRequisitionRepository(apiService: api),
      [
        _case(
          'fetchRaised',
          (r) => r.fetchRaised(
            companyId: 'C1',
            filters: {'status': 'PENDING', 'requisition_id': 'R1'},
            search: 'bridge',
            page: 2,
            pageSize: 10,
          ),
          'GET',
          ApiEndpoints.raisedForPoList,
          query: {
            'company_id': 'C1',
            'status': 'PENDING',
            'requisition_id': 'R1',
            'search': 'bridge',
            'page': 2,
            'page_size': 10,
          },
          ok: {
            'count': 1,
            'total_pages': 1,
            'current_page': 1,
            'results': [raisedRowJson()],
            'statistics': {
              'total_count': 1,
              'status_breakdown': {
                'PENDING': {'label': 'Pending', 'count': 1},
              },
            },
          },
          expect: (page) {
            final result = page as ErpPage<RaisedRequisitionRow>;
            expect(result.results.single.raiseNo, 'RFP-0001');
            expect(result.results.single.isPending, isTrue);
            final statistics = RaisedStatistics.fromJson(
              Map<String, dynamic>.from(result.raw['statistics'] as Map),
            );
            expect(statistics.total, 1);
            expect(statistics.statuses.single.label, 'Pending');
          },
        ),
        _case(
          'fetchRecord',
          (r) => r.fetchRecord(raisedRequisitionId),
          'GET',
          ApiEndpoints.raisedForPoDetails(raisedRequisitionId),
          ok: raisedRecordJson(),
          expect: (record) {
            final result = record as RaisedRequisitionRecord;
            expect(result.lines, hasLength(2));
            expect(result.linesTotal, 36000);
            expect(result.canDelete, isTrue);
          },
        ),
        _case(
          'fetchRequisitionLines',
          (r) => r.fetchRequisitionLines(
            companyId: 'C1',
            requisitionId: approvedRequisitionId,
          ),
          'GET',
          ApiEndpoints.raisedForPoUtils,
          query: {
            'company_id': 'C1',
            'requisition_lines': 'true',
            'requisition_id': approvedRequisitionId,
          },
          ok: {
            'requisition_lines': [raisedLineJson()],
          },
          expect: (lines) => expect(lines, hasLength(1)),
        ),
        _case(
          'raise the whole requisition',
          (r) => r.raise(requisitionId: 'R1', remarks: 'Urgent'),
          'POST',
          ApiEndpoints.raisedForPoRaise,
          body: {
            'requisition_id': 'R1',
            'raise_entire': true,
            'remarks': 'Urgent',
          },
          ok: {'id': 'raise-9', 'raise_no': 'RFP-0009'},
          expect: (result) {
            expect((result as RaiseResult).raiseNo, 'RFP-0009');
          },
        ),
        _case(
          'raise chosen lines',
          (r) =>
              r.raise(requisitionId: 'R1', lineIds: ['L1', 'L2'], remarks: ''),
          'POST',
          ApiEndpoints.raisedForPoRaise,
          body: {
            'requisition_id': 'R1',
            'raise_entire': false,
            'line_item_ids': ['L1', 'L2'],
            'remarks': '',
          },
          ok: {'id': 'raise-9', 'raise_no': 'RFP-0009'},
        ),
        _case(
          'updateRemarks',
          (r) => r.updateRemarks(raisedRequisitionId, 'Deliver north'),
          'PUT',
          ApiEndpoints.raisedForPoUpdate(raisedRequisitionId),
          body: {'remarks': 'Deliver north'},
          ok: _done,
        ),
        _case(
          'deleteRaised',
          (r) => r.deleteRaised(raisedRequisitionId),
          'DELETE',
          ApiEndpoints.raisedForPoDelete(raisedRequisitionId),
          ok: _done,
        ),
        _case(
          'fetchStatic',
          (r) => r.fetchStatic(ApiEndpoints.raisedForPoUtils),
          'GET',
          ApiEndpoints.raisedForPoUtils,
          query: {'static': 'true'},
          ok: {
            'companies': [
              {'id': 'C1', 'reference_id': 7, 'company_name': 'Tanvir Ltd'},
            ],
            'raised_for_po_status': {'PENDING': 'Pending', 'RFQ': 'RFQ'},
          },
          expect: (choices) {
            final result = choices as ErpStatic;
            expect(result.companies.single.companyName, 'Tanvir Ltd');
            expect(result.statuses['RFQ'], 'RFQ');
          },
        ),
        _case(
          'fetchUtilsPage',
          (r) => r.fetchUtilsPage<ErpOption>(
            endpoint: ApiEndpoints.raisedForPoUtils,
            key: 'requisitions',
            companyId: 'C1',
            parse: (json) => ErpOption(
              id: '${json['id']}',
              label: '${json['requisition_no']}',
            ),
            searchText: (option) => option.label,
            search: 'REQ-4',
          ),
          'GET',
          ApiEndpoints.raisedForPoUtils,
          query: {
            'company_id': 'C1',
            'requisitions': 'true',
            'requisitions_search': 'REQ-4',
          },
          ok: {
            'requisitions': {
              'count': 1,
              'next': null,
              'results': [
                {'id': approvedRequisitionId, 'requisition_no': 'REQ-0042'},
              ],
            },
          },
          expect: (page) => expect((page as dynamic).results, hasLength(1)),
        ),
        _case(
          'fetchHistory',
          (r) => r.fetchHistory(
            ApiEndpoints.raisedForPoHistoryById(raisedRequisitionId),
          ),
          'GET',
          ApiEndpoints.raisedForPoHistoryById(raisedRequisitionId),
          ok: historyOk,
        ),
        _case(
          'fetchHistory of every raise',
          (r) => r.fetchHistory(ApiEndpoints.raisedForPoHistory),
          'GET',
          ApiEndpoints.raisedForPoHistory,
          ok: historyOk,
        ),
      ],
    );
  });
}
