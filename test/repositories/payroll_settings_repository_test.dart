import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/repositories/payrollRepositories/attendance_pay_rule_repository.dart';
import 'package:nexora/repositories/payrollRepositories/payroll_disbursement_settings_repository.dart';
import 'package:nexora/repositories/payrollRepositories/payroll_settings_repository.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/utils/api_exception.dart';

import '../helpers/payroll_settings_fixtures.dart';

class _Call {
  final String method;
  final String endpoint;
  final Map<String, dynamic>? data;
  final Map<String, dynamic>? queryParams;

  _Call(this.method, this.endpoint, this.data, this.queryParams);
}

/// Records each request and answers with a canned response.
class _RecordingApi extends Fake implements ApiService {
  final List<_Call> calls = [];
  int statusCode = 200;
  dynamic body = const <String, dynamic>{};

  _Call get only => calls.single;

  Response<dynamic> _response(String endpoint) => Response<dynamic>(
    requestOptions: RequestOptions(path: endpoint),
    statusCode: statusCode,
    data: body,
  );

  @override
  Future<Response<dynamic>> get(
    String endpoint, {
    Map<String, dynamic>? queryParams,
    bool requiresAuth = true,
    BackendSource? backend,
    CancelToken? cancelToken,
  }) async {
    calls.add(_Call('GET', endpoint, null, queryParams));
    return _response(endpoint);
  }

  @override
  Future<Response<dynamic>> post(
    String endpoint, {
    Map<String, dynamic>? data,
    Map<String, dynamic>? queryParams,
    bool requiresAuth = false,
    BackendSource? backend,
    CancelToken? cancelToken,
  }) async {
    calls.add(_Call('POST', endpoint, data, queryParams));
    return _response(endpoint);
  }

  @override
  Future<Response<dynamic>> patch(
    String endpoint, {
    Map<String, dynamic>? data,
    Map<String, dynamic>? queryParams,
    bool requiresAuth = false,
    BackendSource? backend,
    CancelToken? cancelToken,
  }) async {
    calls.add(_Call('PATCH', endpoint, data, queryParams));
    return _response(endpoint);
  }

  @override
  Future<Response<dynamic>> delete(
    String endpoint, {
    Map<String, dynamic>? queryParams,
    bool requiresAuth = true,
    BackendSource? backend,
    CancelToken? cancelToken,
  }) async {
    calls.add(_Call('DELETE', endpoint, null, queryParams));
    return _response(endpoint);
  }

  @override
  dynamic safeDecode(dynamic body) => body;

  @override
  String? extractMessage(dynamic decoded) =>
      decoded is Map ? decoded['error']?.toString() : null;
}

