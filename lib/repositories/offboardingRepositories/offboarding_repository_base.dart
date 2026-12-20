import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show protected;

import '../../models/audit_history_models.dart';
import '../../models/offboarding/offboarding_common_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../services/api_service.dart';
import '../../utils/api_exception.dart';
import '../leaveManagementRepositories/leave_multipart_request.dart'
    show toMultipartFile;

/// What a form needs to list a company's notice-period policies (paged,
/// server-searched). Resignation and termination repositories both answer it,
/// each from its own `…_policy=true` utils flag.
abstract interface class OffboardingNoticePolicySource {
  Future<UtilsPaginatedList<OffboardingNoticePolicyOption>> fetchPolicies({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  });
}

/// What an HR form needs to pick an employee of a company (paged,
/// server-searched).
abstract interface class OffboardingEmployeeSource {
  Future<UtilsPaginatedList<OffboardingEmployeeOption>> fetchEmployees({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  });
}

/// The HTTP plumbing the offboarding repositories share: JSON and multipart calls
/// that throw the backend's own message on a refusal, and the record's audit
/// history. They differ only in the endpoints they call.
abstract class OffboardingRepositoryBase {
  @protected
  final ApiService apiService;
  final BackendSource backend;

  OffboardingRepositoryBase({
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

  /// A body-less `POST` (submit).
  @protected
  Future<Map<String, dynamic>> postEmpty(
    String endpoint, {
    required String failureMessage,
  }) async {
    final response = await apiService.post(
      endpoint,
      requiresAuth: true,
      backend: backend,
    );
    return decodeOrThrow(response, failureMessage);
  }

  /// A body-less `PATCH` (cancel).
  @protected
  Future<Map<String, dynamic>> patchEmpty(
    String endpoint, {
    required String failureMessage,
  }) async {
    final response = await apiService.patch(
      endpoint,
      requiresAuth: true,
      backend: backend,
    );
    return decodeOrThrow(response, failureMessage);
  }

  @protected
  Future<Map<String, dynamic>> postJson(
    String endpoint, {
    required Map<String, dynamic> data,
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

  /// Sends [fields] as `multipart/form-data` with each of [files] as a file part
  /// (field name → picked file). Built with `FormData()` by hand because
  /// `ApiService` has no multipart helper (the leave and investment modules do the
  /// same).
  @protected
  Future<Map<String, dynamic>> sendMultipart(
    String endpoint, {
    required String method,
    required Map<String, String> fields,
    Map<String, PlatformFile> files = const {},
    required String failureMessage,
  }) async {
    final formData = FormData();
    formData.fields.addAll(fields.entries);
    for (final entry in files.entries) {
      formData.files.add(
        MapEntry(entry.key, await toMultipartFile(entry.value)),
      );
    }

    final options = Options(
      contentType: 'multipart/form-data',
      extra: {'requiresAuth': true, 'backend': backend},
    );
    final url = apiService.absoluteUrl(backend: backend, endpoint: endpoint);
    final response = method == 'PATCH'
        ? await apiService.dio.patch<dynamic>(
            url,
            data: formData,
            options: options,
          )
        : await apiService.dio.post<dynamic>(
            url,
            data: formData,
            options: options,
          );
    return decodeOrThrow(response, failureMessage);
  }

  /// `GET {pk}/history/` — the record's audit trail.
  @protected
  Future<AuditHistoryByIdResponse<OffboardingHistoryByIdData>> getHistory(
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
      moduleDataParser: OffboardingHistoryByIdData.fromJson,
    );
  }
}
