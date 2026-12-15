import 'package:dio/dio.dart';
import 'package:file_saver/file_saver.dart';
import 'package:intl/intl.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/services/download_manager.dart';

import '../../models/attendance/attendance_records_models.dart';
import '../../models/audit_history_models.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import '../../utils/pagination_utils.dart';

enum AttendanceRecordType {
  daily,
  weekly,
  monthly,
  dailyPdf,
  weeklyPdf,
  monthlyPdf,
  customRangePdf,
  dailyExcel,
  weeklyExcel,
  monthlyExcel,
  customRangeExcel,
}

enum CompanyReportType {
  dailyPdf,
  dailyExcel,
  monthlySummaryPdf,
  monthlySummaryExcel,
  monthlyCalendarPdf,
  monthlyCalendarExcel,
  customRangePdf,
  customRangeExcel,
}

class AttendanceRecordRepository {
  final ApiService _apiService;
  final DownloadManager _downloadManager;
  final BackendSource backend;

  /// Where the employee report routes (`employee-daily-report/`…) are mounted
  /// when it is not the attendance records router: the employee router has the
  /// same routes, guarded by its own permission feature.
  final String? employeeReportsBaseUrl;

  AttendanceRecordRepository({
    required ApiService apiService,
    required DownloadManager downloadManager,
    this.backend = BackendSource.hrm,
    this.employeeReportsBaseUrl,
  }) : _apiService = apiService,
       _downloadManager = downloadManager;

  String _reportPath(String path) => employeeReportsBaseUrl == null
      ? path
      : path.replaceFirst(
          ApiEndpoints.attendanceRecordsBaseUrl,
          employeeReportsBaseUrl!,
        );

  String buildAttendanceReportUrl({
    required AttendanceRecordType type,
    required int companyId,
    required String employeeId,
    DateTime? attendanceReportDate,
    DateTime? attendanceReportDateFrom,
    DateTime? attendanceReportDateTo,
  }) {
    if (type == AttendanceRecordType.customRangePdf ||
        type == AttendanceRecordType.customRangeExcel) {
      if (attendanceReportDateFrom == null || attendanceReportDateTo == null) {
        throw Exception(
          'Attendance report date from and to must be provided for custom range reports',
        );
      }
    } else if (attendanceReportDate == null) {
      throw Exception(
        'Attendance report date must be provided for non-custom range reports',
      );
    }

    final String basePath;

    switch (type) {
      case AttendanceRecordType.daily:
        basePath = ApiEndpoints.attendanceEmployeeDailyReport;
        break;
      case AttendanceRecordType.weekly:
        basePath = ApiEndpoints.attendanceEmployeeWeeklyReport;
        break;
      case AttendanceRecordType.monthly:
        basePath = ApiEndpoints.attendanceEmployeeMonthlyReport;
        break;
      case AttendanceRecordType.dailyPdf:
        basePath = ApiEndpoints.attendanceEmployeeDailyPdf;
        break;
      case AttendanceRecordType.weeklyPdf:
        basePath = ApiEndpoints.attendanceEmployeeWeeklyPdf;
        break;
      case AttendanceRecordType.monthlyPdf:
        basePath = ApiEndpoints.attendanceEmployeeMonthlyPdf;
        break;
      case AttendanceRecordType.customRangePdf:
        basePath = ApiEndpoints.attendanceEmployeeCustomRangePdf;
        break;
      case AttendanceRecordType.dailyExcel:
        basePath = ApiEndpoints.attendanceEmployeeDailyExcel;
        break;
      case AttendanceRecordType.weeklyExcel:
        basePath = ApiEndpoints.attendanceEmployeeWeeklyExcel;
        break;
      case AttendanceRecordType.monthlyExcel:
        basePath = ApiEndpoints.attendanceEmployeeMonthlyExcel;
        break;
      case AttendanceRecordType.customRangeExcel:
        basePath = ApiEndpoints.attendanceEmployeeCustomRangeExcel;
        break;
    }

    Map<String, String> queryParameters = {
      'company_id': companyId.toString(),
      'employee_id': employeeId,
    };

    if (type == AttendanceRecordType.monthly) {
      queryParameters['month'] = DateFormat(
        'yyyy-MM',
      ).format(attendanceReportDate!);
    } else if (type == AttendanceRecordType.customRangePdf ||
        type == AttendanceRecordType.customRangeExcel) {
      queryParameters['start_date'] = DateFormat(
        'yyyy-MM-dd',
      ).format(attendanceReportDateFrom!);
      queryParameters['end_date'] = DateFormat(
        'yyyy-MM-dd',
      ).format(attendanceReportDateTo!);
    } else {
      queryParameters['date'] = DateFormat(
        'yyyy-MM-dd',
      ).format(attendanceReportDate!);
    }

    final endpoint = Uri(
      path: _reportPath(basePath),
      queryParameters: queryParameters,
    ).toString();
    return _apiService.absoluteUrl(backend: backend, endpoint: endpoint);
  }

