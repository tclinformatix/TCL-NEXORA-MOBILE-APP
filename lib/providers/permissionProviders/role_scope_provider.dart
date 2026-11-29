import '../../models/permissions/role_access_models.dart';
import '../../repositories/permissionRepositories/role_management_repository.dart';
import 'permission_scope_provider.dart';

export 'permission_scope_provider.dart';

/// The data scope of one role.
class RoleScopeProvider extends PermissionScopeProvider {
  final RoleManagementRepository _repository;
  final int roleId;

  RoleScopeProvider({
    required RoleManagementRepository repository,
    required this.roleId,
  }) : _repository = repository;

  @override
  Future<ScopeOptions> fetchOptions() => _repository.fetchScopeOptions();

  @override
  Future<RoleScope> fetchCurrent() => _repository.fetchScope(roleId);

  @override
  Future<void> assign(List<int> companyIds, List<int> locationIds) =>
      _repository.assignScope(
        roleId,
        companyIds: companyIds,
        locationIds: locationIds,
      );

  @override
  Future<void> remove(List<int> companyIds, List<int> locationIds) =>
      _repository.removeScope(
        roleId,
        companyIds: companyIds,
        locationIds: locationIds,
      );
}
