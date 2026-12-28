import 'package:dio/dio.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/utils/api_endpoints.dart';

import 'requisition_fixtures.dart';

Map<String, dynamic> topSheetRowJson({
  required int id,
  String code = 'RMP',
  String name = 'Rampura Tower',
  String? particulars = 'Diesel 100 ltr at 110 = 11,000.',
  String amount = '11000.000',
  String paid = '0.000',
  String? due,
  String? remarks,
  String status = 'SUCCESS',
  bool stale = false,
}) => {
  'id': id,
  'date': '2026-12-10',
  'project': 'p-$id',
  'project_code': code,
  'project_name': name,
  'particulars': particulars,
  'total_requisition_amount': amount,
  'alread_paid_amount': paid,
  'total_requisition_due_amount':
      due ?? '${double.parse(amount) - double.parse(paid)}',
  'remarks': remarks,
  'summary_status': status,
  'is_stale': stale,
};

/// A plain summary, a hand-edited one whose lines changed since, and one
/// written by the template. 14,800 in all, 1,000 of it paid.
List<Map<String, dynamic>> topSheetRowsJson() => [
  topSheetRowJson(id: 1, paid: '1000.000', remarks: 'Urgent delivery'),
  topSheetRowJson(
    id: 2,
    code: 'GLS',
    name: 'Gulshan Heights',
    particulars: 'Office overhead, written by hand.',
    amount: '800.000',
    status: 'MANUAL',
    stale: true,
  ),
  topSheetRowJson(
    id: 3,
    code: 'BNP',
    name: 'Banani Plaza',
    particulars: 'Cement 6 bag at 500 = 3,000.',
    amount: '3000.000',
    status: 'FALLBACK',
  ),
];

Map<String, dynamic> idleJobJson() => {
  'date': '2026-12-10',
  'status': 'SUCCESS',
  'state': 'IDLE',
  'is_running': false,
};

Map<String, dynamic> runningJobJson({
  int done = 1,
  List<int> completed = const [],
  String state = 'RUNNING',
}) => {
  'date': '2026-12-10',
  'status': 'PENDING',
  'state': state,
  'is_running': true,
  'total': 2,
  'items': 4,
  'items_pending': 4,
  'items_done': done,
  'mode': 'cpu',
  'elapsed': 75.0,
  'estimated_seconds': 120,
  'message': '',
  'projects': [
    {'id': 1, 'name': 'Rampura Tower', 'state': 'thinking'},
    {'id': 3, 'name': 'Banani Plaza', 'state': 'queued'},
  ],
  'completed_ids': completed,
};

Map<String, dynamic> finishedJobJson({
  String state = 'SUCCESS',
  String message = '',
  int written = 2,
  int reused = 1,
  int failed = 0,
}) => {
  'date': '2026-12-10',
  'status': 'SUCCESS',
  'state': state,
  'is_running': false,
  'total': written + reused + failed,
  'done': written,
  'skipped': reused,
  'kept': 0,
  'fallback': 0,
  'failed': failed,
  'message': message,
  'completed_ids': [1, 2, 3],
};

Map<String, dynamic> analyticsJson() => {
  'date': '2026-12-10',
  'kpi': {
    'amount': '14800.00',
    'paid': '1000.00',
    'due': '13800.00',
    'settled_pct': 6.8,
    'projects': 3,
    'lines': 5,
    'avg_daily_amount_30d': '10000.00',
  },
  'coverage': {
    'total': 3,
    'summarized': 1,
    'fallback': 1,
    'failed': 1,
    'stale': 1,
    'pending': 0,
  },
  'staging': {
    'lines': 5,
    'partial_lines': 1,
    'requested_value': '16800.00',
    'staged_value': '14800.00',
    'held_back_value': '2000.00',
  },
  'categories': [
    {'key': 'FUEL', 'label': 'Fuel', 'amount': '11000.00', 'lines': 1},
    {'key': 'OVERHEAD', 'label': 'Overhead', 'amount': '3800.00', 'lines': 4},
  ],
  'top_projects': [
    {'project_code': 'RMP', 'label': 'Rampura', 'amount': '11000.00'},
    {'project_code': 'BNP', 'label': 'Banani', 'amount': '3000.00'},
  ],
  'trend': [
    for (var day = 1; day <= 10; day++)
      {
        'date': '2026-12-${day.toString().padLeft(2, '0')}',
        'amount': '${day * 1000}.00',
        'paid': '${day * 100}.00',
        'due': '${day * 900}.00',
        'projects': 1,
      },
  ],
};

/// A day with nothing on it.
Map<String, dynamic> emptyAnalyticsJson() => {
  'date': '2026-12-10',
  'kpi': {'amount': '0.00', 'paid': '0.00', 'due': '0.00'},
  'coverage': {'total': 0},
  'staging': {'lines': 0, 'staged_value': '0.00', 'held_back_value': '0.00'},
  'categories': <dynamic>[],
  'top_projects': <dynamic>[],
  'trend': <dynamic>[],
};

/// The ERP's summarizer endpoints over a top sheet that edits change, plus
/// everything [FakeRequisitionApi] answers.
class FakeSummarizerApi extends FakeRequisitionApi {
  List<Map<String, dynamic>> rows;

