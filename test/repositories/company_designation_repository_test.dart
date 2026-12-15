import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/businessCompany/company_designation_models.dart';
import 'package:nexora/repositories/businessCompanyRepositories/company_designation_repository.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/utils/api_exception.dart';

class _Call {
  final String method;
  final String endpoint;
  final Map<String, dynamic>? data;
  final Map<String, dynamic>? queryParams;

  _Call(this.method, this.endpoint, this.data, this.queryParams);
}

/// Records each request and answers with a canned response; a request can be
/// made to fail by what it sends or by throwing.
class _RecordingApi extends Fake implements ApiService {
  final List<_Call> calls = [];
  int statusCode = 200;
  dynamic body = const <String, dynamic>{};

  /// Answers the request with this status and body, by the `employee_id` sent.
  final Map<String, ({int status, dynamic body})> byEmployee = {};

  /// Throws (a lost connection) on the request for this `employee_id`.
  String? dropOn;

  _Call get only => calls.single;

  Response<dynamic> _response(String endpoint, int status, dynamic payload) =>
      Response<dynamic>(
        requestOptions: RequestOptions(path: endpoint),
        statusCode: status,
        data: payload,
      );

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
    final employee = data?['employee_id'] as String?;
    if (employee != null && employee == dropOn) {
      throw StateError('connection lost');
    }
    final override = byEmployee[employee];
    return _response(
      endpoint,
      override?.status ?? statusCode,
      override?.body ?? body,
    );
  }

  @override
  Future<Response<dynamic>> get(
    String endpoint, {
    Map<String, dynamic>? queryParams,
    bool requiresAuth = true,
    BackendSource? backend,
    CancelToken? cancelToken,
  }) async {
    calls.add(_Call('GET', endpoint, null, queryParams));
    return _response(endpoint, statusCode, body);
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
    return _response(endpoint, statusCode, body);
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
    return _response(endpoint, statusCode, body);
  }

  @override
  dynamic safeDecode(dynamic body) => body;

  @override
  String? extractMessage(dynamic decoded) =>
      decoded is Map ? decoded['error']?.toString() : null;
}

