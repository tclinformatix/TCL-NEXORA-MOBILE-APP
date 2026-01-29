import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../models/employee_model.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';

enum EmployeeExportFormat {
  csv,
  excel,
  pdf,
}

class DownloadedFile {
  final Uint8List bytes;
  final String filename;
  final String? contentType;

  const DownloadedFile({
    required this.bytes,
    required this.filename,
    this.contentType,
  });
}

class EmployeeListRepository {
  final ApiService _apiService;

  EmployeeListRepository({required ApiService apiService}) : _apiService = apiService;

  Future<List<EmployeeModel>> fetchAllEmployees({int? companyId}) async {
    final endpoint = companyId == null
        ? ApiEndpoints.fetchAllEmployees
        : '${ApiEndpoints.fetchAllEmployees}?company_id=$companyId';

    final response = await _apiService.get(endpoint, requiresAuth: true);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      final decoded = _safeDecode(response.data);
      final list = _extractList(decoded);
      return list.map(EmployeeModel.fromJson).toList();
    }

    final decoded = _safeDecode(response.data);
    throw ApiException(
      statusCode: response.statusCode,
      message: _extractMessage(decoded) ?? 'Failed to fetch employees',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<Map<String, dynamic>> fetchEmployeeExportFormats() async {
    final response = await _apiService.get(ApiEndpoints.employeeExportFormats, requiresAuth: true);
    final decoded = _safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) return decoded.cast<String, dynamic>();
      return <String, dynamic>{};
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _extractMessage(decoded) ?? 'Failed to load export formats',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<Map<String, dynamic>> fetchEmployeeExportPreview({
    required int companyId,
    int? locationId,
    int? departmentId,
    String? status,
    String? hireDateFrom,
    String? hireDateTo,
    String? searchTerm,
    required bool? detailed,
    int? limitRate,
  }) async {
    final queryParameters = <String, String>{
      'company_id': companyId.toString(),
      'detailed': detailed.toString(),
    };

    if (locationId != null) queryParameters['location_id'] = locationId.toString();
    if (departmentId != null) queryParameters['department_id'] = departmentId.toString();
    if (status != null && status.isNotEmpty) queryParameters['status'] = status;
    if (hireDateFrom != null && hireDateFrom.isNotEmpty) queryParameters['hire_date_from'] = hireDateFrom;
    if (hireDateTo != null && hireDateTo.isNotEmpty) queryParameters['hire_date_to'] = hireDateTo;
    if (searchTerm != null && searchTerm.isNotEmpty) queryParameters['search'] = searchTerm;
    if (limitRate != null) queryParameters['limit_rate'] = limitRate.toString();

    final endpoint = Uri(
      path: ApiEndpoints.employeeExportPreview,
      queryParameters: queryParameters,
    ).toString();

    final response = await _apiService.get(endpoint, requiresAuth: true);
    final decoded = _safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) return decoded.cast<String, dynamic>();
      return <String, dynamic>{};
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _extractMessage(decoded) ?? 'Failed to load export preview',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<DownloadedFile> exportEmployeeCsv({
    required int companyId,
    bool? detailed = false,
    int? locationId,
    int? departmentId,
    String? status,
    String? hireDateFrom,
    String? hireDateTo,
    String? searchTerm,
  }) async {
    return _downloadExportFile(
      basePath: ApiEndpoints.employeeExportCsv,
      extensionFallback: 'csv',
      queryParameters: _buildExportQueryParams(
        companyId: companyId,
        detailed: detailed,
        locationId: locationId,
        departmentId: departmentId,
        status: status,
        hireDateFrom: hireDateFrom,
        hireDateTo: hireDateTo,
        searchTerm: searchTerm,
      ),
    );
  }

  String buildEmployeeExportUrl({
    required EmployeeExportFormat format,
    required int companyId,
    bool? detailed = false,
    int? locationId,
    int? departmentId,
    String? status,
    String? hireDateFrom,
    String? hireDateTo,
    String? searchTerm,
    String? layout,
  }) {
    final String basePath;
    switch (format) {
      case EmployeeExportFormat.csv:
        basePath = ApiEndpoints.employeeExportCsv;
        break;
      case EmployeeExportFormat.excel:
        basePath = ApiEndpoints.employeeExportExcel;
        break;
      case EmployeeExportFormat.pdf:
        basePath = ApiEndpoints.employeeExportPdf;
        break;
    }

    final queryParameters = _buildExportQueryParams(
      companyId: companyId,
      detailed: detailed,
      locationId: locationId,
      departmentId: departmentId,
      status: status,
      hireDateFrom: hireDateFrom,
      hireDateTo: hireDateTo,
      searchTerm: searchTerm,
    );

    if (format == EmployeeExportFormat.pdf && layout != null && layout.isNotEmpty) {
      queryParameters['layout'] = layout;
    }

    return Uri(path: basePath, queryParameters: queryParameters).toString();
  }

  Future<DownloadedFile> exportEmployeeExcel({
    required int companyId,
    bool? detailed = false,
    int? locationId,
    int? departmentId,
    String? status,
    String? hireDateFrom,
    String? hireDateTo,
    String? searchTerm,
  }) async {
    return _downloadExportFile(
      basePath: ApiEndpoints.employeeExportExcel,
      extensionFallback: 'xlsx',
      queryParameters: _buildExportQueryParams(
        companyId: companyId,
        detailed: detailed,
        locationId: locationId,
        departmentId: departmentId,
        status: status,
        hireDateFrom: hireDateFrom,
        hireDateTo: hireDateTo,
        searchTerm: searchTerm,
      ),
    );
  }

  Future<DownloadedFile> exportEmployeePdf({
    required int companyId,
    String layout = 'landscape',
    int? locationId,
    int? departmentId,
    String? status,
    String? hireDateFrom,
    String? hireDateTo,
    String? searchTerm,
    bool? detailed = false,
  }) async {
    final queryParameters = _buildExportQueryParams(
      companyId: companyId,
      detailed: detailed,
      locationId: locationId,
      departmentId: departmentId,
      status: status,
      hireDateFrom: hireDateFrom,
      hireDateTo: hireDateTo,
      searchTerm: searchTerm,
    );
    queryParameters['layout'] = layout;

    return _downloadExportFile(
      basePath: ApiEndpoints.employeeExportPdf,
      extensionFallback: 'pdf',
      queryParameters: queryParameters,
    );
  }

  Map<String, String> _buildExportQueryParams({
    required int companyId,
    bool? detailed,
    int? locationId,
    int? departmentId,
    String? status,
    String? hireDateFrom,
    String? hireDateTo,
    String? searchTerm,
  }) {
    final query = <String, String>{
      'company_id': companyId.toString(),
    };
    if (detailed != null) query['detailed'] = detailed.toString();
    if (locationId != null) query['location_id'] = locationId.toString();
    if (departmentId != null) query['department_id'] = departmentId.toString();
    if (status != null && status.isNotEmpty) query['status'] = status;
    if (hireDateFrom != null && hireDateFrom.isNotEmpty) query['hire_date_from'] = hireDateFrom;
    if (hireDateTo != null && hireDateTo.isNotEmpty) query['hire_date_to'] = hireDateTo;
    if (searchTerm != null && searchTerm.isNotEmpty) query['search'] = searchTerm;
    return query;
  }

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

  String? _tryDecodeBytesToString(Uint8List bytes) {
    if (bytes.isEmpty) return null;
    try {
      return utf8.decode(bytes);
    } catch (_) {
      return null;
    }
  }

  String? _filenameFromContentDisposition(String? header) {
    if (header == null || header.isEmpty) return null;
    final match = RegExp(
      "filename\\*?=(?:UTF-8'')?\"?([^\";]+)\"?",
      caseSensitive: false,
    ).firstMatch(header);
    return match?.group(1);
  }

  Future<Map<String, dynamic>> fetchEmployeeNewcomerTerminationCount({
    required String startDate,
    required String endDate,
    int? companyId,
    int? locationId,
    List<String>? statusFilter,
    required bool includeNewcomers,
    required bool includeSeparations,
  }) async {
    final queryParameters = <String, String>{
      'start_date': startDate,
      'end_date': endDate,
      'include_newcomers': includeNewcomers.toString(),
      'include_separations': includeSeparations.toString(),
    };

    if (companyId != null) {
      queryParameters['company_id'] = companyId.toString();
    }
    if (locationId != null) {
      queryParameters['location_id'] = locationId.toString();
    }
    if (statusFilter != null && statusFilter.isNotEmpty) {
      queryParameters['status_filter'] = statusFilter.join(',');
    }

    final endpoint = Uri(
      path: ApiEndpoints.employeeNewcomerTerminationCount,
      queryParameters: queryParameters,
    ).toString();

    final response = await _apiService.get(endpoint, requiresAuth: true);

    final decoded = _safeDecode(response.data);
    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) return decoded.cast<String, dynamic>();
      return <String, dynamic>{};
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _extractMessage(decoded) ?? 'Failed to generate report',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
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

  List<Map<String, dynamic>> _extractList(dynamic decoded) {
    if (decoded is List) {
      return decoded
          .whereType<dynamic>()
          .map((e) => e is Map<String, dynamic> ? e : (e as Map).cast<String, dynamic>())
          .toList();
    }

    if (decoded is Map<String, dynamic>) {
      final results = decoded['results'];
      if (results is List) {
        return results
            .whereType<dynamic>()
            .map((e) => e is Map<String, dynamic> ? e : (e as Map).cast<String, dynamic>())
            .toList();
      }
    }

    return <Map<String, dynamic>>[];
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

  String buildBulkAddEmployeesTemplateDownloadUrl({required int companyId}) {
    return Uri(
      path: ApiEndpoints.employeeBulkAddEmployeesTemplateDownload,
      queryParameters: {
        'company_pk': companyId.toString(),
      },
    ).toString();
  }

  String buildBulkPersonalInfoTemplateDownloadUrl() {
    return ApiEndpoints.employeePersonalInfoBulkTemplateDownload;
  }

  String buildBulkContactInfoTemplateDownloadUrl() {
    return ApiEndpoints.employeeContactInfoBulkTemplateDownload;
  }

  String buildBulkBankInfoTemplateDownloadUrl() {
    return ApiEndpoints.employeeBankInfoBulkTemplateDownload;
  }

  Future<Map<String, dynamic>> uploadBulkAddEmployees({
    required int companyId,
    required MultipartFile file,
  }) async {
    final endpoint = Uri(
      path: ApiEndpoints.employeeBulkAddEmployeesUpload,
      queryParameters: {
        'company_pk': companyId.toString(),
      },
    ).toString();

    final form = FormData.fromMap({
      'company_pk': companyId.toString(),
      'file': file,
    });

    final response = await _apiService.dio.post<dynamic>(
      endpoint,
      data: form,
      options: Options(
        contentType: 'multipart/form-data',
        extra: const {
          'requiresAuth': true,
        },
      ),
    );

    final decoded = _safeDecode(response.data);
    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) return decoded.cast<String, dynamic>();
      return <String, dynamic>{};
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _extractMessage(decoded) ?? 'Upload failed',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<Map<String, dynamic>> uploadBulkPersonalInfo({
    required int companyId,
    required MultipartFile file,
  }) async {
    final endpoint = Uri(
      path: ApiEndpoints.employeePersonalInfoBulkUpload,
      queryParameters: {
        'company_id': companyId.toString(),
      },
    ).toString();

    final form = FormData.fromMap({
      'file': file,
    });

    final response = await _apiService.dio.post<dynamic>(
      endpoint,
      data: form,
      options: Options(
        contentType: 'multipart/form-data',
        extra: const {
          'requiresAuth': true,
        },
      ),
    );

    final decoded = _safeDecode(response.data);
    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) return decoded.cast<String, dynamic>();
      return <String, dynamic>{};
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _extractMessage(decoded) ?? 'Upload failed',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<Map<String, dynamic>> uploadBulkContactInfo({
    required int companyId,
    required MultipartFile file,
  }) async {
    final endpoint = Uri(
      path: ApiEndpoints.employeeContactInfoBulkUpload,
      queryParameters: {
        'company_id': companyId.toString(),
      },
    ).toString();

    final form = FormData.fromMap({
      'file': file,
    });

    final response = await _apiService.dio.post<dynamic>(
      endpoint,
      data: form,
      options: Options(
        contentType: 'multipart/form-data',
        extra: const {
          'requiresAuth': true,
        },
      ),
    );

    final decoded = _safeDecode(response.data);
    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) return decoded.cast<String, dynamic>();
      return <String, dynamic>{};
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _extractMessage(decoded) ?? 'Upload failed',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<Map<String, dynamic>> uploadBulkBankInfo({
    required int companyId,
    required MultipartFile file,
  }) async {
    final endpoint = Uri(
      path: ApiEndpoints.employeeBankInfoBulkUpload,
      queryParameters: {
        'comapny_id': companyId.toString(),
      },
    ).toString();

    final form = FormData.fromMap({
      'file': file,
    });

    final response = await _apiService.dio.post<dynamic>(
      endpoint,
      data: form,
      options: Options(
        contentType: 'multipart/form-data',
        extra: const {
          'requiresAuth': true,
        },
      ),
    );

    final decoded = _safeDecode(response.data);
    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) return decoded.cast<String, dynamic>();
      return <String, dynamic>{};
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _extractMessage(decoded) ?? 'Upload failed',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }
}
