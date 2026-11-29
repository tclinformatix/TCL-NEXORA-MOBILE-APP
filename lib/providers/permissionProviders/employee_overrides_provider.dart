import '../../models/permissions/permission_matrix_models.dart';
import '../../repositories/permissionRepositories/employee_permission_repository.dart';
import 'permission_grid_provider.dart';

export 'permission_grid_provider.dart';

/// One person's direct grants and denies, over what their roles give.
class EmployeeOverridesProvider extends PermissionGridProvider {
  final EmployeePermissionRepository _repository;
  final String userId;

  EmployeeOverridesProvider({
    required EmployeePermissionRepository repository,
    required this.userId,
  }) : _repository = repository;

  /// Stored with the next apply.
  String reason = '';

  @override
  Future<PermissionMatrixData> fetchGrid({String? search}) =>
      _repository.fetchMatrix(userId, search: search);

  @override
  Future<int> sendDraft() async {
    final skipped = await _repository.applyMatrix(
      userId,
      grants: draft.grants,
      revokes: draft.revokes,
      denies: draft.denies,
      undenies: draft.undenies,
      reason: reason.trim(),
    );
    reason = '';
    return skipped;
  }
}