  Future<DownloadResult?> downloadAttendanceReport({
    required AttendanceRecordType type,
    required int companyId,
    required String employeeId,
    DateTime? attendanceReportDate,
    DateTime? attendanceReportDateFrom,
    DateTime? attendanceReportDateTo,
  }) async {
    final url = buildAttendanceReportUrl(
      type: type,
      companyId: companyId,
      employeeId: employeeId,
      attendanceReportDate: attendanceReportDate,
      attendanceReportDateFrom: attendanceReportDateFrom,
      attendanceReportDateTo: attendanceReportDateTo,
    );

    final isExcel =
        type == AttendanceRecordType.dailyExcel ||
        type == AttendanceRecordType.weeklyExcel ||
        type == AttendanceRecordType.monthlyExcel ||
        type == AttendanceRecordType.customRangeExcel;
    final reportName = type.name
        .replaceAll('Pdf', '')
        .replaceAll('Excel', '')
        .replaceAllMapped(
          RegExp(r'([A-Z])'),
          (match) => ' ${match.group(1)!.toLowerCase()}',
        );
    final filename =
        'Employee_${reportName.replaceAll(' ', '_')}_attendance.${isExcel ? 'xlsx' : 'pdf'}';

    try {
      final result = await _downloadManager.downloadToDownloads(
        url: url,
        fileName: filename,
        mimeType: isExcel ? MimeType.microsoftExcel : MimeType.pdf,
      );

      return result;
    } on DioException catch (e) {
      throw ApiException(
        statusCode: e.response?.statusCode,
        message: _extractMessage(e.response?.data) ?? 'Download failed',
        details: e.response?.data,
      );
    }
  }

  String buildCompanyReportUrl({
    required CompanyReportType type,
    required int companyId,
    DateTime? date,
    DateTime? startDate,
    DateTime? endDate,
  }) {
    final isCustomRange =
        type == CompanyReportType.customRangePdf ||
        type == CompanyReportType.customRangeExcel;

    if (isCustomRange) {
      if (startDate == null || endDate == null) {
        throw Exception(
          'Start and end date must be provided for company custom range reports',
        );
      }
    } else if (date == null) {
      throw Exception('Date must be provided for this company report');
    }

    final String basePath;
    switch (type) {
      case CompanyReportType.dailyPdf:
        basePath = ApiEndpoints.attendanceCompanyDailyPdf;
        break;
      case CompanyReportType.dailyExcel:
        basePath = ApiEndpoints.attendanceCompanyDailyExcel;
        break;
      case CompanyReportType.monthlySummaryPdf:
        basePath = ApiEndpoints.attendanceCompanyMonthlySummaryPdf;
        break;
      case CompanyReportType.monthlySummaryExcel:
        basePath = ApiEndpoints.attendanceCompanyMonthlySummaryExcel;
        break;
      case CompanyReportType.monthlyCalendarPdf:
        basePath = ApiEndpoints.attendanceCompanyMonthlyCalendarPdf;
        break;
      case CompanyReportType.monthlyCalendarExcel:
        basePath = ApiEndpoints.attendanceCompanyMonthlyCalendarExcel;
        break;
      case CompanyReportType.customRangePdf:
        basePath = ApiEndpoints.attendanceCompanyCustomRangePdf;
        break;
      case CompanyReportType.customRangeExcel:
        basePath = ApiEndpoints.attendanceCompanyCustomRangeExcel;
        break;
    }

    final queryParameters = <String, String>{
      'company_id': companyId.toString(),
    };
    if (isCustomRange) {
      queryParameters['start_date'] = DateFormat(
        'yyyy-MM-dd',
      ).format(startDate!);
      queryParameters['end_date'] = DateFormat('yyyy-MM-dd').format(endDate!);
    } else {
      queryParameters['date'] = DateFormat('yyyy-MM-dd').format(date!);
    }

    final endpoint = Uri(
      path: basePath,
      queryParameters: queryParameters,
    ).toString();
    return _apiService.absoluteUrl(backend: backend, endpoint: endpoint);
  }

