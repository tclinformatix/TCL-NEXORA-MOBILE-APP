import 'package:dio/dio.dart' show CancelToken;
import '../../models/audit_history_models.dart';
import '../../models/permissions/permission_matrix_models.dart';
import '../../models/permissions/role_access_models.dart';
import '../../models/permissions/role_models.dart';
import '../../utils/api_endpoints.dart';
import 'permission_repository.dart';

export 'permission_repository.dart';

/// A page of `permission-check/access-log/`.
class AccessLogPage {
  final List<AuditHistoryEntry> results;
  final int count;

  const AccessLogPage({this.results = const [], this.count = 0});
}

/// The client of everything about roles: the records, what they grant, who
/// holds them, their data scope, bulk grant / revoke and the access log.
class RoleManagementRepository extends PermissionRepository {
  RoleManagementRepository({required super.apiService, super.backend});

  @override
  String get operationTargetType => 'ROLE';

  // ── Roles ─────────────────────────────────────────────────────────────────

  /// One page of every role, inactive ones included. [status] is `active` or
  /// `inactive`; [type] is `system` or `custom`.
  Future<RolePage> fetchRoles({
    int page = 1,
    int pageSize = 20,
    String? search,
    String? status,
    String? type,
    CancelToken? cancelToken,
  }) async {
    final decoded = await getJson(
      ApiEndpoints.roleFetch,
      'Failed to fetch roles',
      queryParams: {
        'page': page,
        'page_size': pageSize,
        'search': ?search,
        'status': ?status,
        'type': ?type,
      },
      cancelToken: cancelToken,
    );
    return RolePage.fromJson(asMap(decoded));
  }

  /// One role by id, switched-off ones included (an inactive role is still one
  /// someone opens, to switch it back on). There is no details route a role
  /// manager may call, so it is read from the unpaged list. Null when it no
  /// longer exists.
  Future<RoleModel?> fetchRole(int id) async {
    final decoded = await getJson(
      ApiEndpoints.roleFetch,
      'Failed to fetch the role',
      queryParams: {'include_inactive': true},
    );
    for (final row in asList(decoded)) {
      final role = RoleModel.fromJson(row);
      if (role.id == id) return role;
    }
    return null;
  }

  Future<RoleModel> createRole(RoleFormData data) async {
    final decoded = await postJson(
      ApiEndpoints.roleCreate,
      data.toJson(),
      'Failed to create the role',
    );
    return RoleModel.fromJson(asMap(decoded));
  }

  Future<void> updateRole(int id, RoleFormData data) async {
    final response = await apiService.put(
      ApiEndpoints.roleUpdate(id),
      data.toJson(),
      requiresAuth: true,
      backend: backend,
    );
    decode(response, 'Failed to update the role');
  }

  Future<RoleDeleteImpact> fetchDeleteImpact(int id) async {
    final decoded = await getJson(
      ApiEndpoints.roleDeleteImpact(id),
      'Could not work out what deleting this role would change',
    );
    return RoleDeleteImpact.fromJson(asMap(decoded));
  }

  /// Returns how many assignments went with the role.
  Future<int> deleteRole(int id) async {
    final response = await apiService.delete(
      ApiEndpoints.roleDelete(id),
      requiresAuth: true,
      backend: backend,
    );
    final data = asMap(decode(response, 'Failed to delete the role'))['data'];
    final count = data is Map ? data['members_unassigned'] : null;
    return count is int ? count : 0;
  }

  Future<AuditHistoryByIdResponse<RoleHistoryModuleData>> fetchHistoryById(
    int id,
  ) async {
    final decoded = await getJson(
      ApiEndpoints.roleHistoryById(id),
      'Failed to load history',
    );
    return AuditHistoryByIdResponse.fromJson(
      json: {'history': const [], ...asMap(decoded)},
      moduleDataParser: RoleHistoryModuleData.fromJson,
    );
  }

  // ── Permissions ───────────────────────────────────────────────────────────

  /// The feature × action grid of one role. [search] matches feature names,
  /// labels and action names.
  Future<PermissionMatrixData> fetchMatrix(int roleId, {String? search}) =>
      fetchGrid('role', roleId, search: search);

