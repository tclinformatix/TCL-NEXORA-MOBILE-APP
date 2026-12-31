import 'package:dio/dio.dart' show CancelToken;

import '../../models/audit_history_models.dart';
import '../../models/requisitionManagement/requisition_utils_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../services/api_service.dart';
import '../../utils/api_exception.dart';

export 'package:dio/dio.dart' show CancelToken;
import '../../models/common/erp_utils_models.dart';

/// One page of a list.
class ErpPage<T> {
  final List<T> results;
  final int currentPage;
  final int totalPages;

  /// How many rows the server has in all.
  final int count;

  /// The whole response, for what a list sends besides its rows, such as
  /// totals.
  final Map<String, dynamic> raw;

  const ErpPage({
    required this.results,
    this.currentPage = 1,
    this.totalPages = 1,
    this.count = 0,
    this.raw = const {},
  });

  /// Reads the server's paginated response.
  factory ErpPage.fromJson(
    Map<String, dynamic> json,
    T Function(Map<String, dynamic>) parse,
  ) => ErpPage(
    results: UtilsPaginatedList.fromJson(json, parse).results,
    count: UtilsPaginatedList.fromJson(json, parse).count,
    currentPage: json['current_page'] as int? ?? 1,
    totalPages: json['total_pages'] as int? ?? 1,
    raw: json,
  );
}

/// What every asset repository does the same way: talking to the ERP, and
/// reading the utils lists and audit histories.
abstract class ErpApiRepository {
  final ApiService _apiService;
  final BackendSource backend;

  ErpApiRepository({
    required ApiService apiService,
    this.backend = BackendSource.erp,
  }) : _apiService = apiService;

  /// The decoded body of a 2xx response; anything else throws.
  dynamic _decode(dynamic response) {
    final decoded = _apiService.safeDecode(response.data);
    final status = response.statusCode as int?;
    if (status != null && status >= 200 && status < 300) return decoded;
    throw ApiException(
      statusCode: status,
      message: _apiService.extractMessage(decoded),
      details: decoded,
    );
  }

  static Map<String, dynamic> _map(dynamic value) =>
      value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

  Future<Map<String, dynamic>> getJson(
    String endpoint, [
    Map<String, dynamic>? params,
    CancelToken? cancelToken,
  ]) async => _map(
    _decode(
      await _apiService.get(
        endpoint,
        queryParams: params,
        requiresAuth: true,
        backend: backend,
        cancelToken: cancelToken,
      ),
    ),
  );

  /// An answer that is a bare list of records.
  Future<List<Map<String, dynamic>>> getRows(
    String endpoint, [
    Map<String, dynamic>? params,
  ]) async {
    final decoded = _decode(
      await _apiService.get(
        endpoint,
        queryParams: params,
        requiresAuth: true,
        backend: backend,
      ),
    );
    return [
      if (decoded is List)
        for (final row in decoded)
          if (row is Map) Map<String, dynamic>.from(row),
    ];
  }

  Future<Map<String, dynamic>> postJson(
    String endpoint,
    Map<String, dynamic> data,
  ) async => _map(
    _decode(
      await _apiService.post(
        endpoint,
        data: data,
        requiresAuth: true,
        backend: backend,
      ),
    ),
  );

  Future<void> putJson(String endpoint, Map<String, dynamic> data) async {
    _decode(
      await _apiService.put(
        endpoint,
        data,
        requiresAuth: true,
        backend: backend,
      ),
    );
  }

  Future<void> patchJson(String endpoint, Map<String, dynamic> data) async {
    _decode(
      await _apiService.patch(
        endpoint,
        data: data,
        requiresAuth: true,
        backend: backend,
      ),
    );
  }

  Future<void> deleteAt(String endpoint) async {
    _decode(
      await _apiService.delete(endpoint, requiresAuth: true, backend: backend),
    );
  }

  /// The full address of [endpoint] on this repository's host, for a file the
  /// download manager fetches.
  String absoluteUrl(String endpoint) =>
      _apiService.absoluteUrl(backend: backend, endpoint: endpoint);

  Future<ErpStatic> fetchStatic(String utilsEndpoint) async =>
      ErpStatic.fromJson(await getJson(utilsEndpoint, {'static': 'true'}));

  /// One page of the utils list [key].
  Future<UtilsPaginatedList<T>> fetchUtilsPage<T>({
    required String endpoint,
    required String key,
    required String companyId,
    required T Function(Map<String, dynamic>) parse,
    required String Function(T) searchText,
    String? search,

    /// The query parameter the server searches [key] by, when it is not
    /// `<key>_search` (the items are searched by `item_search`).
    String? searchParam,
    Map<String, dynamic>? pageParams,
    Map<String, dynamic> params = const {},
  }) async {
    final decoded = await getJson(endpoint, {
      'company_id': companyId,
      ...params,
      key: 'true',
      searchParam ?? '${key}_search': ?search,
      ...?pageParams,
    });
    final page = requisitionUtilsPage(decoded[key], parse);
    if (decoded[key] is! List || search == null) return page;

    // An ERP without the utils refactor ignores the search and sends the
    // whole list, so it is narrowed here.
    final needle = search.toLowerCase();
    final matches = page.results
        .where((item) => searchText(item).toLowerCase().contains(needle))
        .toList(growable: false);
    return UtilsPaginatedList<T>(
      count: matches.length,
      next: null,
      results: matches,
    );
  }

  Future<AuditHistoryByIdResponse<Object>> fetchHistory(
    String endpoint,
  ) async => AuditHistoryByIdResponse<Object>.fromJson(
    json: await getJson(endpoint),
    moduleDataParser: (json) => json,
  );
}
