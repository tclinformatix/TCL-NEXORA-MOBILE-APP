import '../../models/audit_history_models.dart';
import '../../models/permissions/employee_access_models.dart';
import '../../models/permissions/permission_matrix_models.dart';
import '../../models/permissions/role_access_models.dart';
import '../../models/permissions/role_models.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import 'permission_repository.dart';

export 'permission_repository.dart';

/// The client of everything about one person's access: the directory, what they
/// can do and why, their roles, direct overrides, data scope and bulk grant /
/// revoke.
class EmployeePermissionRepository extends PermissionRepository {
  EmployeePermissionRepository({required super.apiService, super.backend});

  @override
  String get operationTargetType => 'USER';

  // ── Directory ─────────────────────────────────────────────────────────────

  /// Everyone the caller may see, in one light call.
  Future<PermissionDirectory> fetchDirectory() async {
    final decoded = await getJson(
      ApiEndpoints.permissionDirectory,
      'Failed to load employees',
    );
    return PermissionDirectory.fromJson(asMap(decoded));
  }

  /// One person's directory row. Null when there is no such employee the
  /// caller may see.
  Future<DirectoryEmployee?> fetchEmployee(String userId) async {
    try {
      final decoded = await getJson(
        ApiEndpoints.permissionDirectoryEntry(userId),
        'Failed to load the employee',
      );
      final row = asMap(decoded)['employee'];
      return row is Map
          ? DirectoryEmployee.fromJson(row.cast<String, dynamic>())
          : null;
    } on ApiException catch (e) {
      if (e.statusCode == 404) return null;
      rethrow;
    }
  }

  Future<EffectiveAccess> fetchEffective(String userId) async {
    final decoded = await getJson(
      ApiEndpoints.permissionEffective(userId),
      'Failed to load effective access',
    );
    return EffectiveAccess.fromJson(asMap(decoded));
  }

  Future<AuditHistoryByIdResponse<Object>> fetchHistoryById(
    String userId,
  ) async {
    final decoded = await getJson(
      ApiEndpoints.userPermissionHistory(userId),
      'Failed to load history',
    );
    return AuditHistoryByIdResponse<Object>.fromJson(
      json: {'history': const [], ...asMap(decoded)},
      moduleDataParser: (json) => json,
    );
  }

  // ── Roles ─────────────────────────────────────────────────────────────────

  /// Every active role, A–Z: what the role pickers offer.
  Future<List<RoleModel>> fetchRoles() async {
    final decoded = await getJson(
      ApiEndpoints.roleFetch,
      'Failed to load roles',
    );
    return asList(decoded).map(RoleModel.fromJson).toList();
  }

  /// Gives and takes away roles for [userIds] in one call. It succeeds even
  /// when some people can't be changed; those are returned.
  Future<List<MembershipFailure>> changeRoles(
    List<String> userIds, {
    List<int> add = const [],
    List<int> remove = const [],
  }) async {
    final decoded = await postJson(ApiEndpoints.userRoleBulkAssign, {
      'user_ids': userIds,
      'add_role_ids': add,
      'remove_role_ids': remove,
    }, 'Failed to update roles');
    return asList(
      asMap(decoded)['failures'],
    ).map(MembershipFailure.fromJson).toList();
  }

  // ── Direct overrides ──────────────────────────────────────────────────────

  Future<PermissionMatrixData> fetchMatrix(String userId, {String? search}) =>
      fetchGrid('user', userId, search: search);

  /// Applies a staged set of direct grants and denies. Returns how many of them
  /// the catalogue had no permission for.
  Future<int> applyMatrix(
    String userId, {
    List<PermissionPair> grants = const [],
    List<PermissionPair> revokes = const [],
    List<PermissionPair> denies = const [],
    List<PermissionPair> undenies = const [],
    String? reason,
  }) async {
    final decoded = await postJson(ApiEndpoints.userPermissionSetMatrix, {
      'user_id': userId,
      'company_ids': const <int>[],
      'grants': encodePairs(grants),
      'revokes': encodePairs(revokes),
      'denies': encodePairs(denies),
      'undenies': encodePairs(undenies),
      if (reason != null && reason.isNotEmpty) 'reason': reason,
    }, 'Failed to update permissions');
    return notGrantableCount(decoded);
  }

  // ── Data scope ────────────────────────────────────────────────────────────

  Future<RoleScope> fetchScope(String userId) async {
    final decoded = await getJson(
      ApiEndpoints.userScopeByUser(userId),
      'Failed to load data scope',
    );
    return RoleScope.fromRows(decoded);
  }

  Future<void> assignScope(
    String userId, {
    required List<int> companyIds,
    required List<int> locationIds,
  }) => postJson(ApiEndpoints.userScopeAssign, {
    'user_id': userId,
    'company_ids': companyIds,
    'location_ids': locationIds,
  }, 'Failed to update data scope');

  Future<void> removeScope(
    String userId, {
    required List<int> companyIds,
    required List<int> locationIds,
  }) => postJson(ApiEndpoints.userScopeRemove, {
    'user_id': userId,
    'company_ids': companyIds,
    'location_ids': locationIds,
  }, 'Failed to update data scope');

  // ── Bulk access ───────────────────────────────────────────────────────────

  String _bulkEndpoint(BulkAccessMode mode) => mode == BulkAccessMode.grant
      ? ApiEndpoints.userPermissionGrantAll
      : ApiEndpoints.userPermissionRevokeAll;

  /// A dry run: what the change would do. Writes nothing.
  Future<UserBulkPreview> previewBulk(
    BulkAccessMode mode,
    UserBulkRequest request,
  ) async {
    final decoded = await postJson(_bulkEndpoint(mode), {
      ...request.toJson(mode),
      'dry_run': true,
    }, 'Could not preview this change');
    return UserBulkPreview.fromJson(asMap(decoded));
  }

  Future<BulkOperation> runBulk(
    BulkAccessMode mode,
    UserBulkRequest request, {
    required String reason,
    required String confirmText,
  }) async {
    final decoded = await postJson(_bulkEndpoint(mode), {
      ...request.toJson(mode),
      'reason': reason,
      'confirm_text': confirmText,
    }, 'The bulk change failed');
    final data = asMap(decoded)['data'];
    return BulkOperation.fromJson(
      data is Map ? data.cast<String, dynamic>() : const {},
    );
  }
}