  Future<DownloadResult?> downloadCompanyReport({
    required CompanyReportType type,
    required int companyId,
    DateTime? date,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final url = buildCompanyReportUrl(
      type: type,
      companyId: companyId,
      date: date,
      startDate: startDate,
      endDate: endDate,
    );

    final isExcel = type.name.endsWith('Excel');
    final reportName = type.name
        .replaceAll('Pdf', '')
        .replaceAll('Excel', '')
        .replaceAllMapped(
          RegExp(r'([A-Z])'),
          (match) => '_${match.group(1)!.toLowerCase()}',
        );
    final filename =
        'Company_$reportName-attendance.${isExcel ? 'xlsx' : 'pdf'}';

    try {
      return await _downloadManager.downloadToDownloads(
        url: url,
        fileName: filename,
        mimeType: isExcel ? MimeType.microsoftExcel : MimeType.pdf,
      );
    } on DioException catch (e) {
      throw ApiException(
        statusCode: e.response?.statusCode,
        message: _extractMessage(e.response?.data) ?? 'Download failed',
        details: e.response?.data,
      );
    }
  }

  Future<T> fetchAttendanceReport<T>({
    required AttendanceRecordType type,
    required int companyId,
    required String employeeId,
    required DateTime date,
    required T Function(Map<String, dynamic>) parser,
  }) async {
    final url = buildAttendanceReportUrl(
      type: type,
      companyId: companyId,
      employeeId: employeeId,
      attendanceReportDate: date,
    );
    final response = await _apiService.get(
      url,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300 &&
        decoded is Map<String, dynamic>) {
      return parser(decoded);
    }
    throw ApiException(
      statusCode: response.statusCode,
      message:
          _apiService.extractMessage(decoded) ??
          'Failed to load employee attendance report',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  String? _extractMessage(dynamic decoded) {
    if (decoded is Map<String, dynamic>) {
      final error = decoded['error'];
      if (error is String && error.isNotEmpty) return error;
      final message = decoded['message'];
      if (message is String && message.isNotEmpty) return message;
    }
    return null;
  }

  // ── Attendance Records list screen ───────────────────────────────────────

  /// Fetches `GET /attendance-records/utils/`. Each optional flag/param only
  /// contributes the corresponding data to the response.
  ///
  /// [pageParams], when provided (typically
  /// `UtilsPaginatedList.nextPageQueryParams` from a previous page), are
  /// merged in verbatim to request the next page of a paginated sub-list
  /// without hardcoding its page-param name.
  Future<AttendanceRecordsUtilsResponse> fetchUtils({
    bool static_ = false,
    int? companyId,
    bool location = false,
    bool department = false,
    String? locationSearch,
    int? locationId,
    String? departmentSearch,
    Map<String, dynamic>? pageParams,
  }) async {
    final params = <String, dynamic>{
      if (static_) 'static': true,
      if (companyId != null) 'company_id': companyId,
      if (location) 'location': true,
      if (department) 'department': true,
      if (locationSearch != null && locationSearch.isNotEmpty)
        'location_search': locationSearch,
      if (locationId != null) 'location_id': locationId,
      if (departmentSearch != null && departmentSearch.isNotEmpty)
        'department_search': departmentSearch,
      ...?pageParams,
    };

    final response = await _apiService.get(
      ApiEndpoints.attendanceRecordsUtils,
      queryParams: params.isEmpty ? null : params,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return AttendanceRecordsUtilsResponse.fromJson(
        decoded is Map<String, dynamic> ? decoded : {},
      );
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            _apiService.extractMessage(decoded) ??
            'Failed to fetch attendance records utils',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<AttendanceRecordsListResponseModel> fetchAttendanceRecords({
    int? companyId,
    int? locationId,
    int? departmentId,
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
      if (status != null && status.isNotEmpty) 'status': status,
      'date': date,
      if (search != null && search.isNotEmpty) 'search': search,
      if (page != null) 'page': page,
      'page_size': pageSize,
    };

    final response = await _apiService.get(
      ApiEndpoints.attendanceRecordsFetch,
      queryParams: params,
      requiresAuth: true,
      backend: backend,
      cancelToken: cancelToken,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return AttendanceRecordsListResponseModel.fromJson(
        decoded is Map<String, dynamic> ? decoded : {},
      );
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            _apiService.extractMessage(decoded) ??
            'Failed to fetch attendance records',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<AttendanceAnalyticsModel> fetchAttendanceAnalytics({
    required int companyId,
    required String date,
  }) async {
    final response = await _apiService.get(
      ApiEndpoints.attendanceRecordsAnalytics,
      queryParams: {'company_id': companyId, 'date': date},
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return AttendanceAnalyticsModel.fromJson(
        decoded is Map<String, dynamic> ? decoded : const {},
      );
    }

    throw ApiException(
      statusCode: response.statusCode,
      message:
          _apiService.extractMessage(decoded) ??
          'Failed to fetch attendance analytics',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<String?> _patchLockUnlock({
    required String endpoint,
    required int companyId,
    required String startDate,
    required String endDate,
  }) async {
    final response = await _apiService.patch(
      endpoint,
      data: {
        'company_id': companyId.toString(),
        'start_date': startDate,
        'end_date': endDate,
      },
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      if (decoded is Map<String, dynamic>) {
        final success = decoded['success'];
        if (success != null && success.toString().isNotEmpty) {
          return success.toString();
        }
      }
      return _apiService.extractMessage(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            _apiService.extractMessage(decoded) ??
            'Failed to update attendance lock state',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<String?> lockAttendance({
    required int companyId,
    required String startDate,
    required String endDate,
  }) {
    return _patchLockUnlock(
      endpoint: ApiEndpoints.attendanceRecordsLock,
      companyId: companyId,
      startDate: startDate,
      endDate: endDate,
    );
  }

  Future<String?> unlockAttendance({
    required int companyId,
    required String startDate,
    required String endDate,
  }) {
    return _patchLockUnlock(
      endpoint: ApiEndpoints.attendanceRecordsUnlock,
      companyId: companyId,
      startDate: startDate,
      endDate: endDate,
    );
  }

  Future<String?> syncBiotime({
    required int companyId,
    int? locationId,
    required String startDate,
    required String endDate,
  }) async {
    final response = await _apiService.post(
      ApiEndpoints.attendanceRecordsSyncBiotime,
      data: {
        'company_id': companyId.toString(),
        if (locationId != null) 'location_id': locationId.toString(),
        'start_date': startDate,
        'end_date': endDate,
      },
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      if (decoded is Map<String, dynamic>) {
        final success = decoded['success'];
        if (success != null && success.toString().isNotEmpty) {
          return success.toString();
        }
      }
      return _apiService.extractMessage(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            _apiService.extractMessage(decoded) ??
            'Failed to sync BioTime attendance data',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<AttendanceRecordDetailModel> fetchRecordDetail(int id) async {
    final response = await _apiService.get(
      ApiEndpoints.attendanceRecordsDetail(id.toString()),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300 &&
        decoded is Map<String, dynamic>) {
      return AttendanceRecordDetailModel.fromJson(decoded);
    }
    throw ApiException(
      statusCode: response.statusCode,
      message:
          _apiService.extractMessage(decoded) ??
          'Failed to fetch attendance record details',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<AttendanceIngestHealthResponseModel> fetchIngestHealth() async {
    final response = await _apiService.get(
      ApiEndpoints.attendanceRecordsIngestHealth,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return AttendanceIngestHealthResponseModel.fromJson(
        decoded is Map<String, dynamic> ? decoded : {},
      );
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            _apiService.extractMessage(decoded) ??
            'Failed to fetch attendance ingestion health',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<AuditHistoryByIdResponse<AttendanceRecordsHistoryByIdData>>
  fetchHistoryById(int pk) async {
    final response = await _apiService.get(
      ApiEndpoints.attendanceRecordsHistoryById(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      if (decoded is! Map<String, dynamic>) {
        throw ApiException(
          statusCode: response.statusCode,
          message: 'Invalid attendance record history response',
        );
      }
      return AuditHistoryByIdResponse.fromJson(
        json: decoded,
        moduleDataParser: AttendanceRecordsHistoryByIdData.fromJson,
      );
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            _apiService.extractMessage(decoded) ??
            'Failed to fetch attendance record history',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }
}
