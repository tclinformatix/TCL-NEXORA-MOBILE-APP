import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../models/permissions/permission_matrix_models.dart';
import '../../models/permissions/role_access_models.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';

/// What the permission features' clients share: how the service answers, the
/// grid, the scope options and the restore points of bulk changes.
abstract class PermissionRepository {
  @protected
  final ApiService apiService;
  final BackendSource backend;

  PermissionRepository({
    required this.apiService,
    this.backend = BackendSource.hrm,
  });

  /// `ROLE` or `USER`: whose bulk changes [fetchOperations] lists.
  String get operationTargetType;

  /// The most useful sentence of a refusal: `error` / `message`, or a
  /// serializer's first field error (`{name: [role with this name already
  /// exists.]}`).
  String? _messageOf(dynamic decoded) {
    final direct = apiService.extractMessage(decoded);
    if (direct != null) return direct;
    if (decoded is! Map) return null;
    for (final entry in decoded.entries) {
      final value = entry.value;
      if (value is! List || value.isEmpty || value.first is! String) continue;
      final text = value.first as String;
      if (text.isEmpty) continue;
      final sentence = '${text[0].toUpperCase()}${text.substring(1)}';
      return entry.key == 'non_field_errors'
          ? sentence
          : '${entry.key.toString().replaceAll('_', ' ')}: $sentence';
    }
    return null;
  }

  /// The body of a successful [response]; an [ApiException] otherwise.
  @protected
  dynamic decode(Response<dynamic> response, String fallbackMessage) {
    final decoded = apiService.safeDecode(response.data);
    final status = response.statusCode;
    if (status != null && status >= 200 && status < 300) return decoded;
    throw ApiException(
      statusCode: status,
      message: _messageOf(decoded) ?? fallbackMessage,
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  @protected
  Map<String, dynamic> asMap(dynamic decoded) =>
      decoded is Map<String, dynamic> ? decoded : {};

  @protected
  List<Map<String, dynamic>> asList(dynamic decoded) => decoded is List
      ? decoded.whereType<Map>().map((e) => e.cast<String, dynamic>()).toList()
      : const [];

  @protected
  Future<dynamic> getJson(
    String endpoint,
    String fallbackMessage, {
    Map<String, dynamic>? queryParams,
    CancelToken? cancelToken,
  }) async {
    final response = await apiService.get(
      endpoint,
      queryParams: queryParams,
      requiresAuth: true,
      backend: backend,
      cancelToken: cancelToken,
    );
    return decode(response, fallbackMessage);
  }

  @protected
  Future<dynamic> postJson(
    String endpoint,
    Map<String, dynamic> body,
    String fallbackMessage,
  ) async {
    final response = await apiService.post(
      endpoint,
      data: body,
      requiresAuth: true,
      backend: backend,
    );
    return decode(response, fallbackMessage);
  }

  // ── The grid ──────────────────────────────────────────────────────────────

  /// [scope] is `role` or `user`.
  @protected
  Future<PermissionMatrixData> fetchGrid(
    String scope,
    Object id, {
    String? search,
  }) async {
    final decoded = await getJson(
      ApiEndpoints.permissionMatrix,
      'Failed to load permissions',
      queryParams: {
        'scope': scope,
        'id': id,
        'compact': 1,
        if (search != null && search.isNotEmpty) 'search': search,
      },
    );
    return PermissionMatrixData.fromJson(asMap(decoded));
  }

  @protected
  List<Map<String, String>> encodePairs(List<PermissionPair> pairs) => [
    for (final p in pairs) {'feature': p.feature, 'action': p.action},
  ];

  /// How many staged pairs a `set-matrix` had no permission for.
  @protected
  int notGrantableCount(dynamic decoded) {
    final data = asMap(decoded)['data'];
    final skipped = data is Map ? data['not_grantable'] : null;
    return skipped is List ? skipped.length : 0;
  }

  // ── Data scope ────────────────────────────────────────────────────────────

  Future<ScopeOptions> fetchScopeOptions() async {
    final decoded = await getJson(
      ApiEndpoints.permissionScopeOptions,
      'Failed to load companies and locations',
    );
    return ScopeOptions.fromJson(asMap(decoded));
  }

  // ── Bulk operations ───────────────────────────────────────────────────────

  Future<BulkOperationPage> fetchOperations({
    int page = 1,
    int pageSize = 10,
    CancelToken? cancelToken,
  }) async {
    final decoded = await getJson(
      ApiEndpoints.permissionBulkOperationFetch,
      'Failed to load operations',
      queryParams: {
        'target_type': operationTargetType,
        'page': page,
        'page_size': pageSize,
      },
      cancelToken: cancelToken,
    );
    return BulkOperationPage.fromJson(asMap(decoded));
  }

  /// A 409 carries `conflicts` in [ApiException.details]; [force] discards the
  /// later changes too.
  Future<void> undoOperation(int id, {bool force = false}) => postJson(
    ApiEndpoints.permissionBulkOperationUndo(id),
    force ? {'force': true} : {},
    'Undo failed',
  );
}
