import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:file_saver/file_saver.dart';

import '../../models/audit_history_models.dart';
import '../../models/leaveManagement/employee_leave_management_models.dart';
import '../../services/api_service.dart';
import '../../services/download_manager.dart';
import '../../utils/api_endpoints.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../utils/api_exception.dart';
import '../../utils/pagination_utils.dart';
import 'leave_multipart_request.dart';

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
    CancelToken? cancelToken,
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
      cancelToken: cancelToken,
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
      data: {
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

  Future<EmployeeLeaveRequestDetailModel> fetchDetail(
    int leaveRequestId,
  ) async {
    final response = await _apiService.get(
      ApiEndpoints.employeeLeaveManagementDetail(leaveRequestId.toString()),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);

    if (_isSuccessful(response.statusCode)) {
      return EmployeeLeaveRequestDetailModel.fromJson(
        decoded is Map<String, dynamic> ? decoded : const {},
      );
    }
    throw ApiException(
      statusCode: response.statusCode,
      message:
          _apiService.extractMessage(decoded) ??
          'Failed to fetch leave request details',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<UtilsPaginatedList<EmployeeLeaveEligiblePolicyModel>>
  fetchEligiblePolicies({
    required int companyId,
    required String employeeId,
  }) async {
    final response = await _apiService.get(
      ApiEndpoints.employeeLeaveManagementEligiblePolicies,
      queryParams: {'company_id': companyId, 'employee_id': employeeId},
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);

    if (_isSuccessful(response.statusCode)) {
      final raw = decoded is Map<String, dynamic> ? decoded['leave'] : null;
      return UtilsPaginatedList.fromJson(
        raw,
        EmployeeLeaveEligiblePolicyModel.fromJson,
      );
    }
    throw ApiException(
      statusCode: response.statusCode,
      message:
          _apiService.extractMessage(decoded) ??
          'Failed to fetch eligible leave policies',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<EmployeeLeavePolicyBreakdownModel> fetchPolicyBreakdown({
    required int companyId,
    required int leavePolicyId,
    required String employeeId,
  }) async {
    final response = await _apiService.get(
      ApiEndpoints.employeeLeaveManagementPolicyBreakdown,
      queryParams: {
        'company_id': companyId,
        'leave_policy_id': leavePolicyId,
        'employee_id': employeeId,
      },
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);

    if (_isSuccessful(response.statusCode)) {
      return EmployeeLeavePolicyBreakdownModel.fromJson(
        decoded is Map<String, dynamic> ? decoded : const {},
      );
    }
    throw ApiException(
      statusCode: response.statusCode,
      message:
          _apiService.extractMessage(decoded) ??
          'Failed to fetch leave policy breakdown',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<EmployeeLeaveRequestPreviewModel> fetchPreview({
    required int leavePolicyId,
    required String employeeId,
    required String leaveStartDate,
    required String leaveEndDate,
    int? leaveRequestId,
  }) async {
    final response = await _apiService.get(
      ApiEndpoints.employeeLeaveManagementPreview,
      queryParams: {
        'leave_policy_id': leavePolicyId,
        'employee_id': employeeId,
        'leave_start_date': leaveStartDate,
        'leave_end_date': leaveEndDate,
        if (leaveRequestId != null) 'leave_request_id': leaveRequestId,
      },
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);

    if (_isSuccessful(response.statusCode)) {
      return EmployeeLeaveRequestPreviewModel.fromJson(
        decoded is Map<String, dynamic> ? decoded : const {},
      );
    }
    throw ApiException(
      statusCode: response.statusCode,
      message:
          _apiService.extractMessage(decoded) ??
          'Failed to fetch leave request preview',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<EmployeeLeaveRequestDetailModel> createLeaveRequest({
    required String employeeId,
    required int leavePolicyId,
    required String leaveStartDate,
    required String leaveEndDate,
    required String leaveReason,
    List<PlatformFile> documents = const [],
  }) async {
    final response = documents.isEmpty
        ? await _apiService.post(
            ApiEndpoints.employeeLeaveManagementCreate,
            data: {
              'employee': employeeId,
              'leave_policy': leavePolicyId,
              'leave_start_date': leaveStartDate,
              'leave_end_date': leaveEndDate,
              'leave_reason': leaveReason,
              'documents': [],
            },
            requiresAuth: true,
            backend: backend,
          )
        : await _postMultipart(
            endpoint: ApiEndpoints.employeeLeaveManagementCreate,
            fields: {
              'employee': employeeId,
              'leave_policy': leavePolicyId.toString(),
              'leave_start_date': leaveStartDate,
              'leave_end_date': leaveEndDate,
              'leave_reason': leaveReason,
            },
            documents: documents,
          );
    final decoded = _apiService.safeDecode(response.data);

    if (_isSuccessful(response.statusCode)) {
      return EmployeeLeaveRequestDetailModel.fromJson(
        decoded is Map<String, dynamic> ? decoded : const {},
      );
    }
    throw ApiException(
      statusCode: response.statusCode,
      message:
          _apiService.extractMessage(decoded) ??
          'Failed to create leave request',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<EmployeeLeaveRequestDetailModel> updateLeaveRequest({
    required int leaveRequestId,
    required String employeeId,
    required int leavePolicyId,
    required String leaveStartDate,
    required String leaveEndDate,
    required String leaveReason,
    List<int> removedDocumentIds = const [],
    List<PlatformFile> newDocuments = const [],
  }) async {
    final fields = {
      'employee': employeeId,
      'leave_policy': leavePolicyId.toString(),
      'leave_start_date': leaveStartDate,
      'leave_end_date': leaveEndDate,
      'leave_reason': leaveReason,
    };

    final response = newDocuments.isEmpty
        ? await _apiService.patch(
            ApiEndpoints.employeeLeaveManagementUpdate(
              leaveRequestId.toString(),
            ),
            data: {
              'employee': employeeId,
              'leave_policy': leavePolicyId,
              'leave_start_date': leaveStartDate,
              'leave_end_date': leaveEndDate,
              'leave_reason': leaveReason,
              if (removedDocumentIds.isNotEmpty)
                'removed_docs': removedDocumentIds,
            },
            requiresAuth: true,
            backend: backend,
          )
        : await _postMultipart(
            endpoint: ApiEndpoints.employeeLeaveManagementUpdate(
              leaveRequestId.toString(),
            ),
            fields: fields,
            documents: newDocuments,
            removedDocumentIds: removedDocumentIds,
            method: 'PATCH',
          );
    final decoded = _apiService.safeDecode(response.data);

    if (_isSuccessful(response.statusCode)) {
      return EmployeeLeaveRequestDetailModel.fromJson(
        decoded is Map<String, dynamic> ? decoded : const {},
      );
    }
    throw ApiException(
      statusCode: response.statusCode,
      message:
          _apiService.extractMessage(decoded) ??
          'Failed to update leave request',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<EmployeeLeaveRequestDetailModel> cancelLeaveRequest(
    int leaveRequestId,
  ) async {
    final response = await _apiService.patch(
      ApiEndpoints.employeeLeaveManagementCancel(leaveRequestId.toString()),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);

    if (_isSuccessful(response.statusCode)) {
      return EmployeeLeaveRequestDetailModel.fromJson(
        decoded is Map<String, dynamic> ? decoded : const {},
      );
    }
    throw ApiException(
      statusCode: response.statusCode,
      message:
          _apiService.extractMessage(decoded) ??
          'Failed to cancel leave request',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  /// Approve, reject or override one signatory row of a request's chain, and
  /// return the server's confirmation message, if it sent one.
  ///
  /// [approvalId] is the row's `approval_id` - not the leave request's id. The
  /// backend keeps "Approved" as the comment only when none is sent at all, so a
  /// blank approval comment is sent as that rather than as an empty string.
  Future<String?> decideApproval({
    required int approvalId,
    required EmployeeLeaveApprovalAction action,
    required String comments,
  }) async {
    final id = approvalId.toString();
    final endpoint = switch (action) {
      EmployeeLeaveApprovalAction.approve =>
        ApiEndpoints.employeeLeaveManagementApprove(id),
      EmployeeLeaveApprovalAction.reject =>
        ApiEndpoints.employeeLeaveManagementReject(id),
      EmployeeLeaveApprovalAction.overrideApprove =>
        ApiEndpoints.employeeLeaveManagementOverrideApprove(id),
      EmployeeLeaveApprovalAction.overrideReject =>
        ApiEndpoints.employeeLeaveManagementOverrideReject(id),
    };
    final approving =
        action == EmployeeLeaveApprovalAction.approve ||
        action == EmployeeLeaveApprovalAction.overrideApprove;
    final trimmed = comments.trim();

    final response = await _apiService.post(
      endpoint,
      data: <String, dynamic>{
        'comments': trimmed.isEmpty && approving ? 'Approved' : trimmed,
      },
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);

    if (_isSuccessful(response.statusCode)) {
      return decoded is Map<String, dynamic>
          ? decoded['message']?.toString()
          : null;
    }
    throw ApiException(
      statusCode: response.statusCode,
      message:
          _apiService.extractMessage(decoded) ??
          switch (action) {
            EmployeeLeaveApprovalAction.approve =>
              'Failed to approve leave request',
            EmployeeLeaveApprovalAction.reject =>
              'Failed to reject leave request',
            EmployeeLeaveApprovalAction.overrideApprove =>
              'Failed to override approve leave request',
            EmployeeLeaveApprovalAction.overrideReject =>
              'Failed to override reject leave request',
          },
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<DownloadResult> downloadLeaveRequestPdf(int leaveRequestId) async {
    final url = _apiService.absoluteUrl(
      backend: backend,
      endpoint: ApiEndpoints.employeeLeaveManagementDownloadPdf(
        leaveRequestId.toString(),
      ),
    );
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    try {
      return await _downloadManager.downloadToDownloads(
        url: url,
        fileName: 'leave_request_${leaveRequestId}_$timestamp.pdf',
        mimeType: MimeType.pdf,
      );
    } on DioException catch (error) {
      final decoded = _apiService.safeDecode(error.response?.data);
      throw ApiException(
        statusCode: error.response?.statusCode,
        message:
            _apiService.extractMessage(decoded) ??
            'Failed to download leave request PDF',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<Response<dynamic>> _postMultipart({
    required String endpoint,
    required Map<String, String> fields,
    required List<PlatformFile> documents,
    List<int> removedDocumentIds = const [],
    String method = 'POST',
  }) {
    return sendLeaveMultipart(
      apiService: _apiService,
      backend: backend,
      endpoint: endpoint,
      fields: fields,
      documents: documents,
      removedDocumentIds: removedDocumentIds,
      method: method,
    );
  }

  bool _isSuccessful(int? statusCode) =>
      statusCode != null && statusCode >= 200 && statusCode < 300;
}