void main() {
  late _RecordingApi api;
  late CompanyDesignationRepository repository;

  setUp(() {
    api = _RecordingApi();
    repository = CompanyDesignationRepository(apiService: api);
  });

  group('list', () {
    test('sends the company, the filters and the paging', () async {
      api.body = {
        'count': 1,
        'total_pages': 1,
        'current_page': 2,
        'page_size': 10,
        'results': [
          {'id': 1, 'title': 'A', 'company': 1},
        ],
      };

      final result = await repository.fetchDesignations(
        companyId: 7,
        departmentId: 3,
        isManagement: true,
        isExecutive: false,
        search: 'eng',
        page: 2,
        pageSize: 10,
      );

      expect(
        api.only.endpoint,
        '/business_company/company-designation/fetch-all/',
      );
      expect(api.only.queryParams, {
        'company_id': 7,
        'paginated': true,
        'department_id': 3,
        'is_management': true,
        'is_executive': false,
        'search': 'eng',
        'page': 2,
        'page_size': 10,
      });
      expect(result.results.single.title, 'A');
    });

    test('leaves out a filter that is not set', () async {
      api.body = {'results': <dynamic>[]};

      await repository.fetchDesignations(companyId: 7);

      expect(api.only.queryParams, {
        'company_id': 7,
        'paginated': true,
        'page_size': 20,
      });
    });

    test('a refusal carries the backend\'s message', () async {
      api
        ..statusCode = 400
        ..body = {'error': 'Company ID is required.'};

      expect(
        () => repository.fetchDesignations(companyId: 1),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            'Company ID is required.',
          ),
        ),
      );
    });
  });

  group('options', () {
    test('asks for each list by its flag, search and page param', () async {
      api.body = {'departments': <dynamic>[]};

      await repository.fetchOptions(
        companyId: 7,
        lists: {DesignationOptionList.departments},
        search: {DesignationOptionList.departments: 'civ'},
        pageParams: {'departments_page': '3', 'employees_page': '9'},
      );

      expect(api.only.queryParams, {
        'company_id': 7,
        'department': true,
        'department_search': 'civ',
        // Only the requested list's page is forwarded.
        'departments_page': '3',
      });
    });
  });

  group('create', () {
    test('posts the form with its company', () async {
      api.body = {'id': 5, 'title': 'Lead', 'company': 1};

      await repository.createDesignation(
        const CompanyDesignationFormData(
          companyId: 1,
          title: 'Lead',
          designationWeight: 4,
          isManagement: true,
        ),
      );

      expect(
        api.only.endpoint,
        '/business_company/company-designation/create/',
      );
      expect(api.only.data?['company'], 1);
      expect(api.only.data?['designation_weight'], 4);
      expect(api.only.data?['is_management'], true);
    });

    test('bulk create counts what the backend says it created', () async {
      api.body = {
        'message': 'ok',
        'created_designations': [
          {'id': 1},
          {'id': 2},
        ],
      };

      final count = await repository.bulkCreateDesignations(const [
        CompanyDesignationFormData(companyId: 1, title: 'A'),
        CompanyDesignationFormData(companyId: 1, title: 'B'),
      ]);

      expect(count, 2);
      expect(api.only.data?['designations'], hasLength(2));
    });

    test('bulk create falls back to the number sent', () async {
      api.body = {'message': 'ok'};

      final count = await repository.bulkCreateDesignations(const [
        CompanyDesignationFormData(companyId: 1, title: 'A'),
      ]);

      expect(count, 1);
    });
  });

  group('update', () {
    test('patches everything but the company', () async {
      api.body = {'id': 5, 'title': 'Lead', 'company': 1};

      await repository.updateDesignation(
        5,
        const CompanyDesignationFormData(companyId: 1, title: 'Lead'),
      );

      expect(api.only.method, 'PATCH');
      expect(
        api.only.endpoint,
        '/business_company/company-designation/5/update/',
      );
      expect(api.only.data?.containsKey('company'), isFalse);
      expect(api.only.data?['title'], 'Lead');
    });
  });

  group('assign', () {
    test(
      'sends the designation and the employees, and counts the result',
      () async {
        api.body = {
          'message': 'Successfully assigned Lead to 1 employees',
          'updated_employees': [
            {'employee_id': 'EMP-1'},
          ],
          'skipped_employees': [
            {
              'employee_id': 'EMP-2',
              'name': 'Karim',
              'reason': 'Other company',
            },
          ],
        };

        final result = await repository.assignEmployees(
          designationId: 5,
          employeeIds: ['EMP-1', 'EMP-2'],
        );

        expect(
          api.only.endpoint,
          '/business_company/company-designation/bulk-assign/',
        );
        expect(api.only.data, {
          'designation_id': 5,
          'employee_ids': ['EMP-1', 'EMP-2'],
        });
        expect(result.succeeded, 1);
        expect(result.totalRequested, 2);
        expect(result.skipped.single.reason, 'Other company');
      },
    );
  });

  group('remove', () {
    const rahim = DesignationEmployee(employeeId: 'EMP-1', name: 'Rahim');
    const karim = DesignationEmployee(employeeId: 'EMP-2', name: 'Karim');
    const salma = DesignationEmployee(employeeId: 'EMP-3', name: 'Salma');

    test('removes one employee per request, in order', () async {
      final result = await repository.removeEmployees(
        designationId: 5,
        employees: const [rahim, karim, salma],
      );

      expect(api.calls, hasLength(3));
      expect(api.calls.map((c) => c.endpoint).toSet(), {
        '/business_company/company-designation/remove-employee-designation/',
      });
      expect(api.calls.map((c) => c.data), [
        {'employee_id': 'EMP-1', 'designation_id': 5},
        {'employee_id': 'EMP-2', 'designation_id': 5},
        {'employee_id': 'EMP-3', 'designation_id': 5},
      ]);
      expect(result.succeeded, 3);
      expect(result.totalRequested, 3);
      expect(result.hasSkipped, isFalse);
    });

    test('one the server refuses is reported and the rest carry on', () async {
      api.byEmployee['EMP-2'] = (
        status: 400,
        body: {'error': 'Designation does not belong to employee company.'},
      );

      final result = await repository.removeEmployees(
        designationId: 5,
        employees: const [rahim, karim, salma],
      );

      expect(api.calls, hasLength(3));
      expect(result.succeeded, 2);
      expect(result.skipped.single.employeeId, 'EMP-2');
      expect(result.skipped.single.name, 'Karim');
      expect(
        result.skipped.single.reason,
        'Designation does not belong to employee company.',
      );
    });

    test(
      'a lost connection stops the run and names who was not reached',
      () async {
        api.dropOn = 'EMP-2';

        final result = await repository.removeEmployees(
          designationId: 5,
          employees: const [rahim, karim, salma],
        );

        // Rahim went through; Karim hit the failure; Salma was never tried.
        expect(api.calls.map((c) => c.data?['employee_id']), [
          'EMP-1',
          'EMP-2',
        ]);
        expect(result.succeeded, 1);
        expect(result.skipped.map((s) => s.employeeId), ['EMP-2', 'EMP-3']);
        expect(result.skipped.last.reason, contains('Not attempted'));
      },
    );

    test('nobody asked for is nothing sent', () async {
      final result = await repository.removeEmployees(
        designationId: 5,
        employees: const [],
      );

      expect(api.calls, isEmpty);
      expect(result.succeeded, 0);
      expect(result.hasSkipped, isFalse);
    });
  });

  group('delete', () {
    test('a refusal because employees hold it carries the reason', () async {
      api
        ..statusCode = 400
        ..body = {'error': 'This designation cannot be deleted'};

      expect(
        () => repository.deleteDesignation(5),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            'This designation cannot be deleted',
          ),
        ),
      );
    });
  });
}
