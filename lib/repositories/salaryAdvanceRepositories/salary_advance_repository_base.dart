import 'package:dio/dio.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';

import '../../services/api_service.dart';
import '../../services/download_manager.dart';
import '../../utils/api_exception.dart';

/// The HTTP plumbing every salary advance repository shares: a JSON GET that
/// throws the backend's own message, the same check for any other response, and
/// a PDF download that reports a refusal the same way. The management and the
/// self-service repository differ only in the endpoints they call.
abstract class SalaryAdvanceRepositoryBase {
  @protected
  final ApiService apiService;
  @protected
  final DownloadManager downloadManager;
  final BackendSource backend;

  SalaryAdvanceRepositoryBase({
    required this.apiService,
    required this.downloadManager,
    this.backend = BackendSource.hrm,
  });

  @protected
  Future<DownloadResult> download({
    required String endpoint,
    required String fileName,
    required String failureMessage,
  }) async {
    final url = apiService.absoluteUrl(backend: backend, endpoint: endpoint);
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    try {
      return await downloadManager.downloadToDownloads(
        url: url,
        fileName: '${fileName}_$timestamp.pdf',
        mimeType: MimeType.pdf,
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
}
