import 'package:dio/dio.dart';
import 'package:file_saver/file_saver.dart';

import '../../models/attendance/attendance_report_edit_models.dart';
import '../../models/attendance/manual_attendance_models.dart';
import '../../services/api_service.dart';
import '../../services/download_manager.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import '../../utils/pagination_utils.dart';

class ManualAttendanceRepository {
  final ApiService _apiService;
  final DownloadManager _downloadManager;
  final BackendSource backend;

  ManualAttendanceRepository({
    required ApiService apiService,
    required DownloadManager downloadManager,
    this.backend = BackendSource.hrm,
  }) : _apiService = apiService,
       _downloadManager = downloadManager;

  /// Fetches `GET /manual-attendance/utils/`. Each optional flag/param only
  /// contributes the corresponding data to the response.
  ///
  /// [pageParams], when provided (typically
  /// `UtilsPaginatedList.nextPageQueryParams` from a previous page), are
  /// merged in verbatim to request the next page of a paginated sub-list
  /// without hardcoding its page-param name.
  Future<ManualAttendanceUtilsResponse> fetchUtils({
    bool static_ = false,
    int? companyId,
    bool location = false,
    bool department = false,
    bool employee = false,
    bool leave = false,
    int? locationId,
    int? departmentId,
    String? date,
    String? locationSearch,
    String? departmentSearch,
    String? employeeSearch,
    String? leaveSearch,
    Map<String, dynamic>? pageParams,
  }) async {
    final params = <String, dynamic>{
      if (static_) 'static': true,
      if (companyId != null) 'company_id': companyId,
      if (location) 'location': true,
      if (department) 'department': true,
      if (employee) 'employee': true,
      if (leave) 'leave': true,
      if (locationId != null) 'location_id': locationId,
      // The bulk-update form's employee list is date-dependent (which
      // employees have a record to update on the chosen day), so a `date`
      // is passed on every employee fetch there.
      if (date != null && date.isNotEmpty) 'date': date,
      // `department_id` isn't in the utils doc's listed params, but it's the
      // natural analog of `location_id` (the `list-employees` endpoint takes
      // it) — used to scope the employee list by department in the bulk
      // update form. Harmlessly ignored by the backend if unsupported.
      if (departmentId != null) 'department_id': departmentId,
      if (locationSearch != null && locationSearch.isNotEmpty)
        'location_search': locationSearch,
      if (departmentSearch != null && departmentSearch.isNotEmpty)
        'department_search': departmentSearch,
      if (employeeSearch != null && employeeSearch.isNotEmpty)
        'employee_search': employeeSearch,
      if (leaveSearch != null && leaveSearch.isNotEmpty)
        'leave_search': leaveSearch,
      ...?pageParams,
    };

    final response = await _apiService.get(
      ApiEndpoints.manualAttendanceUtils,
      queryParams: params.isEmpty ? null : params,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (_isOk(response.statusCode)) {
      return ManualAttendanceUtilsResponse.fromJson(
        decoded is Map<String, dynamic> ? decoded : {},
      );
    }
    throw ApiException(
      statusCode: response.statusCode,
      message:
          _apiService.extractMessage(decoded) ??
          'Failed to fetch manual attendance utils',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<ManualAttendanceListResponseModel> fetchList({
    int? companyId,
    int? locationId,
    int? departmentId,
    String? employeeId,
    String? status,
    required String date,
    String? search,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    final params = <String, dynamic>{
      if (companyId != null) 'company_id': companyId,
      if (locationId != null) 'location_id': locationId,
      if (departmentId != null) 'department_id': departmentId,
      if (employeeId != null && employeeId.isNotEmpty)
        'employee_id': employeeId,
      if (status != null && status.isNotEmpty) 'status': status,
      'date': date,
      if (search != null && search.isNotEmpty) 'search': search,
      if (page != null) 'page': page,
      'page_size': pageSize,
    };

    final response = await _apiService.get(
      ApiEndpoints.manualAttendanceList,
      queryParams: params,
      requiresAuth: true,
      backend: backend,
      cancelToken: cancelToken,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (_isOk(response.statusCode)) {
      return ManualAttendanceListResponseModel.fromJson(
        decoded is Map<String, dynamic> ? decoded : {},
      );
    }
    throw ApiException(
      statusCode: response.statusCode,
      message:
          _apiService.extractMessage(decoded) ??
          'Failed to fetch manual attendance list',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<String?> createAttendance(Map<String, dynamic> data) async {
    final response = await _apiService.post(
      ApiEndpoints.manualAttendanceCreate,
      data: data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (_isOk(response.statusCode)) {
      return _apiService.extractMessage(decoded);
    }
    throw ApiException(
      statusCode: response.statusCode,
      message:
          _apiService.extractMessage(decoded) ??
          'Failed to create attendance record',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<String?> updateAttendance(Map<String, dynamic> data) async {
    final response = await _apiService.patch(
      ApiEndpoints.manualAttendanceUpdate,
      data: data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (_isOk(response.statusCode)) {
      return _apiService.extractMessage(decoded);
    }
    throw ApiException(
      statusCode: response.statusCode,
      message:
          _apiService.extractMessage(decoded) ??
          'Failed to update attendance record',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<ManualAttendanceBulkUpdateResult> bulkUpdate(
    Map<String, dynamic> data,
  ) async {
    final response = await _apiService.patch(
      ApiEndpoints.manualAttendanceBulkUpdate,
      data: data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (_isOk(response.statusCode)) {
      return ManualAttendanceBulkUpdateResult.fromJson(
        decoded is Map<String, dynamic> ? decoded : {},
      );
    }
    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? 'Bulk update failed',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  /// Saves several days of one employee, each with its own values, all or
  /// nothing. A refusal's `details` carry `errors: [{date, error}]` when it is
  /// about particular days.
  Future<ReportAttendanceSaveResult> employeeBulkSave({
    required String employeeId,
    required int companyId,
    required String remarks,
    required List<Map<String, dynamic>> rows,
  }) async {
    final response = await _apiService.patch(
      ApiEndpoints.manualAttendanceEmployeeBulkSave,
      data: {
        'employee_id': employeeId,
        'company_id': companyId,
        'remarks': remarks,
        'rows': rows,
      },
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (_isOk(response.statusCode)) {
      return ReportAttendanceSaveResult.fromJson(
        decoded is Map<String, dynamic> ? decoded : {},
      );
    }
    final failedDays = decoded is Map<String, dynamic>
        ? reportRowErrors(decoded).length
        : 0;
    throw ApiException(
      statusCode: response.statusCode,
      message:
          _apiService.extractMessage(decoded) ??
          (failedDays > 0
              ? 'Nothing was saved: $failedDays day(s) have errors'
              : 'Failed to save attendance'),
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  String buildTemplateDownloadUrl({required int companyId}) {
    final endpoint = Uri(
      path: ApiEndpoints.manualAttendanceDownloadTemplate,
      queryParameters: {'company_id': companyId.toString()},
    ).toString();
    return _apiService.absoluteUrl(backend: backend, endpoint: endpoint);
  }

  Future<DownloadResult?> downloadTemplate({required int companyId}) async {
    final url = buildTemplateDownloadUrl(companyId: companyId);
    final ts = DateTime.now().millisecondsSinceEpoch;
    try {
      return await _downloadManager.downloadToDownloads(
        url: url,
        fileName: 'manual_attendance_template_$ts.xlsx',
        mimeType: MimeType.microsoftExcel,
      );
    } on DioException catch (e) {
      throw ApiException(
        statusCode: e.response?.statusCode,
        message:
            _apiService.extractMessage(
              _apiService.safeDecode(e.response?.data),
            ) ??
            'Failed to download template',
        details: e.response?.data,
      );
    }
  }

  Future<ManualAttendanceBulkUploadResult> bulkUpload({
    required int companyId,
    required MultipartFile file,
  }) async {
    final url = _apiService.absoluteUrl(
      backend: backend,
      endpoint: ApiEndpoints.manualAttendanceBulkUpload,
    );

    final form = FormData.fromMap({
      'company_id': companyId.toString(),
      'file': file,
    });

    final response = await _apiService.dio.post<dynamic>(
      url,
      data: form,
      options: Options(
        contentType: 'multipart/form-data',
        extra: const {'requiresAuth': true},
      ),
    );

    final decoded = _apiService.safeDecode(response.data);

    if (_isOk(response.statusCode)) {
      return ManualAttendanceBulkUploadResult.fromJson(
        decoded is Map<String, dynamic> ? decoded : {},
      );
    }
    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? 'Bulk upload failed',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  bool _isOk(int? code) => code != null && code >= 200 && code < 300;
}
