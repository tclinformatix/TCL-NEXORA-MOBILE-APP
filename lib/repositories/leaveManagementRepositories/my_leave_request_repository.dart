import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:file_saver/file_saver.dart';

import '../../models/leaveManagement/employee_leave_management_models.dart';
import '../../models/leaveManagement/my_leave_request_models.dart';
import '../../services/api_service.dart';
import '../../services/download_manager.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import '../../utils/pagination_utils.dart';
import 'leave_multipart_request.dart';

/// HTTP client for the self-service My Leave Requests endpoints. The response
/// shapes match Employee Leave Management's, so the models are shared — only
/// the endpoints (and the absence of any employee/location scoping) differ.
class MyLeaveRequestRepository {
  final ApiService _apiService;
  final DownloadManager _downloadManager;
  final BackendSource backend;

  MyLeaveRequestRepository({
    required ApiService apiService,
    required DownloadManager downloadManager,
    this.backend = BackendSource.hrm,
  }) : _apiService = apiService,
       _downloadManager = downloadManager;

  Future<MyLeaveRequestUtilsResponse> fetchUtils({
    bool staticData = false,
    int? companyId,
    bool leave = false,
    String? leaveSearch,
    Map<String, dynamic>? leavePageParams,
  }) async {
    final params = <String, dynamic>{
      ...?leavePageParams,
      if (staticData) 'static': true,
      if (companyId != null) 'company_id': companyId,
      if (leave) 'leave': true,
      if (leaveSearch != null && leaveSearch.isNotEmpty)
        'leave_search': leaveSearch,
    };

    final response = await _apiService.get(
      ApiEndpoints.myLeaveRequestUtils,
      queryParams: params.isEmpty ? null : params,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);

    if (_isSuccessful(response.statusCode)) {
      return MyLeaveRequestUtilsResponse.fromJson(
        decoded is Map<String, dynamic> ? decoded : const {},
      );
    }
    throw ApiException(
      statusCode: response.statusCode,
      message:
          _apiService.extractMessage(decoded) ??
          'Failed to fetch leave request options',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<EmployeeLeaveRequestListResponse> fetchLeaveRequests({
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
      ApiEndpoints.myLeaveRequestFetch,
      queryParams: {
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
          'Failed to fetch your leave requests',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<EmployeeLeaveRequestDetailModel> fetchDetail(
    int leaveRequestId,
  ) async {
    final response = await _apiService.get(
      ApiEndpoints.myLeaveRequestDetail(leaveRequestId.toString()),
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

  Future<EmployeeLeavePolicyBreakdownModel> fetchPolicyBreakdown({
    required int companyId,
    required int leavePolicyId,
  }) async {
    final response = await _apiService.get(
      ApiEndpoints.myLeaveRequestPolicyBreakdown,
      queryParams: {'company_id': companyId, 'leave_policy_id': leavePolicyId},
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
    required String leaveStartDate,
    required String leaveEndDate,
    int? leaveRequestId,
  }) async {
    final response = await _apiService.get(
      ApiEndpoints.myLeaveRequestPreview,
      queryParams: {
        'leave_policy_id': leavePolicyId,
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
    required int leavePolicyId,
    required String leaveStartDate,
    required String leaveEndDate,
    required String leaveReason,
    List<PlatformFile> documents = const [],
  }) async {
    final response = documents.isEmpty
        ? await _apiService.post(
            ApiEndpoints.myLeaveRequestCreate,
            data: {
              'leave_policy': leavePolicyId,
              'leave_start_date': leaveStartDate,
              'leave_end_date': leaveEndDate,
              'leave_reason': leaveReason,
              'documents': [],
            },
            requiresAuth: true,
            backend: backend,
          )
        : await _sendMultipart(
            endpoint: ApiEndpoints.myLeaveRequestCreate,
            fields: {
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
    required int leavePolicyId,
    required String leaveStartDate,
    required String leaveEndDate,
    required String leaveReason,
    List<int> removedDocumentIds = const [],
    List<PlatformFile> newDocuments = const [],
  }) async {
    final endpoint = ApiEndpoints.myLeaveRequestUpdate(
      leaveRequestId.toString(),
    );
    final response = newDocuments.isEmpty
        ? await _apiService.patch(
            endpoint,
            data: {
              'leave_policy': leavePolicyId,
              'leave_start_date': leaveStartDate,
              'leave_end_date': leaveEndDate,
              'leave_reason': leaveReason,
              'documents': [],
              'removed_docs': removedDocumentIds,
            },
            requiresAuth: true,
            backend: backend,
          )
        : await _sendMultipart(
            endpoint: endpoint,
            fields: {
              'leave_policy': leavePolicyId.toString(),
              'leave_start_date': leaveStartDate,
              'leave_end_date': leaveEndDate,
              'leave_reason': leaveReason,
            },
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
      ApiEndpoints.myLeaveRequestCancel(leaveRequestId.toString()),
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

  Future<DownloadResult> downloadLeaveRequestPdf(int leaveRequestId) async {
    final url = _apiService.absoluteUrl(
      backend: backend,
      endpoint: ApiEndpoints.myLeaveRequestExport(leaveRequestId.toString()),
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

  /// Leave balances for the signed-in employee. The doc lists only `year` as a
  /// query param; `company_id` is sent too because the tab is filtered by
  /// company (harmless if the backend ignores it).
  Future<List<MyLeaveBalanceModel>> fetchLeaveBalances({
    int? year,
    int? companyId,
  }) async {
    final response = await _apiService.get(
      ApiEndpoints.myLeaveRequestLeaveBalance,
      queryParams: {
        if (year != null) 'year': year,
        if (companyId != null) 'company_id': companyId,
      },
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);

    if (_isSuccessful(response.statusCode)) {
      return MyLeaveBalanceModel.listFromJson(decoded);
    }
    throw ApiException(
      statusCode: response.statusCode,
      message:
          _apiService.extractMessage(decoded) ??
          'Failed to fetch leave balances',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<Response<dynamic>> _sendMultipart({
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
