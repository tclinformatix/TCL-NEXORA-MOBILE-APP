import '../../models/permissions/role_access_models.dart';
import '../../repositories/permissionRepositories/employee_permission_repository.dart';
import 'permission_scope_provider.dart';

export 'permission_scope_provider.dart';

/// One person's data scope. Their working company and location stay.
class EmployeeScopeProvider extends PermissionScopeProvider {
  final EmployeePermissionRepository _repository;
  final String userId;

  /// The working company and location, from the directory entry.
  final Set<int> Function() workingCompanyIds;
  final Set<int> Function() workingLocationIds;

  EmployeeScopeProvider({
    required EmployeePermissionRepository repository,
    required this.userId,
    required this.workingCompanyIds,
    required this.workingLocationIds,
  }) : _repository = repository;

  @override
  Set<int> get protectedCompanyIds => workingCompanyIds();

  @override
  Set<int> get protectedLocationIds => workingLocationIds();

  @override
  Future<ScopeOptions> fetchOptions() => _repository.fetchScopeOptions();

  @override
  Future<RoleScope> fetchCurrent() => _repository.fetchScope(userId);

  @override
  Future<void> assign(List<int> companyIds, List<int> locationIds) =>
      _repository.assignScope(
        userId,
        companyIds: companyIds,
        locationIds: locationIds,
      );

  @override
  Future<void> remove(List<int> companyIds, List<int> locationIds) =>
      _repository.removeScope(
        userId,
        companyIds: companyIds,
        locationIds: locationIds,
      );
}
