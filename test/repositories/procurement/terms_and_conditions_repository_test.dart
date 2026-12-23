import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/common/erp_utils_models.dart';
import 'package:nexora/models/procurementManagement/terms_and_conditions_models.dart';
import 'package:nexora/repositories/procurementManagementRepositories/terms_and_conditions_repository.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/utils/api_endpoints.dart';

import '../../helpers/repository_harness.dart';
import '../../helpers/requisition_report_fixtures.dart' show ownCompanyId;
import '../../helpers/terms_fixtures.dart';

const _erp = BackendSource.erp;

const _draft = TermsDraft(
  title: '  Standard Terms ',
  termsText: '<p>Net 30</p>',
  supplierIds: ['12', 'sup-2'],
  isActive: false,
);

/// A request to the ERP's terms and conditions endpoints.
ApiCase<TermsAndConditionsRepository> _case(
  String name,
  Future<Object?> Function(TermsAndConditionsRepository repo) call,
  String method,
  String path, {
  Map<String, Object?>? query,
  Object? body,
  Object? ok = const <String, dynamic>{},
  void Function(Object? result)? expect,
}) => ApiCase<TermsAndConditionsRepository>(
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
  group('TermsAndConditionsRepository', () {
    testRepository<TermsAndConditionsRepository>(
      (api) => TermsAndConditionsRepository(apiService: api),
      [
        _case(
          'fetchTerms',
          (r) => r.fetchTerms(
            companyId: 'C1',
            filters: {'is_active': 'true'},
            search: 'payment',
            page: 2,
            pageSize: 10,
          ),
          'GET',
          ApiEndpoints.termsList,
          query: {
            'company_id': 'C1',
            'is_active': 'true',
            'search': 'payment',
            'page': 2,
            'page_size': 10,
          },
          ok: {
            'count': 1,
            'total_pages': 1,
            'current_page': 1,
            'results': [termsRowJson()],
          },
          expect: (page) {
            final result = page as ErpPage<TermsRow>;
            expect(result.results.single.title, 'Standard Purchase Terms');
            expect(result.results.single.isActive, isTrue);
          },
        ),
        _case(
          'fetchRecord',
          (r) => r.fetchRecord(termsId),
          'GET',
          ApiEndpoints.termsDetails(termsId),
          ok: termsRecordJson(),
          expect: (record) {
            final result = record as TermsRecord;
            expect(result.suppliers.single.label, 'Acme Traders');
            expect(result.termsText, contains('<strong>Payment</strong>'));
          },
        ),
        _case(
          'create',
          (r) => r.create(companyId: '7', draft: _draft),
          'POST',
          ApiEndpoints.termsCreate,
          // Ids that look like numbers go as numbers, as the web sends them.
          body: {
            'company': 7,
            'title': 'Standard Terms',
            'terms_and_conditions': '<p>Net 30</p>',
            'for_supplier': [12, 'sup-2'],
            'is_active': false,
          },
          ok: termsRecordJson(id: 'terms-9', title: 'Created Terms'),
          expect: (record) => expect((record as TermsRecord).id, 'terms-9'),
        ),
        _case(
          'create for a company with a UUID',
          (r) => r.create(companyId: ownCompanyId, draft: _draft),
          'POST',
          ApiEndpoints.termsCreate,
          body: {'company': ownCompanyId},
          ok: termsRecordJson(),
        ),
        _case(
          'update',
          (r) => r.update(termsId, _draft),
          'PATCH',
          ApiEndpoints.termsUpdate(termsId),
          body: {
            'title': 'Standard Terms',
            'terms_and_conditions': '<p>Net 30</p>',
            'for_supplier': [12, 'sup-2'],
            'is_active': false,
          },
          ok: termsRecordJson(),
        ),
        _case(
          'deleteTerms',
          (r) => r.deleteTerms(termsId),
          'DELETE',
          ApiEndpoints.termsDelete(termsId),
          ok: {'success': 'Deleted'},
        ),
        _case(
          'fetchStatic',
          (r) => r.fetchStatic(ApiEndpoints.termsUtils),
          'GET',
          ApiEndpoints.termsUtils,
          query: {'static': 'true'},
          ok: {
            'companies': [
              {'id': 'C1', 'reference_id': 7, 'company_name': 'Tanvir Ltd'},
            ],
          },
          expect: (choices) => expect(
            (choices as ErpStatic).companies.single.companyName,
            'Tanvir Ltd',
          ),
        ),
        _case(
          'fetchUtilsPage of the suppliers',
          (r) => r.fetchUtilsPage<ErpOption>(
            endpoint: ApiEndpoints.termsUtils,
            key: 'suppliers',
            companyId: 'C1',
            parse: (json) => ErpOption(
              id: '${json['id']}',
              label: '${json['supplier_name']}',
            ),
            searchText: (option) => option.label,
            search: 'Acme',
          ),
          'GET',
          ApiEndpoints.termsUtils,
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
                {'id': 'sup-1', 'supplier_name': 'Acme Traders'},
              ],
            },
          },
          expect: (page) => expect((page as dynamic).results, hasLength(1)),
        ),
        _case(
          'fetchHistory',
          (r) => r.fetchHistory(ApiEndpoints.termsHistoryById(termsId)),
          'GET',
          ApiEndpoints.termsHistoryById(termsId),
          ok: historyOk,
        ),
        _case(
          'fetchHistory of every template',
          (r) => r.fetchHistory(ApiEndpoints.termsHistory),
          'GET',
          ApiEndpoints.termsHistory,
          ok: historyOk,
        ),
      ],
    );
  });
}
