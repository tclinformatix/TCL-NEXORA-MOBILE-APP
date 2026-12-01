import 'package:dio/dio.dart';
import 'package:file_saver/file_saver.dart';
import 'package:intl/intl.dart';

import '../../models/dashboards/approval_center_models.dart';
import '../../models/dashboards/workspace_models.dart';
import '../../models/employee/employee_hierarchy_models.dart';
import '../../services/api_service.dart';
import '../../services/download_manager.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';

/// HTTP client for the Employee Workspace: the caller's own record from HRM's
/// `dashboard/me/` endpoints, and the Approval Center, which has one half on
/// HRM and one on ERP.
class WorkspaceRepository {
  final ApiService _apiService;
  final DownloadManager _downloadManager;

  WorkspaceRepository({
    required ApiService apiService,
    required DownloadManager downloadManager,
  }) : _apiService = apiService,
       _downloadManager = downloadManager;

  Future<Map<String, dynamic>> _get(
    String path, {
    Map<String, dynamic>? query,
    BackendSource backend = BackendSource.hrm,
    required String failure,
  }) async {
    final response = await _apiService.get(
      path,
      queryParams: query,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (_isSuccessful(response.statusCode) && decoded is Map<String, dynamic>) {
      return decoded;
    }
    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? failure,
    );
  }

  /// The analytics endpoints wrap their payload in `{data, computed_at, …}`.
  Future<Map<String, dynamic>> _widget(
    String path, {
    Map<String, dynamic>? query,
    required String failure,
  }) async {
    final body = await _get(path, query: query, failure: failure);
    final data = body['data'];
    return data is Map<String, dynamic> ? data : body;
  }

  static final DateFormat _day = DateFormat('yyyy-MM-dd');

  Future<WorkspaceSummary> fetchSummary() async => WorkspaceSummary.fromJson(
    await _widget(
      ApiEndpoints.workspaceSummary,
      failure: 'Failed to load your workspace',
    ),
  );

  Future<WorkspaceCalendar> fetchCalendar(DateTime month) async =>
      WorkspaceCalendar.fromJson(
        await _widget(
          ApiEndpoints.workspaceCalendar,
          query: {'month': month.month, 'year': month.year},
          failure: 'Failed to load your calendar',
        ),
      );

  Future<List<WorkspaceRequest>> fetchRequests() async =>
      WorkspaceRequest.listFrom(
        await _widget(
          ApiEndpoints.workspaceRequests,
          failure: 'Failed to load your requests',
        ),
      );

  Future<WorkspaceAttendance> fetchAttendance({
    required DateTime from,
    required DateTime to,
  }) async => WorkspaceAttendance.fromJson(
    await _widget(
      ApiEndpoints.workspaceAttendance,
      query: {'date_from': _day.format(from), 'date_to': _day.format(to)},
      failure: 'Failed to load your attendance',
    ),
  );

  Future<WorkspaceLeave> fetchLeave() async => WorkspaceLeave.fromJson(
    await _widget(
      ApiEndpoints.workspaceLeave,
      failure: 'Failed to load your leave',
    ),
  );

  /// The period being worked, or [payPeriodId].
  Future<WorkspacePayForecast> fetchPayForecast({int? payPeriodId}) async =>
      WorkspacePayForecast.fromJson(
        await _widget(
          ApiEndpoints.workspacePayForecast,
          query: payPeriodId == null ? null : {'pay_period_id': payPeriodId},
          failure: 'Failed to load your pay',
        ),
      );

  Future<List<WorkspacePayslip>> fetchPayslips() async =>
      WorkspacePayslip.listFrom(
        await _widget(
          ApiEndpoints.workspacePayslips,
          failure: 'Failed to load your statements',
        ),
      );

  /// The caller's own reporting line, [depth] levels each way.
  Future<({HierarchyGraph graph, String focusId})> fetchOrgGraph({
    int? depth,
  }) async {
    final data = await _widget(
      ApiEndpoints.workspaceOrgGraph,
      query: {'direction': 'both', 'depth': ?depth},
      failure: 'Failed to load your reporting line',
    );
    return (
      graph: HierarchyGraph.fromJson(data),
      focusId: data['focus_employee_id']?.toString() ?? '',
    );
  }