void main() {
  late _RecordingApi api;

  setUp(() => api = _RecordingApi());

  group('PayrollSettingsRepository', () {
    late PayrollSettingsRepository repository;

    setUp(() => repository = PayrollSettingsRepository(apiService: api));

    test('reads the company\'s settings', () async {
      api.body = payrollSettingsJson();

      final settings = await repository.fetchSettings(companyId: 7);

      expect(
        api.only.endpoint,
        '/service_payroll/payroll-settings/company-payroll-settings/',
      );
      expect(api.only.queryParams, {'company_id': 7});
      expect(settings!.id, 5);
    });

    test('a 404 is "not configured"', () async {
      api.statusCode = 404;
      api.body = {'error': 'Payroll settings not found'};

      expect(await repository.fetchSettings(companyId: 7), isNull);
    });

    test(
      'so is the 500 the backend gives an unconfigured company (an unhandled '
      'DoesNotExist, an HTML page)',
      () async {
        api.statusCode = 500;
        api.body = '<!doctype html><title>Server Error (500)</title>';

        expect(await repository.fetchSettings(companyId: 7), isNull);
      },
    );

    test('but a failure that carries a message is a real one', () async {
      api.statusCode = 400;
      api.body = {'error': 'Company ID is required'};

      expect(
        repository.fetchSettings(companyId: 7),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            'Company ID is required',
          ),
        ),
      );
    });

    test('a 5xx that carries a message is a real failure too', () async {
      api.statusCode = 500;
      api.body = {'error': 'Database is down'};

      expect(
        repository.fetchSettings(companyId: 7),
        throwsA(isA<ApiException>()),
      );
    });

    test('create posts the body and update patches it by id', () async {
      api.body = payrollSettingsJson();

      await repository.createSettings({'company': 7});
      await repository.updateSettings('5', {'company': 7, 'currency': 'USD'});

      expect(api.calls[0].method, 'POST');
      expect(
        api.calls[0].endpoint,
        '/service_payroll/payroll-settings/create/',
      );
      expect(api.calls[0].data, {'company': 7});
      expect(api.calls[1].method, 'PATCH');
      expect(
        api.calls[1].endpoint,
        '/service_payroll/payroll-settings/5/update/',
      );
      expect(api.calls[1].data, {'company': 7, 'currency': 'USD'});
    });

    test('a serializer\'s field errors become the message', () async {
      api.statusCode = 400;
      api.body = {
        'round_tax': [
          'Round tax cannot be enabled when auto tax calculation is disabled.',
        ],
      };

      expect(
        repository.updateSettings('5', {}),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            'Round tax cannot be enabled when auto tax calculation is disabled.',
          ),
        ),
      );
    });

    test('delete answers 204 with no body', () async {
      api.statusCode = 204;
      api.body = null;

      expect(await repository.deleteSettings('5'), isNull);
      expect(api.only.method, 'DELETE');
      expect(api.only.endpoint, '/service_payroll/payroll-settings/5/delete/');
    });
  });

  group('PayrollDisbursementSettingsRepository', () {
    late PayrollDisbursementSettingsRepository repository;

    setUp(
      () => repository = PayrollDisbursementSettingsRepository(apiService: api),
    );

    test(
      'an unconfigured company reads back as defaults without an id',
      () async {
        api.body = disbursementSettingsJson(id: null);

        final settings = await repository.fetchSettings(companyId: 7);

        expect(
          api.only.endpoint,
          '/service_payroll/payroll/disbursement-settings/',
        );
        expect(settings.id, isNull);
        expect(settings.configured, isFalse);
      },
    );

    test('saving without an id creates', () async {
      api.body = disbursementSettingsJson();

      await repository.saveSettings(id: null, body: {'company': 7});

      expect(api.only.method, 'POST');
      expect(
        api.only.endpoint,
        '/service_payroll/payroll/disbursement-settings/create/',
      );
    });

    test('saving with the id the read handed back updates', () async {
      api.body = disbursementSettingsJson();

      await repository.saveSettings(id: 3, body: {'company': 7});

      expect(api.only.method, 'PATCH');
      expect(
        api.only.endpoint,
        '/service_payroll/payroll/disbursement-settings/3/update/',
      );
    });

    test('the ERP accounts come from the payroll run proxies', () async {
      api.body = {
        'bank_accounts': [bankAccountJson()],
      };
      final banks = await repository.fetchErpBankAccounts(companyId: 7);

      api.calls.clear();
      api.body = {
        'cash_accounts': [
          {'id': 'cash-1', 'code': 'C1', 'name': 'Petty Cash'},
        ],
      };
      final cash = await repository.fetchErpCashAccounts(companyId: 7);

      expect(banks.single.id, 'bank-1');
      expect(cash.single.name, 'Petty Cash');
      expect(
        api.only.endpoint,
        '/service_payroll/payroll-runs/erp-cash-accounts/',
      );
    });

    test('a refused bank account list is an error with its message', () async {
      api.statusCode = 403;
      api.body = {'error': 'You do not have permission'};

      expect(
        repository.fetchErpBankAccounts(companyId: 7),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            'You do not have permission',
          ),
        ),
      );
    });
  });

  group('AttendancePayRuleRepository', () {
    late AttendancePayRuleRepository repository;

    setUp(() => repository = AttendancePayRuleRepository(apiService: api));

    test('the list sends only the filters that are set', () async {
      api.body = [attendancePayRuleJson(id: 1)];

      final rules = await repository.fetchRules(
        companyId: 7,
        status: 'late',
        locationId: 4,
        isActive: false,
        search: 'half',
      );

      expect(
        api.only.endpoint,
        '/service_payroll/payroll-settings/attendance-rules/',
      );
      expect(api.only.queryParams, {
        'company_id': 7,
        'status': 'late',
        'location_id': 4,
        'is_active': false,
        'search': 'half',
      });
      expect(rules.single.id, 1);
    });

    test('a bare company asks for the whole set', () async {
      api.body = <dynamic>[];

      await repository.fetchRules(companyId: 7);

      expect(api.only.queryParams, {'company_id': 7});
    });

    test('the preview sends the employee and the pay period', () async {
      api.body = {
        'employee_id': 'TCL10125',
        'pay_period': 'October 2026',
        'daily_wage': '1666.67',
        'total': '0',
      };

      final result = await repository.fetchPreview(
        employeeId: 'TCL10125',
        payPeriodId: 21,
      );

      expect(
        api.only.endpoint,
        '/service_payroll/payroll-settings/attendance-rules/preview/',
      );
      expect(api.only.queryParams, {
        'employee_id': 'TCL10125',
        'pay_period_id': 21,
      });
      expect(result.lineItems, isEmpty);
    });

    test('delete returns the API\'s own explanation', () async {
      api.body = {'success': 'Rule deleted. This status is now paid in full.'};

      expect(
        await repository.deleteRule('2'),
        'Rule deleted. This status is now paid in full.',
      );
    });

    test('the scope pickers forward only their own page cursor', () async {
      api.body = {
        'locations': {
          'count': 1,
          'next': null,
          'results': [
            {'id': 4, 'name': 'Ashulia Plant'},
          ],
        },
      };

      final page = await repository.fetchLocationOptions(
        companyId: 7,
        search: 'ash',
        pageParams: {
          'locations_page': '2',
          'location_search': 'ash',
          'company_id': '7',
        },
      );

      expect(api.only.queryParams, {
        'company_id': 7,
        'location': true,
        'location_search': 'ash',
        'locations_page': '2',
      });
      expect(page!.results.single.label, 'Ashulia Plant');
    });

    test('a failed picker request is null, not an exception', () async {
      api.statusCode = 500;
      api.body = {'error': 'boom'};

      expect(await repository.fetchLocationOptions(companyId: 7), isNull);
      expect(await repository.fetchEmployeeOptions(companyId: 7), isNull);
      expect(await repository.fetchPayPeriodOptions(companyId: 7), isNull);
    });
  });
}
