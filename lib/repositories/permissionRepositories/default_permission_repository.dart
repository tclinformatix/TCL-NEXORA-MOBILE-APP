import 'package:dio/dio.dart' show CancelToken;
import '../../models/permissions/default_permission_models.dart';
import '../../models/permissions/permission_matrix_models.dart';
import '../../models/permissions/role_access_models.dart';
import '../../utils/api_endpoints.dart';
import 'permission_repository.dart';

export 'permission_repository.dart';

/// `default-permission/`: the default role's grid and coverage. The server pins
/// every call to that role, so no id is ever sent.
class DefaultPermissionRepository extends PermissionRepository {
  DefaultPermissionRepository({required super.apiService, super.backend});

  /// Not sent: the default operations have an endpoint of their own.
  @override
  String get operationTargetType => 'USER';

  Future<DefaultCoverage> fetchSummary() async {
    final decoded = await getJson(
      ApiEndpoints.defaultPermissionSummary,
      'Failed to load default permissions',
    );
    return DefaultCoverage.fromJson(asMap(decoded));
  }

  Future<PermissionMatrixData> fetchMatrix({String? search}) async {
    final decoded = await getJson(
      ApiEndpoints.defaultPermissionMatrix,
      'Failed to load permissions',
      queryParams: {
        'compact': 1,
        if (search != null && search.isNotEmpty) 'search': search,
      },
    );
    return PermissionMatrixData.fromJson(asMap(decoded));
  }

  /// Answers how many pairs the catalogue had no permission for.
  Future<int> applyMatrix({
    required List<PermissionPair> grants,
    required List<PermissionPair> revokes,
  }) async {
    final decoded = await postJson(ApiEndpoints.defaultPermissionSetMatrix, {
      'grants': encodePairs(grants),
      'revokes': encodePairs(revokes),
    }, 'Failed to update permissions');
    return notGrantableCount(decoded);
  }

  /// Gives the default role to every active employee who lacks it, leaving a
  /// restore point.
  Future<BulkOperation> applyToMissing({String reason = ''}) async {
    final decoded = await postJson(ApiEndpoints.defaultPermissionApply, {
      'missing_only': true,
      'reason': reason,
    }, 'Failed to apply default permissions');
    final data = asMap(decoded)['data'];
    return BulkOperation.fromJson(
      data is Map ? data.cast<String, dynamic>() : const {},
    );
  }

  /// No `target_type`: syncing the role and back-filling people both belong.
  @override
  Future<BulkOperationPage> fetchOperations({
    int page = 1,
    int pageSize = 10,
    CancelToken? cancelToken,
  }) async {
    final decoded = await getJson(
      ApiEndpoints.defaultPermissionOperations,
      'Failed to load operations',
      queryParams: {'page': page, 'page_size': pageSize},
      cancelToken: cancelToken,
    );
    return BulkOperationPage.fromJson(asMap(decoded));
  }

  @override
  Future<void> undoOperation(int id, {bool force = false}) => postJson(
    ApiEndpoints.defaultPermissionUndo(id),
    force ? {'force': true} : {},
    'Undo failed',
  );
}
