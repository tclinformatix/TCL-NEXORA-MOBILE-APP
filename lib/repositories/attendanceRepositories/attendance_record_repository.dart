import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:file_saver/file_saver.dart';
import 'package:intl/intl.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/services/download_manager.dart';

import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';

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

class AttendanceRecordRepository {
  final ApiService _apiService;
  final DownloadManager _downloadManager;
  final BackendSource backend;

  AttendanceRecordRepository({required ApiService apiService, required DownloadManager downloadManager, this.backend = BackendSource.hrm}) : _apiService = apiService, _downloadManager = downloadManager;

  String buildAttendanceReportUrl({
    required AttendanceRecordType type,
    required int companyId,
    required String employeeId,
    DateTime? attendanceReportDate,
    DateTime? attendanceReportDateFrom,
    DateTime? attendanceReportDateTo,
  }) {
    if (type == AttendanceRecordType.customRangePdf || type == AttendanceRecordType.customRangeExcel) {
      if (attendanceReportDateFrom == null || attendanceReportDateTo == null) {
        throw Exception('Attendance report date from and to must be provided for custom range reports');
      }
    }
    else if (attendanceReportDate == null) {
      throw Exception('Attendance report date must be provided for non-custom range reports');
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
      queryParameters['month'] = DateFormat('yyyy-MM').format(attendanceReportDate!);
    }
    else if (type == AttendanceRecordType.customRangePdf || type == AttendanceRecordType.customRangeExcel) {
      queryParameters['start_date'] = DateFormat('yyyy-MM-dd').format(attendanceReportDateFrom!);
      queryParameters['end_date'] = DateFormat('yyyy-MM-dd').format(attendanceReportDateTo!);
    }
    else {
      queryParameters['date'] = DateFormat('yyyy-MM-dd').format(attendanceReportDate!);
    }

    final endpoint = Uri(path: basePath, queryParameters: queryParameters).toString();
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

    const filename = 'Attendance Report.pdf';

    try {

      final result = await _downloadManager.downloadToDownloads(
        url: url,
        fileName: filename,
        mimeType: MimeType.pdf,
      );

      return result;
    }
    on DioException catch (e) {
      throw ApiException(
        statusCode: e.response?.statusCode,
        message: _extractMessage(e.response?.data) ?? 'Download failed',
        details: e.response?.data,
      );
    }
  }

  dynamic _safeDecode(dynamic body) {
    if (body == null) return null;
    if (body is List) return body;
    if (body is Map<String, dynamic>) return body;
    if (body is Map) return body.cast<String, dynamic>();
    if (body is String) {
      if (body.isEmpty) return null;
      try {
        return jsonDecode(body);
      } catch (_) {
        return null;
      }
    }
    return null;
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

}