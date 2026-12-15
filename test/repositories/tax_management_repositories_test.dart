import 'package:dio/dio.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/payroll/manual_tax_models.dart';
import 'package:nexora/repositories/payrollRepositories/manual_tax_repository.dart';
import 'package:nexora/repositories/payrollRepositories/tax_bracket_repository.dart';
import 'package:nexora/repositories/payrollRepositories/tax_summary_repository.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/services/download_manager.dart';
import 'package:nexora/utils/api_exception.dart';

import '../helpers/tax_management_fixtures.dart';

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
  String absoluteUrl({
    required BackendSource backend,
    required String endpoint,
  }) => 'https://api.test/api$endpoint';

  @override
  dynamic safeDecode(dynamic body) => body;

  @override
  String? extractMessage(dynamic decoded) =>
      decoded is Map ? decoded['error']?.toString() : null;
}

class _FakeDownloads extends Fake implements DownloadManager {
  final List<({String url, String fileName, MimeType mime})> requests = [];

  @override
  Future<DownloadResult> downloadToDownloads({
    required String url,
    required String fileName,
    required MimeType mimeType,
    Map<String, dynamic>? headers,
    int? notificationId,
    void Function(int receivedBytes, int totalBytes)? onProgress,
  }) async {
    requests.add((url: url, fileName: fileName, mime: mimeType));
    return DownloadResult(fileName: fileName, savedPath: '/tmp/$fileName');
  }
}

