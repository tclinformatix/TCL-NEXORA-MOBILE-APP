import 'package:dio/dio.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';

import '../../models/audit_history_models.dart';
import '../../models/messFooding/mess_fooding_common_models.dart';
import '../../services/api_service.dart';
import '../../services/download_manager.dart';
import '../../utils/api_exception.dart';

/// The HTTP plumbing the four mess fooding repositories share: JSON calls that
/// throw the backend's own message on a refusal, the record's audit history,
/// and (for the two that export files) a download that reports a refusal the
/// same way. They differ only in the endpoints they call.
abstract class MessFoodingRepositoryBase {
  @protected
  final ApiService apiService;
  final BackendSource backend;

  MessFoodingRepositoryBase({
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

  @protected
  Future<Map<String, dynamic>> postJson(
    String endpoint, {
    Map<String, dynamic>? data,
    required String failureMessage,
  }) async {
    final response = await apiService.post(
      endpoint,
      data: data ?? const {},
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

  /// `DELETE`. The backend answers `{"success": true, "message": …}`; callers
  /// word their own success toast.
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

  /// `GET {pk}/history/` for any of the four records.
  @protected
  Future<AuditHistoryByIdResponse<MessFoodingHistoryByIdData>> getHistory(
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
      moduleDataParser: MessFoodingHistoryByIdData.fromJson,
    );
  }
}

/// A repository that also downloads files (the header's PDF).
abstract class MessFoodingDownloadingRepositoryBase
    extends MessFoodingRepositoryBase {
  @protected
  final DownloadManager downloadManager;

  MessFoodingDownloadingRepositoryBase({
    required super.apiService,
    required this.downloadManager,
    super.backend,
  });

  @protected
  Future<DownloadResult> download({
    required String endpoint,
    required Map<String, String> queryParams,
    required String fileName,
    required MimeType mimeType,
    required String failureMessage,
  }) async {
    final url = apiService.absoluteUrl(
      backend: backend,
      endpoint: Uri(path: endpoint, queryParameters: queryParams).toString(),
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
