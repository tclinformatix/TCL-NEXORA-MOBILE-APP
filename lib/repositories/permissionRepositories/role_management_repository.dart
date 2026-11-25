import 'package:dio/dio.dart';

import '../../models/audit_history_models.dart';
import '../../models/permissions/permission_matrix_models.dart';
import '../../models/permissions/role_access_models.dart';
import '../../models/permissions/role_models.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';

/// A page of `permission-check/access-log/`.
class AccessLogPage {
  final List<AuditHistoryEntry> results;
  final int count;

  const AccessLogPage({this.results = const [], this.count = 0});
}

/// The client of everything about roles: the records, what they grant, who
/// holds them, their data scope, bulk grant / revoke and the access log.
class RoleManagementRepository {
  final ApiService _apiService;
  final BackendSource backend;

  RoleManagementRepository({
    required ApiService apiService,
    this.backend = BackendSource.hrm,
  }) : _apiService = apiService;

  /// The most useful sentence of a refusal: `error` / `message`, or a
  /// serializer's first field error (`{name: [role with this name already
  /// exists.]}`).
  String? _messageOf(dynamic decoded) {
    final direct = _apiService.extractMessage(decoded);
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

  dynamic _decode(Response<dynamic> response, String fallbackMessage) {
    final decoded = _apiService.safeDecode(response.data);
    final status = response.statusCode;
    if (status != null && status >= 200 && status < 300) return decoded;
    throw ApiException(
      statusCode: status,
      message: _messageOf(decoded) ?? fallbackMessage,
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Map<String, dynamic> _map(dynamic decoded) =>
      decoded is Map<String, dynamic> ? decoded : {};

  List<Map<String, dynamic>> _list(dynamic decoded) => decoded is List
      ? decoded.whereType<Map>().map((e) => e.cast<String, dynamic>()).toList()
      : const [];

  Future<dynamic> _get(
    String endpoint,
    String fallbackMessage, {
    Map<String, dynamic>? queryParams,
  }) async {
    final response = await _apiService.get(
      endpoint,
      queryParams: queryParams,
      requiresAuth: true,
      backend: backend,
    );
    return _decode(response, fallbackMessage);
  }

  Future<dynamic> _post(
    String endpoint,
    Map<String, dynamic> body,
    String fallbackMessage,
  ) async {
    final response = await _apiService.post(
      endpoint,
      data: body,
      requiresAuth: true,
      backend: backend,
    );
    return _decode(response, fallbackMessage);
  }

  // ── Roles ─────────────────────────────────────────────────────────────────

  /// One page of every role, inactive ones included. [status] is `active` or
  /// `inactive`; [type] is `system` or `custom`.
  Future<RolePage> fetchRoles({
    int page = 1,
    int pageSize = 20,
    String? search,
    String? status,
    String? type,
  }) async {
    final decoded = await _get(
      ApiEndpoints.roleFetch,
      'Failed to fetch roles',
      queryParams: {
        'page': page,
        'page_size': pageSize,
        'search': ?search,
        'status': ?status,
        'type': ?type,
      },
    );
    return RolePage.fromJson(_map(decoded));
  }

  /// One role by id, switched-off ones included (an inactive role is still one
  /// someone opens, to switch it back on). There is no details route a role
  /// manager may call, so it is read from the unpaged list. Null when it no
  /// longer exists.
  Future<RoleModel?> fetchRole(int id) async {
    final decoded = await _get(
      ApiEndpoints.roleFetch,
      'Failed to fetch the role',
      queryParams: {'include_inactive': true},
    );
    for (final row in _list(decoded)) {
      final role = RoleModel.fromJson(row);
      if (role.id == id) return role;
    }
    return null;
  }

  Future<RoleModel> createRole(RoleFormData data) async {
    final decoded = await _post(
      ApiEndpoints.roleCreate,
      data.toJson(),
      'Failed to create the role',
    );
    return RoleModel.fromJson(_map(decoded));
  }

  Future<void> updateRole(int id, RoleFormData data) async {
    final response = await _apiService.put(
      ApiEndpoints.roleUpdate(id),
      data.toJson(),
      requiresAuth: true,
      backend: backend,
    );
    _decode(response, 'Failed to update the role');
  }

  Future<RoleDeleteImpact> fetchDeleteImpact(int id) async {
    final decoded = await _get(
      ApiEndpoints.roleDeleteImpact(id),
      'Could not work out what deleting this role would change',
    );
    return RoleDeleteImpact.fromJson(_map(decoded));
  }

  /// Returns how many assignments went with the role.
  Future<int> deleteRole(int id) async {
    final response = await _apiService.delete(
      ApiEndpoints.roleDelete(id),
      requiresAuth: true,
      backend: backend,
    );
    final data = _map(_decode(response, 'Failed to delete the role'))['data'];
    final count = data is Map ? data['members_unassigned'] : null;
    return count is int ? count : 0;
  }

  Future<AuditHistoryByIdResponse<RoleHistoryModuleData>> fetchHistoryById(
    int id,
  ) async {
    final decoded = await _get(
      ApiEndpoints.roleHistoryById(id),
      'Failed to load history',
    );
    return AuditHistoryByIdResponse.fromJson(
      json: {'history': const [], ..._map(decoded)},
      moduleDataParser: RoleHistoryModuleData.fromJson,
    );
  }

  // ── Permissions ───────────────────────────────────────────────────────────

  /// The feature × action grid of one role. [search] matches feature names,
  /// labels and action names.
  Future<PermissionMatrixData> fetchMatrix(int roleId, {String? search}) async {
    final decoded = await _get(
      ApiEndpoints.permissionMatrix,
      'Failed to load permissions',
      queryParams: {
        'scope': 'role',
        'id': roleId,
        'compact': 1,
        if (search != null && search.isNotEmpty) 'search': search,
      },
    );
    return PermissionMatrixData.fromJson(_map(decoded));
  }

  /// Applies a staged set of grants and revokes. Returns how many of them the
  /// catalogue had no permission for.
  Future<int> applyMatrix(
    int roleId, {
    required List<PermissionPair> grants,
    required List<PermissionPair> revokes,
  }) async {
    List<Map<String, String>> pairs(List<PermissionPair> list) => [
      for (final p in list) {'feature': p.feature, 'action': p.action},
    ];
    final decoded = await _post(ApiEndpoints.rolePermissionSetMatrix, {
      'role_id': roleId,
      'company_ids': const <int>[],
      'grants': pairs(grants),
      'revokes': pairs(revokes),
    }, 'Failed to update permissions');
    final data = _map(decoded)['data'];
    final skipped = data is Map ? data['not_grantable'] : null;
    return skipped is List ? skipped.length : 0;
  }

  // ── Members ───────────────────────────────────────────────────────────────

  /// Everyone the caller may see, with the roles each holds.
  Future<List<DirectoryEmployee>> fetchDirectory() async {
    final decoded = await _get(
      ApiEndpoints.permissionDirectory,
      'Failed to load members',
    );
    return _list(
      _map(decoded)['employees'],
    ).map(DirectoryEmployee.fromJson).toList();
  }

  /// Gives ([add]) or takes away the role from [userIds]. The call succeeds
  /// even when some of them can't be changed; those are returned.
  Future<List<MembershipFailure>> changeMembers(
    int roleId,
    List<String> userIds, {
    required bool add,
  }) async {
    final decoded = await _post(ApiEndpoints.userRoleBulkAssign, {
      'user_ids': userIds,
      add ? 'add_role_ids' : 'remove_role_ids': [roleId],
    }, 'Failed to update membership');
    return _list(
      _map(decoded)['failures'],
    ).map(MembershipFailure.fromJson).toList();
  }

  // ── Data scope ────────────────────────────────────────────────────────────

  Future<ScopeOptions> fetchScopeOptions() async {
    final decoded = await _get(
      ApiEndpoints.permissionScopeOptions,
      'Failed to load companies and locations',
    );
    return ScopeOptions.fromJson(_map(decoded));
  }

  Future<RoleScope> fetchScope(int roleId) async {
    final decoded = await _get(
      ApiEndpoints.roleScopeByRole(roleId),
      'Failed to load data scope',
    );
    return RoleScope.fromRows(decoded);
  }

  Future<void> assignScope(
    int roleId, {
    required List<int> companyIds,
    required List<int> locationIds,
  }) => _post(ApiEndpoints.roleScopeAssign, {
    'role_id': roleId,
    'company_ids': companyIds,
    'location_ids': locationIds,
  }, 'Failed to update data scope');

  Future<void> removeScope(
    int roleId, {
    required List<int> companyIds,
    required List<int> locationIds,
  }) => _post(ApiEndpoints.roleScopeRemove, {
    'role_id': roleId,
    'company_ids': companyIds,
    'location_ids': locationIds,
  }, 'Failed to update data scope');

  // ── Bulk access ───────────────────────────────────────────────────────────

  String _bulkEndpoint(BulkAccessMode mode) => mode == BulkAccessMode.grant
      ? ApiEndpoints.rolePermissionGrantAll
      : ApiEndpoints.rolePermissionRevokeAll;

  /// A dry run: what the change would do. Writes nothing.
  Future<RoleBulkPreview> previewBulk(
    BulkAccessMode mode,
    RoleBulkRequest request,
  ) async {
    final decoded = await _post(_bulkEndpoint(mode), {
      ...request.toJson(),
      'dry_run': true,
    }, 'Could not preview this change');
    return RoleBulkPreview.fromJson(_map(decoded));
  }

  Future<BulkOperation> runBulk(
    BulkAccessMode mode,
    RoleBulkRequest request, {
    required String reason,
    required String confirmText,
  }) async {
    final decoded = await _post(_bulkEndpoint(mode), {
      ...request.toJson(),
      'reason': reason,
      'confirm_text': confirmText,
    }, 'The bulk change failed');
    final data = _map(decoded)['data'];
    return BulkOperation.fromJson(
      data is Map ? data.cast<String, dynamic>() : const {},
    );
  }

  Future<BulkOperationPage> fetchOperations({
    int page = 1,
    int pageSize = 10,
  }) async {
    final decoded = await _get(
      ApiEndpoints.permissionBulkOperationFetch,
      'Failed to load operations',
      queryParams: {'target_type': 'ROLE', 'page': page, 'page_size': pageSize},
    );
    return BulkOperationPage.fromJson(_map(decoded));
  }

  /// A 409 carries `conflicts` in [ApiException.details]; [force] discards the
  /// later changes too.
  Future<void> undoOperation(int id, {bool force = false}) => _post(
    ApiEndpoints.permissionBulkOperationUndo(id),
    force ? {'force': true} : {},
    'Undo failed',
  );

  // ── Access log ────────────────────────────────────────────────────────────

  /// Who changed access recently, across the whole module.
  Future<AccessLogPage> fetchAccessLog({
    int page = 1,
    int pageSize = 15,
    String? action,
    String? actor,
    String? search,
  }) async {
    final decoded = _map(
      await _get(
        ApiEndpoints.permissionAccessLog,
        'Failed to load the access log',
        queryParams: {
          'page': page,
          'page_size': pageSize,
          'action': ?action,
          if (actor != null && actor.isNotEmpty) 'actor': actor,
          if (search != null && search.isNotEmpty) 'search': search,
        },
      ),
    );
    final count = decoded['count'];
    return AccessLogPage(
      results: _list(
        decoded['results'],
      ).map(AuditHistoryEntry.fromJson).toList(),
      count: count is int ? count : 0,
    );
  }
}
