import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:nexora/services/api_service.dart';

import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import '../../utils/downloaded_file_class.dart';

enum AttendanceRecordFileFormat {
  excel,
  pdf,
}

class AttendanceRecordRepository {
  final ApiService _apiService;

  AttendanceRecordRepository({required ApiService apiService}) : _apiService = apiService;

  Future<DownloadedFile> _downloadExportFile({
    required String basePath,
    required String extensionFallback,
    required Map<String, String> queryParameters,
  }) async {
    final endpoint = Uri(path: basePath, queryParameters: queryParameters).toString();

    final response = await _apiService.dio.get<List<int>>(
      endpoint,
      options: Options(
        responseType: ResponseType.bytes,
        extra: {
          'requiresAuth': true,
        },
      ),
    );

    final statusCode = response.statusCode;
    final bytes = Uint8List.fromList(response.data ?? const <int>[]);

    if (statusCode != null && statusCode >= 200 && statusCode < 300) {
      final contentDisposition = response.headers.value('content-disposition');
      final filename = _filenameFromContentDisposition(contentDisposition) ?? 'Employees_${DateTime.now().millisecondsSinceEpoch}.$extensionFallback';
      final contentType = response.headers.value('content-type');
      return DownloadedFile(bytes: bytes, filename: filename, contentType: contentType);
    }

    final decoded = _safeDecode(_tryDecodeBytesToString(bytes));
    throw ApiException(
      statusCode: statusCode,
      message: _extractMessage(decoded) ?? 'Export failed',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  String buildAttendanceReportUrl({
    required AttendanceRecordFileFormat format,
    required int companyId,
    required String employeeId,
    String? attendanceReportDate,
    String? attendanceReportDateFrom,
    String? attendanceReportDateTo,
  }) {
    final String basePath;
    switch (format) {
      case AttendanceRecordFileFormat.excel:
        basePath = ApiEndpoints.attendanceEmployeeMonthlyExcel;
        break;
      case AttendanceRecordFileFormat.pdf:
        basePath = ApiEndpoints.attendanceEmployeeDailyPdf;
        break;
    }

    final queryParameters = _buildReportQueryParams(
      companyId: companyId,
      employeeId: employeeId,
      attendanceReportDate: attendanceReportDate,
    );

    return Uri(path: basePath, queryParameters: queryParameters).toString();
  }

  Map<String, String> _buildReportQueryParams({
    required int companyId,
    required String employeeId,
    String? attendanceReportDate,
    String? attendanceReportDateFrom,
    String? attendanceReportDateTo,
  }) {
    final query = <String, String>{
      'company_id': companyId.toString(),
      'employee_id': employeeId,
    };
    if (attendanceReportDate != null) query['date'] = attendanceReportDate;
    // if (attendanceReportDateFrom != null) query['date_from'] = attendanceReportDateFrom;
    // if (attendanceReportDateTo != null) query['date_to'] = attendanceReportDateTo;
    return query;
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

  String? _tryDecodeBytesToString(Uint8List bytes) {
    if (bytes.isEmpty) return null;
    try {
      return utf8.decode(bytes);
    } catch (_) {
      return null;
    }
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

  String? _filenameFromContentDisposition(String? header) {
    if (header == null || header.isEmpty) return null;
    final match = RegExp(
      "filename\\*?=(?:UTF-8'')?\"?([^\";]+)\"?",
      caseSensitive: false,
    ).firstMatch(header);
    return match?.group(1);
  }

}