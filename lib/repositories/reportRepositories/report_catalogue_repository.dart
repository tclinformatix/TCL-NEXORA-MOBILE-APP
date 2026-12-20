import 'package:dio/dio.dart';
import 'package:file_saver/file_saver.dart';

import '../../models/reports/report_catalogue_models.dart';
import '../../models/reports/report_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../services/api_service.dart';
import '../../services/download_manager.dart';
import '../../utils/api_exception.dart';

class ReportCatalogueRepository {
  final ApiService _apiService;
  final DownloadManager _downloadManager;

  ReportCatalogueRepository({
    required ApiService apiService,
    required DownloadManager downloadManager,
  }) : _apiService = apiService,
       _downloadManager = downloadManager;

  Future<ReportCatalogueResponse> fetchCatalogue({
    required String endpoint,
    required BackendSource backend,
  }) async {
    final response = await _apiService.get(
      endpoint,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    final statusCode = response.statusCode;
    if (statusCode != null &&
        statusCode >= 200 &&
        statusCode < 300 &&
        decoded is Map) {
      return ReportCatalogueResponse.fromJson(decoded.cast<String, dynamic>());
    }
    throw ApiException(
      statusCode: statusCode,
      message:
          _apiService.extractMessage(decoded) ??
          'Failed to load the reports catalogue',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  /// [params] narrow the lists that depend on another filter.
  Future<ReportUtilsResponse> fetchUtils({
    required String endpoint,
    required BackendSource backend,
    Object? companyId,
    Map<String, dynamic> params = const {},
  }) async {
    final response = await _apiService.get(
      endpoint,
      queryParams: {'company_id': ?companyId, ...params},
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (_isSuccess(response.statusCode) && decoded is Map) {
      return ReportUtilsResponse.fromJson(decoded.cast<String, dynamic>());
    }
    throw _exception(response.statusCode, decoded, 'Failed to load filters');
  }

  /// One page of a remote filter's options: `{results: [{id, label}], next}`,
  /// where `next` only says whether there is another page.
  Future<UtilsPaginatedList<ReportFilterOption>> fetchLookup({
    required String endpoint,
    required BackendSource backend,
    required Object companyId,
    int page = 1,
    String? search,
    Map<String, dynamic> params = const {},
  }) async {
    final response = await _apiService.get(
      endpoint,
      queryParams: {
        'company_id': companyId,
        'page': page,
        'search': ?search,
        ...params,
      },
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (_isSuccess(response.statusCode) && decoded is Map) {
      final rows = decoded['results'];
      final results = [
        if (rows is List)
          for (final row in rows.whereType<Map>())
            ReportFilterOption.fromJson(row.cast<String, dynamic>()),
      ];
      return UtilsPaginatedList(
        count: results.length,
        next: decoded['next'] == true ? '?page=${page + 1}' : null,
        results: results,
      );
    }
    throw _exception(response.statusCode, decoded, 'Failed to load options');
  }

  Future<ReportPreviewResponse> fetchPreview({
    required String endpoint,
    required BackendSource backend,
    required Object companyId,
    required int page,
    required int pageSize,
    String? search,
    Map<String, dynamic> filters = const {},
    CancelToken? cancelToken,
  }) async {
    final response = await _apiService.get(
      endpoint,
      queryParams: {
        'company_id': companyId,
        'page': page,
        'page_size': pageSize,
        if (search != null && search.isNotEmpty) 'search': search,
        for (final entry in filters.entries)
          if (entry.value != null && entry.value.toString().isNotEmpty)
            entry.key: entry.value,
      },
      requiresAuth: true,
      backend: backend,
      cancelToken: cancelToken,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (_isSuccess(response.statusCode) && decoded is Map) {
      return ReportPreviewResponse.fromJson(decoded.cast<String, dynamic>());
    }
    throw _exception(
      response.statusCode,
      decoded,
      'Failed to load the report preview',
    );
  }

  Future<void> viewPdf({
    required String endpoint,
    required BackendSource backend,
    required Object companyId,
    required String fileName,
    String? search,
    Map<String, dynamic> filters = const {},
  }) async {
    final url = _buildExportUrl(
      endpoint: endpoint,
      backend: backend,
      companyId: companyId,
      search: search,
      filters: filters,
    );
    try {
      await _downloadManager.openRemoteFile(
        url: url,
        fileName: '${_safeFileName(fileName)}.pdf',
      );
    } on DioException catch (error) {
      final decoded = _apiService.safeDecode(error.response?.data);
      throw _exception(
        error.response?.statusCode,
        decoded,
        'Failed to open the report PDF',
      );
    }
  }

  Future<DownloadResult> downloadExcel({
    required String endpoint,
    required BackendSource backend,
    required Object companyId,
    required String fileName,
    String? search,
    Map<String, dynamic> filters = const {},
  }) async {
    final url = _buildExportUrl(
      endpoint: endpoint,
      backend: backend,
      companyId: companyId,
      search: search,
      filters: filters,
    );
    try {
      return await _downloadManager.downloadToDownloads(
        url: url,
        fileName: '${_safeFileName(fileName)}.xlsx',
        mimeType: MimeType.microsoftExcel,
      );
    } on DioException catch (error) {
      final decoded = _apiService.safeDecode(error.response?.data);
      throw _exception(
        error.response?.statusCode,
        decoded,
        'Failed to download the report spreadsheet',
      );
    }
  }

  String _buildExportUrl({
    required String endpoint,
    required BackendSource backend,
    required Object companyId,
    required String? search,
    required Map<String, dynamic> filters,
  }) {
    final uri = Uri(
      path: endpoint,
      queryParameters: {
        'company_id': companyId.toString(),
        if (search != null && search.isNotEmpty) 'search': search,
        for (final entry in filters.entries)
          if (entry.value != null && entry.value.toString().isNotEmpty)
            entry.key: entry.value.toString(),
      },
    );
    return _apiService.absoluteUrl(backend: backend, endpoint: uri.toString());
  }

  String _safeFileName(String value) {
    final safe = value.trim().replaceAll(RegExp(r'[<>:"/\\|?*]'), '-');
    return safe.isEmpty ? 'report' : safe;
  }

  bool _isSuccess(int? statusCode) =>
      statusCode != null && statusCode >= 200 && statusCode < 300;

  ApiException _exception(int? statusCode, dynamic decoded, String fallback) {
    return ApiException(
      statusCode: statusCode,
      message: _apiService.extractMessage(decoded) ?? fallback,
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }
}
