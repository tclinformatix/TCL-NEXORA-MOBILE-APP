import '../../models/permissions/permission_matrix_models.dart';
import '../../repositories/permissionRepositories/role_management_repository.dart';
import 'permission_grid_provider.dart';

export 'permission_grid_provider.dart';

/// What one role grants. The summary and overview read the same grid.
class RoleMatrixProvider extends PermissionGridProvider {
  final RoleManagementRepository _repository;
  final int roleId;

  RoleMatrixProvider({
    required RoleManagementRepository repository,
    required this.roleId,
  }) : _repository = repository;

  @override
  Future<PermissionMatrixData> fetchGrid({String? search}) =>
      _repository.fetchMatrix(roleId, search: search);

  @override
  Future<int> sendDraft() => _repository.applyMatrix(
    roleId,
    grants: draft.grants,
    revokes: draft.revokes,
  );
}
