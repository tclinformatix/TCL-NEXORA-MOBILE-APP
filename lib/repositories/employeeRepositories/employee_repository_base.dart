import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart' show protected;

import '../../models/audit_history_models.dart';
import '../../models/employee/employee_common_models.dart';
import '../../services/api_service.dart';
import '../../services/download_manager.dart';
import '../../utils/api_exception.dart';
import '../leaveManagementRepositories/leave_multipart_request.dart'
    show toMultipartFile;

/// The HTTP plumbing the employee repositories share: JSON and multipart calls
/// that throw the backend's own message on a refusal, the record's audit
/// history and the file downloads (the export, the bulk template and error
/// report). They differ only in the endpoints they call.
abstract class EmployeeRepositoryBase {
  @protected
  final ApiService apiService;
  final BackendSource backend;

  EmployeeRepositoryBase({
    required this.apiService,
    this.backend = BackendSource.hrm,
  });

  /// The decoded body of a 2xx [response] (an empty map for no body); throws
  /// [ApiException] carrying the backend's message otherwise.
  @protected
  Map<String, dynamic> decodeOrThrow(
    Response<dynamic> response,
    String failureMessage,
  ) {
    final decoded = apiService.safeDecode(response.data);
    final status = response.statusCode;
    if (status != null && status >= 200 && status < 300) {
      return decoded is Map<String, dynamic> ? decoded : const {};
    }
    throw ApiException(
      statusCode: status,
      message: apiService.extractMessage(decoded) ?? failureMessage,
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  @protected
  Future<Map<String, dynamic>> getJson(
    String endpoint, {
    Map<String, dynamic>? queryParams,
    required String failureMessage,
    CancelToken? cancelToken,
  }) async {
    final response = await apiService.get(
      endpoint,
      queryParams: queryParams,
      requiresAuth: true,
      backend: backend,
      cancelToken: cancelToken,
    );
    return decodeOrThrow(response, failureMessage);
  }

  /// A `GET` whose answer is a bare JSON array (or `{results: […]}`); an empty
  /// list for anything else.
  @protected
  Future<List<dynamic>> getList(
    String endpoint, {
    Map<String, dynamic>? queryParams,
    required String failureMessage,
  }) async {
    final response = await apiService.get(
      endpoint,
      queryParams: queryParams,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = apiService.safeDecode(response.data);
    final status = response.statusCode;
    if (status != null && status >= 200 && status < 300) {
      if (decoded is List) return decoded;
      if (decoded is Map<String, dynamic> && decoded['results'] is List) {
        return decoded['results'] as List;
      }
      return const [];
    }
    throw ApiException(
      statusCode: status,
      message: apiService.extractMessage(decoded) ?? failureMessage,
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  @protected
  Future<Map<String, dynamic>> postJson(
    String endpoint, {
    Map<String, dynamic>? data,
    required String failureMessage,
  }) async {
    final response = await apiService.post(
      endpoint,
      data: data,
      requiresAuth: true,
      backend: backend,
    );
    return decodeOrThrow(response, failureMessage);
  }

  @protected
  Future<void> deleteRecord(
    String endpoint, {
    required String failureMessage,
  }) async {
    final response = await apiService.delete(
      endpoint,
      requiresAuth: true,
      backend: backend,
    );
    decodeOrThrow(response, failureMessage);
  }

  @protected
  Future<Map<String, dynamic>> patchJson(
    String endpoint, {
    required Map<String, dynamic> data,
    required String failureMessage,
  }) async {
    final response = await apiService.patch(
      endpoint,
      data: data,
      requiresAuth: true,
      backend: backend,
    );
    return decodeOrThrow(response, failureMessage);
  }

  /// `POST`s [fields] as `multipart/form-data` with each of [files] as a file
  /// part (field name → picked file). Built with `FormData()` by hand because
  /// `ApiService` has no multipart helper (the leave, investment and
  /// offboarding modules do the same).
  @protected
  Future<Map<String, dynamic>> postMultipart(
    String endpoint, {
    required Map<String, String> fields,
    Map<String, PlatformFile> files = const {},
    required String failureMessage,
  }) => _sendMultipart(
    'POST',
    endpoint,
    fields: fields,
    files: files,
    failureMessage: failureMessage,
  );

  /// `PATCH`es [fields] and [files] as `multipart/form-data`: the way a record
  /// with documents is updated, since a file cannot travel in JSON.
  @protected
  Future<Map<String, dynamic>> patchMultipart(
    String endpoint, {
    required Map<String, String> fields,
    Map<String, PlatformFile> files = const {},
    required String failureMessage,
  }) => _sendMultipart(
    'PATCH',
    endpoint,
    fields: fields,
    files: files,
    failureMessage: failureMessage,
  );

  Future<Map<String, dynamic>> _sendMultipart(
    String method,
    String endpoint, {
    required Map<String, String> fields,
    required Map<String, PlatformFile> files,
    required String failureMessage,
  }) async {
    final formData = FormData();
    formData.fields.addAll(fields.entries);
    for (final entry in files.entries) {
      formData.files.add(
        MapEntry(entry.key, await toMultipartFile(entry.value)),
      );
    }

    final response = await apiService.dio.request<dynamic>(
      apiService.absoluteUrl(backend: backend, endpoint: endpoint),
      data: formData,
      options: Options(
        method: method,
        contentType: 'multipart/form-data',
        extra: {'requiresAuth': true, 'backend': backend},
      ),
    );
    return decodeOrThrow(response, failureMessage);
  }

  /// `GET {pk}/history/` — the record's audit trail.
  @protected
  Future<AuditHistoryByIdResponse<EmployeeHistoryByIdData>> getHistory(
    String endpoint, {
    required String failureMessage,
  }) async {
    final response = await apiService.get(
      endpoint,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = apiService.safeDecode(response.data);
    final status = response.statusCode;
    if (status == null || status < 200 || status >= 300) {
      throw ApiException(
        statusCode: status,
        message: apiService.extractMessage(decoded) ?? failureMessage,
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
    if (decoded is! Map<String, dynamic>) {
      throw ApiException(statusCode: status, message: failureMessage);
    }
    return AuditHistoryByIdResponse.fromJson(
      json: decoded,
      moduleDataParser: EmployeeHistoryByIdData.fromJson,
    );
  }
}

/// A repository that also saves files the server builds (the export report, the
/// bulk template, the error report).
abstract class EmployeeDownloadingRepositoryBase
    extends EmployeeRepositoryBase {
  @protected
  final DownloadManager downloadManager;

  EmployeeDownloadingRepositoryBase({
    required super.apiService,
    required this.downloadManager,
    super.backend,
  });

  /// Saves `GET endpoint?query` to the Downloads folder as [fileName]. A refusal
  /// (the report cannot be built, no permission…) is rethrown as the backend's
  /// own message.
  @protected
  Future<DownloadResult> download({
    required String endpoint,
    Map<String, String> queryParams = const {},
    required String fileName,
    required MimeType mimeType,
    required String failureMessage,
  }) async {
    final url = apiService.absoluteUrl(
      backend: backend,
      endpoint: Uri(
        path: endpoint,
        queryParameters: queryParams.isEmpty ? null : queryParams,
      ).toString(),
    );
    try {
      return await downloadManager.downloadToDownloads(
        url: url,
        fileName: fileName,
        mimeType: mimeType,
      );
    } on DioException catch (error) {
      final decoded = apiService.safeDecode(error.response?.data);
      throw ApiException(
        statusCode: error.response?.statusCode,
        message: apiService.extractMessage(decoded) ?? failureMessage,
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }
}