  /// Applies a staged set of grants and revokes. Returns how many of them the
  /// catalogue had no permission for.
  Future<int> applyMatrix(
    int roleId, {
    required List<PermissionPair> grants,
    required List<PermissionPair> revokes,
  }) async {
    final decoded = await postJson(ApiEndpoints.rolePermissionSetMatrix, {
      'role_id': roleId,
      'company_ids': const <int>[],
      'grants': encodePairs(grants),
      'revokes': encodePairs(revokes),
    }, 'Failed to update permissions');
    return notGrantableCount(decoded);
  }

  // ── Members ───────────────────────────────────────────────────────────────

  /// Everyone the caller may see, with the roles each holds.
  Future<List<DirectoryEmployee>> fetchDirectory() async {
    final decoded = await getJson(
      ApiEndpoints.permissionDirectory,
      'Failed to load members',
    );
    return asList(
      asMap(decoded)['employees'],
    ).map(DirectoryEmployee.fromJson).toList();
  }

  /// Gives ([add]) or takes away the role from [userIds]. The call succeeds
  /// even when some of them can't be changed; those are returned.
  Future<List<MembershipFailure>> changeMembers(
    int roleId,
    List<String> userIds, {
    required bool add,
  }) async {
    final decoded = await postJson(ApiEndpoints.userRoleBulkAssign, {
      'user_ids': userIds,
      add ? 'add_role_ids' : 'remove_role_ids': [roleId],
    }, 'Failed to update membership');
    return asList(
      asMap(decoded)['failures'],
    ).map(MembershipFailure.fromJson).toList();
  }

  // ── Data scope ────────────────────────────────────────────────────────────

  Future<RoleScope> fetchScope(int roleId) async {
    final decoded = await getJson(
      ApiEndpoints.roleScopeByRole(roleId),
      'Failed to load data scope',
    );
    return RoleScope.fromRows(decoded);
  }

  Future<void> assignScope(
    int roleId, {
    required List<int> companyIds,
    required List<int> locationIds,
  }) => postJson(ApiEndpoints.roleScopeAssign, {
    'role_id': roleId,
    'company_ids': companyIds,
    'location_ids': locationIds,
  }, 'Failed to update data scope');

  Future<void> removeScope(
    int roleId, {
    required List<int> companyIds,
    required List<int> locationIds,
  }) => postJson(ApiEndpoints.roleScopeRemove, {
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
    final decoded = await postJson(_bulkEndpoint(mode), {
      ...request.toJson(),
      'dry_run': true,
    }, 'Could not preview this change');
    return RoleBulkPreview.fromJson(asMap(decoded));
  }

  Future<BulkOperation> runBulk(
    BulkAccessMode mode,
    RoleBulkRequest request, {
    required String reason,
    required String confirmText,
  }) async {
    final decoded = await postJson(_bulkEndpoint(mode), {
      ...request.toJson(),
      'reason': reason,
      'confirm_text': confirmText,
    }, 'The bulk change failed');
    final data = asMap(decoded)['data'];
    return BulkOperation.fromJson(
      data is Map ? data.cast<String, dynamic>() : const {},
    );
  }

  // ── Access log ────────────────────────────────────────────────────────────

  /// Who changed access recently, across the whole module.
  Future<AccessLogPage> fetchAccessLog({
    int page = 1,
    int pageSize = 15,
    String? action,
    String? actor,
    String? search,
    CancelToken? cancelToken,
  }) async {
    final decoded = asMap(
      await getJson(
        ApiEndpoints.permissionAccessLog,
        'Failed to load the access log',
        queryParams: {
          'page': page,
          'page_size': pageSize,
          'action': ?action,
          if (actor != null && actor.isNotEmpty) 'actor': actor,
          if (search != null && search.isNotEmpty) 'search': search,
        },
        cancelToken: cancelToken,
      ),
    );
    final count = decoded['count'];
    return AccessLogPage(
      results: asList(
        decoded['results'],
      ).map(AuditHistoryEntry.fromJson).toList(),
      count: count is int ? count : 0,
    );
  }
}