void main() {
  late _RecordingApi api;

  setUp(() => api = _RecordingApi());

  group('TaxBracketRepository', () {
    late TaxBracketRepository repository;

    setUp(() => repository = TaxBracketRepository(apiService: api));

    test('asks for the companies', () async {
      api.body = {
        'companies': [
          {'id': 7, 'name': 'Tanvir'},
        ],
      };

      final utils = await repository.fetchUtils();

      expect(api.only.endpoint, '/service_payroll/tax-brackets/utils/');
      expect(api.only.queryParams, {'static': true});
      expect(utils.companies.single.id, 7);
    });

    test(
      'lists a company\'s brackets, sending only the filters in use',
      () async {
        api.body = {'count': 0, 'results': <dynamic>[]};

        await repository.fetchBrackets(
          companyId: 7,
          gender: 'female',
          search: 'rest',
          page: 2,
        );

        expect(api.only.endpoint, '/service_payroll/tax-brackets/fetch-all/');
        expect(api.only.queryParams, {
          'company_id': 7,
          'gender': 'female',
          'search': 'rest',
          'page': 2,
          'page_size': 20,
        });
      },
    );

    test('no gender or search is not sent', () async {
      api.body = {'results': <dynamic>[]};

      await repository.fetchBrackets(companyId: 7, search: '');

      expect(api.only.queryParams, {'company_id': 7, 'page_size': 20});
    });

    test('creates, updates and deletes by id', () async {
      api.body = taxBracketJson(id: 4);
      await repository.createBracket({'bracket_name': 'x'});
      await repository.updateBracket(4, {'bracket_name': 'y'});
      api.body = <String, dynamic>{};
      await repository.deleteBracket(4);

      expect(api.calls.map((c) => '${c.method} ${c.endpoint}'), [
        'POST /service_payroll/tax-brackets/create/',
        'PATCH /service_payroll/tax-brackets/4/update/',
        'DELETE /service_payroll/tax-brackets/4/delete/',
      ]);
      expect(api.calls.first.data, {'bracket_name': 'x'});
    });

    test('a refusal carries the server\'s message', () async {
      api.statusCode = 400;
      api.body = {'error': 'Failed to create tax bracket: overlaps'};

      expect(
        repository.createBracket({}),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'status', 400)
              .having((e) => e.message, 'message', contains('overlaps')),
        ),
      );
    });
  });

  group('ManualTaxRepository', () {
    late ManualTaxRepository repository;

    setUp(() => repository = ManualTaxRepository(apiService: api));

    test('lists with every filter that is set', () async {
      api.body = {'results': <dynamic>[]};

      await repository.fetchManualTaxes(
        companyId: 7,
        locationId: 1,
        departmentId: 10,
        designationId: 20,
        employeeId: 'EMP-001',
        search: 'amin',
      );

      expect(api.only.endpoint, '/service_payroll/manual-tax/fetch-all/');
      expect(api.only.queryParams, {
        'company_id': 7,
        'location_id': 1,
        'department_id': 10,
        'designation_id': 20,
        'employee_id': 'EMP-001',
        'search': 'amin',
        'page_size': 20,
      });
    });

    test('asks for several pickers in one call', () async {
      api.body = <String, dynamic>{};

      await repository.fetchOptions(
        companyId: 7,
        kinds: {ManualTaxOptionKind.department, ManualTaxOptionKind.employee},
        locationId: 1,
        search: 'ignored with two lists',
      );

      expect(api.only.endpoint, '/service_payroll/manual-tax/utils/');
      expect(api.only.queryParams, {
        'company_id': 7,
        'department': true,
        'employee': true,
        'location_id': 1,
      });
    });

    test('a search or page applies to the one list asked for', () async {
      api.body = <String, dynamic>{};

      await repository.fetchOptions(
        companyId: 7,
        kinds: {ManualTaxOptionKind.employee},
        search: 'rina',
        pageParams: {'employees_page': '2', 'other_page': '9'},
      );

      expect(api.only.queryParams, {
        'company_id': 7,
        'employee': true,
        'employee_search': 'rina',
        'employees_page': '2',
      });
    });

    test('create, update and delete', () async {
      await repository.createManualTax({
        'company': 7,
        'employee': 'EMP-001',
        'amount': '10.00',
      });
      await repository.updateManualTax(3, {'amount': '20.00'});
      await repository.deleteManualTax(3);

      expect(api.calls.map((c) => '${c.method} ${c.endpoint}'), [
        'POST /service_payroll/manual-tax/create/',
        'PATCH /service_payroll/manual-tax/3/update/',
        'DELETE /service_payroll/manual-tax/3/delete/',
      ]);
    });
  });

  group('TaxSummaryRepository', () {
    late _FakeDownloads downloads;
    late TaxSummaryRepository repository;

    setUp(() {
      downloads = _FakeDownloads();
      repository = TaxSummaryRepository(
        apiService: api,
        downloadManager: downloads,
      );
    });

    test('lists a company\'s runs with the fiscal range', () async {
      api.body = {'results': <dynamic>[]};

      await repository.fetchPayrollRuns(
        companyId: 7,
        locationId: 2,
        fiscalStart: '2026-07-01',
        fiscalEnd: '2027-06-30',
        search: 'oct',
      );

      expect(api.only.endpoint, '/service_payroll/tax/fetch-all/');
      expect(api.only.queryParams, {
        'company_id': 7,
        'location_id': 2,
        'fiscal_start_year': '2026-07-01',
        'fiscal_end_year': '2027-06-30',
        'search': 'oct',
        'page_size': 20,
      });
    });

    test('the location picker sends only the page cursor it owns', () async {
      api.body = {
        'locations': {
          'count': 1,
          'next': null,
          'results': [
            {'id': 1, 'name': 'Dhaka'},
          ],
        },
      };

      final page = await repository.fetchLocationOptions(
        companyId: 7,
        search: 'dh',
        pageParams: {'locations_page': '2', 'x': '1'},
      );

      expect(api.only.queryParams, {
        'company_id': 7,
        'location': true,
        'location_search': 'dh',
        'locations_page': '2',
      });
      expect(page.results.single.label, 'Dhaka');
    });

    test(
      'reads a run, its employees and one employee by the ids the API takes',
      () async {
        api.body = runSummaryJson();
        await repository.fetchPayrollRunSummary(2);
        api.body = employeesWithTaxJson();
        await repository.fetchEmployeesWithTax(2);
        api.body = employeeDetailsJson();
        await repository.fetchEmployeeTaxDetails(
          runId: 2,
          employeeId: 'EMP-001',
        );

        expect(
          api.calls[0].endpoint,
          '/service_payroll/tax/2/payroll-run-summary/',
        );
        expect(
          api.calls[1].endpoint,
          '/service_payroll/tax/employee-with-tax/',
        );
        expect(api.calls[1].queryParams, {'payroll_run_id': 2});
        expect(
          api.calls[2].endpoint,
          '/service_payroll/tax/employee-tax-details/',
        );
        expect(api.calls[2].queryParams, {
          'payroll_run_id': 2,
          'employee_id': 'EMP-001',
        });
      },
    );

    test(
      'the backend\'s empty fiscal-year body is an all-zero summary',
      () async {
        api.body = null;

        final summary = await repository.fetchFiscalYearSummary(
          companyId: 7,
          fiscalStart: '2026-07-01',
          fiscalEnd: '2027-06-30',
        );

        expect(summary.runsCount, 0);
        expect(summary.totalTaxDeducted, 0);
        expect(summary.startDate, DateTime(2026, 7, 1));
      },
    );

    test(
      'every export carries the company (the backend refuses without it)',
      () {
        final fiscal = Uri.parse(
          repository.buildFiscalYearExportUrl(
            companyId: 7,
            fiscalStart: '2026-07-01',
            fiscalEnd: '2027-06-30',
            format: TaxExportFormat.excel,
          ),
        );
        final run = Uri.parse(
          repository.buildPayrollRunExportUrl(
            companyId: 7,
            runId: 2,
            format: TaxExportFormat.pdf,
            includeEmployees: true,
          ),
        );
        final employee = Uri.parse(
          repository.buildEmployeeExportUrl(
            companyId: 7,
            runId: 2,
            employeeId: 'EMP-001',
            format: TaxExportFormat.pdf,
          ),
        );

        expect(
          fiscal.path,
          '/api/service_payroll/tax/export-fiscal-year-summary/',
        );
        expect(fiscal.queryParameters, {
          'company_id': '7',
          'fiscal_start_year': '2026-07-01',
          'fiscal_end_year': '2027-06-30',
          'export_format': 'excel',
        });
        expect(
          run.path,
          '/api/service_payroll/tax/2/export-payroll-run-summary/',
        );
        expect(run.queryParameters, {
          'company_id': '7',
          'export_format': 'pdf',
          'include_employees': 'true',
        });
        expect(
          employee.path,
          '/api/service_payroll/tax/export-employee-tax-details/',
        );
        expect(employee.queryParameters, {
          'company_id': '7',
          'payroll_run_id': '2',
          'employee_id': 'EMP-001',
          'export_format': 'pdf',
        });
      },
    );

    test('a download is named for its format', () async {
      await repository.download(
        url: 'u',
        name: 'tax_run',
        format: TaxExportFormat.excel,
      );
      await repository.download(
        url: 'u',
        name: 'tax_run',
        format: TaxExportFormat.pdf,
      );

      expect(downloads.requests[0].fileName, matches(r'^tax_run_\d+\.xlsx$'));
      expect(downloads.requests[0].mime, MimeType.microsoftExcel);
      expect(downloads.requests[1].fileName, matches(r'^tax_run_\d+\.pdf$'));
      expect(downloads.requests[1].mime, MimeType.pdf);
    });
  });
}
