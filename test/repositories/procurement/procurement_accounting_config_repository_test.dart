import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/common/erp_utils_models.dart';
import 'package:nexora/models/procurementManagement/procurement_accounting_config_models.dart';
import 'package:nexora/repositories/procurementManagementRepositories/procurement_accounting_config_repository.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:nexora/utils/api_exception.dart';

import '../../helpers/fake_server.dart';
import '../../helpers/procurement_config_fixtures.dart';
import '../../helpers/repository_harness.dart';
import '../../helpers/requisition_report_fixtures.dart' show ownCompanyId;

const _erp = BackendSource.erp;

const _draft = AccountingConfigDraft(
  picks: {
    'default_ap_account': '11',
    'grni_ap_account': '12',
    'rejected_goods_loss_account': '13',
    'purchase_price_variance_account': '14',
    'landed_cost_clearing_account': '15',
    'input_vat_account': '16',
    'ait_payable_account': '17',
    'default_grn_journal': '21',
    'debit_note_journal': '22',
    'vendor_bill_journal': '23',
  },
  tolerance: 5,
);

/// A request to the ERP's procurement accounting config endpoints.
ApiCase<ProcurementAccountingConfigRepository> _case(
  String name,
  Future<Object?> Function(ProcurementAccountingConfigRepository repo) call,
  String method,
  String path, {
  Map<String, Object?>? query,
  Object? body,
  Object? ok = const <String, dynamic>{},
  void Function(Object? result)? expect,
  bool skipRefusal = false,
}) => ApiCase<ProcurementAccountingConfigRepository>(
  name,
  call,
  method: method,
  path: path,
  query: query,
  body: body,
  backend: _erp,
  ok: ok,
  expect: expect,
  skipRefusal: skipRefusal,
);

void main() {
  group('ProcurementAccountingConfigRepository', () {
    testRepository<ProcurementAccountingConfigRepository>(
      (api) => ProcurementAccountingConfigRepository(apiService: api),
      [
        _case(
          'fetchConfig',
          (r) => r.fetchConfig('C1'),
          'GET',
          ApiEndpoints.procurementConfigGet,
          query: {'company_id': 'C1'},
          ok: configJson(),
          // A refusal is "not set up yet", tested below.
          skipRefusal: true,
          expect: (record) {
            final config = record as AccountingConfigRecord;
            expect(config.id, configId);
            expect(
              config.picks['default_ap_account']?.label,
              '1.01.001 - GR-IR Clearing',
            );
            expect(
              config.picks['default_grn_journal']?.label,
              'GRN Journal (PURCHASE)',
            );
            expect(config.priceTolerance, '5.000');
          },
        ),
        _case(
          'save',
          (r) => r.save(companyId: '7', draft: _draft),
          'POST',
          ApiEndpoints.procurementConfigSet,
          // Ids go as text, a number-like company as a number, an empty
          // optional account as null, the tolerance to three decimals.
          body: {
            'company': 7,
            'default_ap_account': '11',
            'grni_ap_account': '12',
            'employee_purchase_account': null,
            'other_po_charges_account': null,
            'purchase_returns_account': null,
            'default_grn_journal': '21',
            'price_tolerance_percentage': '5.000',
          },
          ok: configJson(),
          expect: (record) =>
              expect((record as AccountingConfigRecord).id, configId),
        ),
        _case(
          'save for a company with a UUID',
          (r) => r.save(companyId: ownCompanyId, draft: _draft),
          'POST',
          ApiEndpoints.procurementConfigSet,
          body: {'company': ownCompanyId},
          ok: configJson(),
        ),
        _case(
          'fetchStatic',
          (r) => r.fetchStatic(ApiEndpoints.procurementConfigUtils),
          'GET',
          ApiEndpoints.procurementConfigUtils,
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
          'fetchUtilsPage of the accounts',
          (r) => r.fetchUtilsPage<ErpOption>(
            endpoint: ApiEndpoints.procurementConfigUtils,
            key: 'accounts',
            companyId: 'C1',
            parse: (json) =>
                ErpOption(id: '${json['id']}', label: '${json['name']}'),
            searchText: (option) => option.label,
            search: 'Payable',
          ),
          'GET',
          ApiEndpoints.procurementConfigUtils,
          query: {
            'company_id': 'C1',
            'accounts': 'true',
            'accounts_search': 'Payable',
          },
          ok: {
            'accounts': {
              'count': 1,
              'next': null,
              'results': [configAccounts[1]],
            },
          },
          expect: (page) => expect((page as dynamic).results, hasLength(1)),
        ),
        _case(
          'fetchUtilsPage of the journals',
          (r) => r.fetchUtilsPage<ErpOption>(
            endpoint: ApiEndpoints.procurementConfigUtils,
            key: 'journal',
            companyId: 'C1',
            parse: (json) =>
                ErpOption(id: '${json['id']}', label: '${json['name']}'),
            searchText: (option) => option.label,
          ),
          'GET',
          ApiEndpoints.procurementConfigUtils,
          query: {'company_id': 'C1', 'journal': 'true'},
          ok: {
            'journal': {'count': 3, 'next': null, 'results': configJournals},
          },
          expect: (page) => expect((page as dynamic).results, hasLength(3)),
        ),
        _case(
          'fetchHistory',
          (r) => r.fetchHistory(
            ApiEndpoints.procurementConfigHistoryById(configId),
          ),
          'GET',
          ApiEndpoints.procurementConfigHistoryById(configId),
          ok: historyOk,
        ),
        _case(
          'fetchHistory of every change',
          (r) => r.fetchHistory(ApiEndpoints.procurementConfigHistory),
          'GET',
          ApiEndpoints.procurementConfigHistory,
          ok: historyOk,
        ),
      ],
    );

    group('fetchConfig of a company with none', () {
      late RepositoryHarness harness;
      late ProcurementAccountingConfigRepository repo;

      setUp(() {
        harness = RepositoryHarness();
        repo = ProcurementAccountingConfigRepository(apiService: harness.api);
      });
      tearDown(() => harness.dispose());

      test('a 400, which is how the server says so, is no configuration', () {
        harness.reply = const FakeResponse(400, serverRefusal);
        expect(repo.fetchConfig('C1'), completion(isNull));
      });

      test('a 404 is no configuration either', () {
        harness.reply = const FakeResponse(404, serverRefusal);
        expect(repo.fetchConfig('C1'), completion(isNull));
      });

      test('any other failure is thrown, with the server\'s words', () {
        harness.reply = const FakeResponse(500, serverRefusal);
        expect(
          repo.fetchConfig('C1'),
          throwsA(
            isA<ApiException>().having((e) => e.statusCode, 'status', 500),
          ),
        );
      });
    });
  });
}