  /// Projects with lines but no summary yet.
  int unsummarized;

  /// What each status request answers in turn; the last one repeats.
  List<Map<String, dynamic>> jobs = [idleJobJson()];

  Map<String, dynamic> analytics = analyticsJson();

  /// Answers the static utils with no company.
  bool noCompanies = false;

  FakeSummarizerApi({List<Map<String, dynamic>>? rows, this.unsummarized = 1})
    : rows = rows ?? topSheetRowsJson();

  int get statusCalls => callsTo(ApiEndpoints.topSheetSummarizeStatus).length;

  Map<String, dynamic> _list(Map<String, dynamic> query) {
    final needle = query['search']?.toString().toLowerCase();
    final shown = [
      for (final row in rows)
        if (needle == null ||
            '${row['project_name']} ${row['particulars']}'
                .toLowerCase()
                .contains(needle))
          row,
    ];
    double sum(String key) =>
        shown.fold(0, (total, r) => total + double.parse('${r[key]}'));
    return {
      'results': shown,
      'grand_total_requisition_amount': sum('total_requisition_amount'),
      'grand_already_paid_amount': sum('alread_paid_amount'),
      'grand_total_requisition_due_amount': sum('total_requisition_due_amount'),
      'unsummarized_count': unsummarized,
      'stale_count': shown
          .where(
            (r) => r['is_stale'] == true && r['summary_status'] != 'MANUAL',
          )
          .length,
    };
  }

  dynamic _respond(
    String endpoint,
    Map<String, dynamic>? data,
    Map<String, dynamic> query,
  ) {
    if (endpoint == ApiEndpoints.summarizerUtils) {
      return {
        'companies': [
          if (!noCompanies)
            {'id': 'co-1', 'reference_id': 1, 'company_name': 'Tanvir Ltd'},
        ],
      };
    }
    if (endpoint == ApiEndpoints.topSheetList) return _list(query);
    if (endpoint == ApiEndpoints.topSheetSummarize) {
      return {'task_id': 't-1', 'status': 'QUEUED'};
    }
    if (endpoint == ApiEndpoints.topSheetSummarizeStatus) {
      return jobs.length > 1 ? jobs.removeAt(0) : jobs.first;
    }
    if (endpoint == ApiEndpoints.summarizerAnalytics) return analytics;
    for (final row in rows) {
      final id = '${row['id']}';
      if (endpoint == ApiEndpoints.topSheetRowUpdate(id)) {
        row['particulars'] = data!['particulars'];
        row['remarks'] = data['remarks'];
        row['summary_status'] = 'MANUAL';
        return row;
      }
      if (endpoint == ApiEndpoints.topSheetRowHistory(id)) {
        return {
          'total_changes': 1,
          'history': [
            {
              'id': 'h-1',
              'timestamp': '2026-12-10T09:30:00+06:00',
              'action': 'UPDATE',
              'action_type': 'Update',
              'performed_by': 'Karim Ahmed',
              'summary': 'Updated particulars',
              'changes_made': <dynamic>[],
              'changes_count': 0,
            },
          ],
        };
      }
    }
    return <String, dynamic>{};
  }

  /// Null for endpoints that are not the summarizer's.
  Response<dynamic>? _handle(
    String method,
    String endpoint,
    Map<String, dynamic>? data,
    Map<String, dynamic> query,
  ) {
    if (endpoint != ApiEndpoints.summarizerUtils &&
        !endpoint.startsWith(ApiEndpoints.topSheetBaseUrl)) {
      return null;
    }
    calls.add((method: method, endpoint: endpoint, data: data, query: query));
    final failure = failures[endpoint];
    return Response<dynamic>(
      requestOptions: RequestOptions(path: endpoint),
      statusCode: failure != null ? 400 : 200,
      data: failure != null
          ? {'error': failure}
          : _respond(endpoint, data, query),
    );
  }

  @override
  Future<Response<dynamic>> get(
    String endpoint, {
    Map<String, dynamic>? queryParams,
    bool requiresAuth = true,
    BackendSource? backend,
    CancelToken? cancelToken,
  }) async =>
      _handle('GET', endpoint, null, queryParams ?? const {}) ??
      await super.get(endpoint, queryParams: queryParams);

  @override
  Future<Response<dynamic>> post(
    String endpoint, {
    Map<String, dynamic>? data,
    Map<String, dynamic>? queryParams,
    bool requiresAuth = false,
    BackendSource? backend,
    CancelToken? cancelToken,
  }) async =>
      _handle('POST', endpoint, data, queryParams ?? const {}) ??
      await super.post(endpoint, data: data, queryParams: queryParams);

  @override
  Future<Response<dynamic>> patch(
    String endpoint, {
    Map<String, dynamic>? data,
    Map<String, dynamic>? queryParams,
    bool requiresAuth = true,
    BackendSource? backend,
    CancelToken? cancelToken,
  }) async =>
      _handle('PATCH', endpoint, data, queryParams ?? const {}) ??
      await super.patch(endpoint, data: data, queryParams: queryParams);
}
