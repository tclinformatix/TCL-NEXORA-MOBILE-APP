import 'package:dio/dio.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/repositories/dashboardRepositories/workspace_repository.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/services/download_manager.dart';
import 'package:nexora/utils/api_exception.dart';

typedef _Call = ({
  String method,
  String endpoint,
  Map<String, dynamic>? data,
  Map<String, dynamic>? query,
  BackendSource? backend,
});

class _RecordingApi extends Fake implements ApiService {
  final List<_Call> calls = [];
  int statusCode = 200;
  dynamic body = const <String, dynamic>{};

  Response<dynamic> _record(
    String method,
    String endpoint,
    Map<String, dynamic>? data,
    Map<String, dynamic>? query,
    BackendSource? backend,
  ) {
    calls.add((
      method: method,
      endpoint: endpoint,
      data: data,
      query: query,
      backend: backend,
    ));
    return Response<dynamic>(
      requestOptions: RequestOptions(path: endpoint),
      statusCode: statusCode,
      data: body,
    );
  }

  @override
  Future<Response<dynamic>> get(
    String endpoint, {
    Map<String, dynamic>? queryParams,
    bool requiresAuth = true,
    BackendSource? backend,
    CancelToken? cancelToken,
  }) async => _record('GET', endpoint, null, queryParams, backend);

  @override
  Future<Response<dynamic>> post(
    String endpoint, {
    Map<String, dynamic>? data,
    Map<String, dynamic>? queryParams,
    bool requiresAuth = false,
    BackendSource? backend,
    CancelToken? cancelToken,
  }) async {
    expect(requiresAuth, isTrue, reason: 'post() sends no token otherwise');
    return _record('POST', endpoint, data, queryParams, backend);
  }

  @override
  String absoluteUrl({
    required BackendSource backend,
    required String endpoint,
  }) => 'https://${backend.name}.test/api$endpoint';

  @override
  dynamic safeDecode(dynamic body) => body;

  @override
  String? extractMessage(dynamic decoded) =>
      decoded is Map ? decoded['error']?.toString() : null;
}

class _RecordingDownloads extends Fake implements DownloadManager {
  final List<({String url, String fileName})> asked = [];

  @override
  Future<DownloadResult> downloadToDownloads({
    required String url,
    required String fileName,
    required MimeType mimeType,
    Map<String, dynamic>? headers,
    int? notificationId,
    void Function(int receivedBytes, int totalBytes)? onProgress,
  }) async {
    asked.add((url: url, fileName: fileName));
    return DownloadResult(fileName: fileName, savedPath: fileName);
  }
}

void main() {
  late _RecordingApi api;
  late _RecordingDownloads downloads;
  late WorkspaceRepository repository;

  setUp(() {
    api = _RecordingApi();
    downloads = _RecordingDownloads();
    repository = WorkspaceRepository(
      apiService: api,
      downloadManager: downloads,
    );
  });

  test('a widget payload is read out of its envelope', () async {
    api.body = {
      'data': {
        'balances': {'year': 2026, 'total_available': 12},
      },
      'computed_at': '2026-12-01T00:00:00',
    };

    final leave = await repository.fetchLeave();

    expect(leave.totalAvailable, 12);
    expect(api.calls.single.endpoint, '/dashboard/me/leave/');
    expect(api.calls.single.backend, BackendSource.hrm);
  });

  test('the calendar and attendance send the server\'s parameters', () async {
    await repository.fetchCalendar(DateTime(2026, 2));
    await repository.fetchAttendance(
      from: DateTime(2026, 2),
      to: DateTime(2026, 2, 9),
    );

    expect(api.calls.first.query, {'month': 2, 'year': 2026});
    expect(api.calls.last.query, {
      'date_from': '2026-02-01',
      'date_to': '2026-02-09',
    });
  });

  test('approvals are read from each service, queues from their URL', () async {
    api.body = {
      'total': 1,
      'groups': [
        {
          'key': 'requisition',
          'label': 'Requisition',
          'count': 1,
          'queue_url': '/api/analytics/approvals/queue/?content_type=7',
        },
      ],
    };

    final group = (await repository.fetchApprovalGroups(
      BackendSource.erp,
    )).single;
    await repository.fetchApprovalQueue(group, offset: 5, limit: 5);

    expect(api.calls.first.endpoint, '/analytics/approvals/summary/');
    expect(api.calls.first.backend, BackendSource.erp);
    expect(
      api.calls.last.endpoint,
      '/analytics/approvals/queue/?content_type=7',
    );
    expect(api.calls.last.query, {'limit': 5, 'offset': 5, 'sort': 'recent'});
    expect(api.calls.last.backend, BackendSource.erp);
  });

  test('a query parameter joins one already in the queue URL', () {
    // What Dio does with the two, which the queue read relies on.
    final options = RequestOptions(
      baseUrl: 'https://erp.test/api',
      path: '/analytics/approvals/queue/?content_type=7',
      queryParameters: {'limit': 5},
    );

    expect(options.uri.queryParameters, {'content_type': '7', 'limit': '5'});
  });

  test('a decision posts the comment where the row says', () async {
    // One body that answers both the summary and the queue read.
    api.body = {
      'total': 1,
      'groups': [
        {'key': 'k', 'label': 'l', 'queue_url': '/api/q/'},
      ],
      'rows': [
        {
          'approval_id': 3,
          'title': 'x',
          'actions': {
            'approve':
                '/api/system-manager/signatory-layer-approval/3/approve/',
            'reject': '/api/system-manager/signatory-layer-approval/3/reject/',
          },
        },
      ],
    };
    final group = (await repository.fetchApprovalGroups(
      BackendSource.erp,
    )).single;
    final row = (await repository.fetchApprovalQueue(
      group,
      offset: 0,
      limit: 5,
    )).rows.single;

    await repository.decide(row.actions!, approve: false, comments: 'no');

    final sent = api.calls.last;
    expect(sent.method, 'POST');
    expect(sent.endpoint, '/system-manager/signatory-layer-approval/3/reject/');
    expect(sent.data, {'comments': 'no'});
    expect(sent.backend, BackendSource.erp);

    api
      ..statusCode = 403
      ..body = <String, dynamic>{};
    await expectLater(
      repository.decide(row.actions!, approve: true, comments: ''),
      throwsA(
        isA<ApiException>().having(
          (e) => e.message,
          'message',
          'You are not permitted to act on this item.',
        ),
      ),
    );
  });

  test('downloads are the caller\'s own PDF routes', () async {
    await repository.downloadPayslip(11);
    await repository.downloadAttendanceReport(
      period: 'monthly',
      date: DateTime(2026, 12, 15),
    );

    expect(
      downloads.asked.first.url,
      'https://hrm.test/api/service_payroll/payroll-runs/'
      'export-my-payroll-doc/?pay_period_id=11&file_format=pdf',
    );
    expect(
      downloads.asked.last.url,
      'https://hrm.test/api/employee/employees/download-attendance-report/'
      '?period=monthly&file_format=pdf&date=2026-12-15',
    );
  });
}
