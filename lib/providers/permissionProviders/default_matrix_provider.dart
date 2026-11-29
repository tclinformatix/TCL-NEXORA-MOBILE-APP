import '../../models/permissions/permission_matrix_models.dart';
import '../../repositories/permissionRepositories/default_permission_repository.dart';
import 'permission_grid_provider.dart';

export 'permission_grid_provider.dart';

/// What the default role grants.
class DefaultMatrixProvider extends PermissionGridProvider {
  final DefaultPermissionRepository _repository;

  DefaultMatrixProvider({required DefaultPermissionRepository repository})
    : _repository = repository;

  @override
  Future<PermissionMatrixData> fetchGrid({String? search}) =>
      _repository.fetchMatrix(search: search);

  @override
  Future<int> sendDraft() =>
      _repository.applyMatrix(grants: draft.grants, revokes: draft.revokes);
}
