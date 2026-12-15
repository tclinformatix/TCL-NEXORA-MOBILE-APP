import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/repositories/erpSignatoryRepositories/erp_signatory_approvals_repository.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/utils/api_exception.dart';

class _Call {
  final String method;
  final String endpoint;
  final Map<String, dynamic>? data;
  final Map<String, dynamic>? queryParams;
  final BackendSource? backend;

  _Call(this.method, this.endpoint, this.data, this.queryParams, this.backend);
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
  Future<Response<dynamic>> post(
    String endpoint, {
    Map<String, dynamic>? data,
    Map<String, dynamic>? queryParams,
    bool requiresAuth = false,
    BackendSource? backend,
    CancelToken? cancelToken,
  }) async {
    calls.add(_Call('POST', endpoint, data, queryParams, backend));
    return _response(endpoint);
  }

  @override
  Future<Response<dynamic>> get(
    String endpoint, {
    Map<String, dynamic>? queryParams,
    bool requiresAuth = true,
    BackendSource? backend,
    CancelToken? cancelToken,
  }) async {
    calls.add(_Call('GET', endpoint, null, queryParams, backend));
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
  late ErpSignatoryApprovalsRepository repository;

  setUp(() {
    api = _RecordingApi();
    repository = ErpSignatoryApprovalsRepository(apiService: api);
  });

  group('approve and reject', () {
    test('an ERP record is decided on the ERP host, at ERP\'s route', () async {
      await repository.approve('1600', 'looks good');

      expect(
        api.only.endpoint,
        '/system-manager/signatory-layer-approval/1600/approve/',
      );
      expect(api.only.backend, BackendSource.erp);
      expect(api.only.data, {'comments': 'looks good'});
    });

    test(
      'an HRM record goes to HRM\'s bridge, not to a route HRM lacks',
      () async {
        await repository.approve(
          '1600',
          'ok',
          backendOverride: BackendSource.hrm,
        );

        expect(api.only.endpoint, '/signatory/1600/approve/');
        expect(api.only.backend, BackendSource.hrm);
        expect(api.only.data, {'comments': 'ok'});
      },
    );

    test('rejects the same way on each host', () async {
      await repository.reject('7', 'no');
      await repository.reject('8', 'no', backendOverride: BackendSource.hrm);

      expect(
        api.calls[0].endpoint,
        '/system-manager/signatory-layer-approval/7/reject/',
      );
      expect(api.calls[0].backend, BackendSource.erp);
      expect(api.calls[1].endpoint, '/signatory/8/reject/');
      expect(api.calls[1].backend, BackendSource.hrm);
    });

    test(
      'a repository built for HRM decides on HRM without being told',
      () async {
        final hrmRepository = ErpSignatoryApprovalsRepository(
          apiService: api,
          backend: BackendSource.hrm,
        );

        await hrmRepository.approve('5', '');

        expect(api.only.endpoint, '/signatory/5/approve/');
      },
    );
  });

  group('override', () {
    test('ERP finds the task by content type and id alone', () async {
      await repository.overrideApprove(
        '36',
        'b2f1c3',
        'urgent',
        taskType: 'journalentry',
      );

      expect(
        api.only.endpoint,
        '/system-manager/signatory-layer-approval/override-approve/',
      );
      expect(api.only.backend, BackendSource.erp);
      expect(api.only.data, {
        'task_content_type_id': '36',
        'task_object_id': 'b2f1c3',
        'comments': 'urgent',
      });
    });

    test(
      'HRM also names the workflow, which it needs to find the task',
      () async {
        await repository.overrideApprove(
          '355',
          '105',
          'urgent',
          backendOverride: BackendSource.hrm,
          taskType: 'salary_advance',
        );

        expect(api.only.endpoint, '/signatory/override-approve/');
        expect(api.only.backend, BackendSource.hrm);
        expect(api.only.data, {
          'task_content_type_id': '355',
          'task_object_id': '105',
          'comments': 'urgent',
          'task_type': 'salary_advance',
        });
      },
    );

    test('override reject is the mirror image on each host', () async {
      await repository.overrideReject('36', 'abc', 'no');
      await repository.overrideReject(
        '355',
        '105',
        'no',
        backendOverride: BackendSource.hrm,
        taskType: 'salary_advance',
      );

      expect(
        api.calls[0].endpoint,
        '/system-manager/signatory-layer-approval/override-reject/',
      );
      expect(api.calls[0].data, isNot(contains('task_type')));
      expect(api.calls[1].endpoint, '/signatory/override-reject/');
      expect(api.calls[1].data?['task_type'], 'salary_advance');
    });
  });

  group('content types', () {
    test(
      'the content-type lookup is ERP\'s, which is the only one with it',
      () async {
        api.body = [
          {'id': 36, 'model_name': 'journalentry'},
        ];

        final types = await repository.getTaskContentTypes(
          modelName: 'journalentry',
        );

        expect(types.single.id, '36');
        expect(api.only.backend, BackendSource.erp);
        expect(api.only.queryParams, {'model_name': 'journalentry'});
      },
    );
  });

  group('failures', () {
    test('surface the server\'s own message', () async {
      api.statusCode = 400;
      api.body = {'error': 'Comment is required'};

      await expectLater(
        repository.reject('7', ''),
        throwsA(
          isA<ApiException>()
              .having((e) => e.message, 'message', 'Comment is required')
              .having((e) => e.statusCode, 'statusCode', 400),
        ),
      );
    });

    test('fall back to a plain message when the body says nothing', () async {
      api.statusCode = 500;
      api.body = null;

      await expectLater(
        repository.approve('7', '', backendOverride: BackendSource.hrm),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            'Failed to approve',
          ),
        ),
      );
    });
  });
}
