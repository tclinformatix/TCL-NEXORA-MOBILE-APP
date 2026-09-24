import 'package:dio/dio.dart';
import 'package:file_saver/file_saver.dart';

import '../../models/audit_history_models.dart';
import '../../models/leaveManagement/employee_leave_management_models.dart';
import '../../services/api_service.dart';
import '../../services/download_manager.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import '../../utils/pagination_utils.dart';

class EmployeeLeaveManagementRepository {
  final ApiService _apiService;
  final DownloadManager _downloadManager;
  final BackendSource backend;

  EmployeeLeaveManagementRepository({
    required ApiService apiService,
    required DownloadManager downloadManager,
    this.backend = BackendSource.hrm,
  }) : _apiService = apiService,
       _downloadManager = downloadManager;

  Future<EmployeeLeaveUtilsResponse> fetchUtils({
    bool staticData = false,
    int? companyId,
    bool location = false,
    String? locationSearch,
    List<int> locationIds = const [],
    Map<String, dynamic>? locationPageParams,
    bool employee = false,
    String? employeeSearch,
    Map<String, dynamic>? employeePageParams,
    bool leave = false,
    String? leaveSearch,
    Map<String, dynamic>? leavePageParams,
  }) async {
    final params = <String, dynamic>{
      ...?locationPageParams,
      ...?employeePageParams,
      ...?leavePageParams,
      if (staticData) 'static': true,
      if (companyId != null) 'company_id': companyId,
      if (location) 'location': true,
      if (locationSearch != null && locationSearch.isNotEmpty)
        'location_search': locationSearch,
      if (locationIds.isNotEmpty) 'location_ids': locationIds,
      if (employee) 'employee': true,
      if (employeeSearch != null && employeeSearch.isNotEmpty)
        'employee_search': employeeSearch,
      if (leave) 'leave': true,
      if (leaveSearch != null && leaveSearch.isNotEmpty)
        'leave_search': leaveSearch,
    };

    final response = await _apiService.get(
      ApiEndpoints.employeeLeaveManagementUtils,
      queryParams: params.isEmpty ? null : params,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);

    if (_isSuccessful(response.statusCode)) {
      return EmployeeLeaveUtilsResponse.fromJson(
        decoded is Map<String, dynamic> ? decoded : const {},
      );
    }
    throw ApiException(
      statusCode: response.statusCode,
      message:
          _apiService.extractMessage(decoded) ??
          'Failed to fetch employee leave options',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<EmployeeLeaveRequestListResponse> fetchLeaveRequests({
    int? companyId,
    List<int> locationIds = const [],
    String? employeeId,
    int? leavePolicyId,
    String? status,
    String? startDate,
    String? endDate,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    String? search,
  }) async {
    final response = await _apiService.get(
      ApiEndpoints.employeeLeaveManagementFetch,
      queryParams: {
        if (companyId != null) 'company_id': companyId,
        if (locationIds.isNotEmpty) 'location_ids': locationIds,
        if (employeeId != null && employeeId.isNotEmpty)
          'employee_id': employeeId,
        if (leavePolicyId != null) 'leave_policy_id': leavePolicyId,
        if (status != null && status.isNotEmpty) 'status': status,
        if (startDate != null && startDate.isNotEmpty) 'start_date': startDate,
        if (endDate != null && endDate.isNotEmpty) 'end_date': endDate,
        if (page != null) 'page': page,
        'page_size': pageSize,
        if (search != null && search.isNotEmpty) 'search': search,
      },
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);

    if (_isSuccessful(response.statusCode)) {
      return EmployeeLeaveRequestListResponse.fromJson(
        decoded is Map<String, dynamic> ? decoded : const {},
      );
    }
    throw ApiException(
      statusCode: response.statusCode,
      message:
          _apiService.extractMessage(decoded) ??
          'Failed to fetch employee leave requests',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<EmployeeLeaveBulkActionResult> performBulkAction({
    required EmployeeLeaveBulkAction action,
    required List<int> leaveRequestIds,
    String? comments,
  }) async {
    final response = await _apiService.post(
      ApiEndpoints.employeeLeaveManagementBulkAction,
      {
        'action': action.apiValue,
        'leave_request_ids': leaveRequestIds,
        if (comments != null && comments.trim().isNotEmpty)
          'comments': comments.trim(),
      },
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);

    if (_isSuccessful(response.statusCode)) {
      return EmployeeLeaveBulkActionResult.fromJson(
        decoded is Map<String, dynamic> ? decoded : const {},
      );
    }
    throw ApiException(
      statusCode: response.statusCode,
      message:
          _apiService.extractMessage(decoded) ??
          'Failed to ${action.apiValue} the selected leave requests',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<AuditHistoryByIdResponse<EmployeeLeaveHistoryByIdData>>
  fetchHistoryById(int leaveRequestId) async {
    final response = await _apiService.get(
      ApiEndpoints.employeeLeaveManagementHistoryById(
        leaveRequestId.toString(),
      ),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);

    if (_isSuccessful(response.statusCode)) {
      if (decoded is! Map<String, dynamic>) {
        throw ApiException(
          statusCode: response.statusCode,
          message: 'Invalid employee leave history response',
        );
      }
      return AuditHistoryByIdResponse.fromJson(
        json: decoded,
        moduleDataParser: EmployeeLeaveHistoryByIdData.fromJson,
      );
    }
    throw ApiException(
      statusCode: response.statusCode,
      message:
          _apiService.extractMessage(decoded) ??
          'Failed to fetch employee leave history',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  String buildLeaveSummaryUrl({
    required int companyId,
    String? selectedDate,
    String? startDate,
    String? endDate,
    String? leaveStatus,
    List<int> locationIds = const [],
  }) {
    final queryParameters = <String, dynamic>{
      'company_id': companyId.toString(),
      if (selectedDate != null && selectedDate.isNotEmpty)
        'selected_date': selectedDate,
      if ((selectedDate == null || selectedDate.isEmpty) &&
          startDate != null &&
          startDate.isNotEmpty)
        'start_date': startDate,
      if ((selectedDate == null || selectedDate.isEmpty) &&
          endDate != null &&
          endDate.isNotEmpty)
        'end_date': endDate,
      if (leaveStatus != null && leaveStatus.isNotEmpty)
        'leave_status': leaveStatus,
      if (locationIds.isNotEmpty)
        'location_ids': locationIds.map((id) => id.toString()).toList(),
    };
    final endpoint = Uri(
      path: ApiEndpoints.employeeLeaveManagementDownloadSummary,
      queryParameters: queryParameters,
    ).toString();
    return _apiService.absoluteUrl(backend: backend, endpoint: endpoint);
  }

  Future<DownloadResult> downloadLeaveSummary({
    required int companyId,
    String? selectedDate,
    String? startDate,
    String? endDate,
    String? leaveStatus,
    List<int> locationIds = const [],
  }) async {
    final url = buildLeaveSummaryUrl(
      companyId: companyId,
      selectedDate: selectedDate,
      startDate: startDate,
      endDate: endDate,
      leaveStatus: leaveStatus,
      locationIds: locationIds,
    );
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    try {
      return await _downloadManager.downloadToDownloads(
        url: url,
        fileName: 'employee_leave_request_summary_$timestamp.pdf',
        mimeType: MimeType.pdf,
      );
    } on DioException catch (error) {
      final decoded = _apiService.safeDecode(error.response?.data);
      throw ApiException(
        statusCode: error.response?.statusCode,
        message:
            _apiService.extractMessage(decoded) ??
            'Failed to download leave request summary',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  bool _isSuccessful(int? statusCode) =>
      statusCode != null && statusCode >= 200 && statusCode < 300;
}