  // ── Approval Center ───────────────────────────────────────────────────────

  Future<List<ApprovalGroup>> fetchApprovalGroups(BackendSource service) async {
    final body = await _get(
      service == BackendSource.erp
          ? ApiEndpoints.approvalSummaryErp
          : ApiEndpoints.approvalSummaryHrm,
      backend: service,
      failure: 'Failed to load approvals',
    );
    final groups = body['groups'];
    return groups is List
        ? groups
              .whereType<Map>()
              .map(
                (row) => ApprovalGroup.fromJson(
                  row.cast<String, dynamic>(),
                  service,
                ),
              )
              .toList()
        : const [];
  }

  /// One page of [group]'s queue, newest request first.
  Future<ApprovalQueuePage> fetchApprovalQueue(
    ApprovalGroup group, {
    required int offset,
    required int limit,
  }) async => ApprovalQueuePage.fromJson(
    await _get(
      group.queuePath,
      query: {'limit': limit, 'offset': offset, 'sort': 'recent'},
      backend: group.service,
      failure: 'Failed to load the approval queue',
    ),
    group.service,
  );

  /// Posts a decision to the endpoint the row carries.
  Future<void> decide(
    ApprovalActions actions, {
    required bool approve,
    required String comments,
  }) async {
    final path = approve ? actions.approvePath : actions.rejectPath;
    if (path == null) {
      throw ApiException(message: 'This item has to be opened to be decided.');
    }
    final data = {'comments': comments};
    final response = actions.method == 'PATCH'
        ? await _apiService.patch(path, data: data, backend: actions.service)
        : await _apiService.post(
            path,
            data: data,
            requiresAuth: true,
            backend: actions.service,
          );
    if (_isSuccessful(response.statusCode)) return;
    final decoded = _apiService.safeDecode(response.data);
    throw ApiException(
      statusCode: response.statusCode,
      message:
          _apiService.extractMessage(decoded) ??
          switch (response.statusCode) {
            403 => 'You are not permitted to act on this item.',
            404 => 'This item no longer exists.',
            _ => 'The action could not be completed.',
          },
    );
  }

  // ── Downloads ─────────────────────────────────────────────────────────────

  /// The caller's own pay statement for a period, as a PDF.
  Future<DownloadResult> downloadPayslip(int payPeriodId) => _download(
    Uri(
      path: ApiEndpoints.workspacePayslipDownload,
      queryParameters: {'pay_period_id': '$payPeriodId', 'file_format': 'pdf'},
    ),
    'My_payslip_$payPeriodId.pdf',
  );

  /// The caller's own attendance report. [period] is `daily`, `weekly`,
  /// `monthly` or `yearly`, the one ending on [date].
  Future<DownloadResult> downloadAttendanceReport({
    required String period,
    required DateTime date,
  }) => _download(
    Uri(
      path: ApiEndpoints.workspaceAttendanceReportDownload,
      queryParameters: {
        'period': period,
        'file_format': 'pdf',
        'date': _day.format(date),
      },
    ),
    'My_${period}_attendance_${_day.format(date)}.pdf',
  );

  Future<DownloadResult> _download(Uri endpoint, String fileName) async {
    try {
      return await _downloadManager.downloadToDownloads(
        url: _apiService.absoluteUrl(
          backend: BackendSource.hrm,
          endpoint: endpoint.toString(),
        ),
        fileName: fileName,
        mimeType: MimeType.pdf,
      );
    } on DioException catch (e) {
      throw ApiException(
        statusCode: e.response?.statusCode,
        message:
            _apiService.extractMessage(
              _apiService.safeDecode(e.response?.data),
            ) ??
            'Download failed',
      );
    }
  }

  bool _isSuccessful(int? status) =>
      status != null && status >= 200 && status < 300;
}
