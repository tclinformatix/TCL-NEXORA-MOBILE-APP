import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/common/erp_utils_models.dart';
import 'package:nexora/models/inventoryManagement/uom_conversion_models.dart';
import 'package:nexora/repositories/inventoryManagementRepositories/uom_conversion_repository.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:nexora/utils/api_exception.dart';

import '../../helpers/fake_server.dart';
import '../../helpers/repository_harness.dart';
import '../../helpers/uom_conversion_fixtures.dart';

const _factor = UomConversionDraft(
  type: UomConversionType.factor,
  factor: 1000,
);
const _formula = UomConversionDraft(
  type: UomConversionType.formula,
  formula: 'x * 2',
  inverseFormula: 'x / 2',
);

/// A request to the ERP's unit conversion endpoints.
ApiCase<UomConversionRepository> _case(
  String name,
  Future<Object?> Function(UomConversionRepository repo) call,
  String method,
  String path, {
  Map<String, Object?>? query,
  Object? body,
  Object? ok = const <String, dynamic>{},
  void Function(Object? result)? expect,
}) => ApiCase<UomConversionRepository>(
  name,
  call,
  method: method,
  path: path,
  query: query,
  body: body,
  backend: BackendSource.erp,
  ok: ok,
  expect: expect,
);

void main() {
  group('UomConversionRepository', () {
    testRepository<UomConversionRepository>(
      (api) => UomConversionRepository(apiService: api),
      [
        _case(
          'fetchConversions',
          (r) => r.fetchConversions(
            companyId: 'C1',
            fromId: 'A',
            toId: 'B',
            page: 2,
            pageSize: 10,
          ),
          'GET',
          ApiEndpoints.uomConversionList,
          query: {
            'company_id': 'C1',
            'from_uom': 'A',
            'to_uom': 'B',
            'page': 2,
            'page_size': 10,
          },
          ok: {
            'count': 11,
            'next': 'http://erp/next',
            'results': [conversionJson()],
          },
          expect: (result) {
            final page = result! as ErpPage<UomConversion>;
            expect(page.count, 11);
            expect(page.results.single.factor, 1000);
          },
        ),
        _case(
          'fetchStatic',
          (r) => r.fetchStatic(ApiEndpoints.uomConversionUtils),
          'GET',
          ApiEndpoints.uomConversionUtils,
          query: {'static': 'true'},
          ok: {
            'conversion_type': {
              'FACTOR': 'Linear factor',
              'FORMULA': 'Algebraic formula',
            },
            'companies': [
              {'id': 'C1', 'reference_id': 7, 'company_name': 'Tanvir Ltd'},
            ],
          },
          expect: (r) => expect(
            (r! as ErpStatic).companies.single.companyName,
            'Tanvir Ltd',
          ),
        ),
        _case(
          'fetchHistory of one rule',
          (r) => r.fetchHistory(
            ApiEndpoints.uomConversionHistoryById(conversionId),
          ),
          'GET',
          ApiEndpoints.uomConversionHistoryById(conversionId),
          ok: historyOk,
        ),
        _case(
          'fetchHistory of every rule',
          (r) => r.fetchHistory(ApiEndpoints.uomConversionHistory),
          'GET',
          ApiEndpoints.uomConversionHistory,
          ok: historyOk,
        ),
        _case(
          'fetchConversion',
          (r) => r.fetchConversion(conversionId),
          'GET',
          ApiEndpoints.uomConversionDetails(conversionId),
          ok: formulaConversionJson(),
          expect: (r) => expect((r! as UomConversion).isFormula, isTrue),
        ),
        _case(
          'create',
          (r) =>
              r.create(companyId: 'C1', fromId: 'A', toId: 'B', draft: _factor),
          'POST',
          ApiEndpoints.uomConversionCreate,
          body: {
            'company': 'C1',
            'from_uom': 'A',
            'to_uom': 'B',
            'conversion_type': 'FACTOR',
            'is_active': true,
            'factor': 1000.0,
          },
          ok: conversionJson(id: 'conv-9'),
          expect: (r) => expect((r! as UomConversion).id, 'conv-9'),
        ),
        _case(
          'update',
          (r) => r.update(conversionId, _formula),
          'PATCH',
          ApiEndpoints.uomConversionUpdate(conversionId),
          body: {
            'conversion_type': 'FORMULA',
            'is_active': true,
            'formula': 'x * 2',
            'inverse_formula': 'x / 2',
          },
        ),
        _case(
          'deleteConversion',
          (r) => r.deleteConversion(conversionId),
          'DELETE',
          ApiEndpoints.uomConversionDelete(conversionId),
        ),
      ],
    );

    test('a list without filters sends only the company', () async {
      final harness = RepositoryHarness();
      addTearDown(harness.dispose);
      harness.reply = const FakeResponse(200, emptyPage);

      await UomConversionRepository(
        apiService: harness.api,
      ).fetchConversions(companyId: 'C1');

      expect(harness.last.uri.queryParameters, {'company_id': 'C1'});
    });

    test('a refused rule is reported in the server\'s own words', () async {
      final harness = RepositoryHarness();
      addTearDown(harness.dispose);
      harness.reply = const FakeResponse(400, {
        'error':
            "Validation error: {'non_field_errors': [ErrorDetail(string='A "
            'conversion between these units already exists for this '
            "company.', code='invalid')]}",
      });

      await expectLater(
        UomConversionRepository(
          apiService: harness.api,
        ).create(companyId: 'C1', fromId: 'A', toId: 'B', draft: _factor),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            'A conversion between these units already exists for this '
                'company.',
          ),
        ),
      );
    });
  });
}
