import '../../repositories/permissionRepositories/role_management_repository.dart';
import '../../utils/permission_registry.dart';
import 'bulk_operations_provider.dart';

export 'bulk_operations_provider.dart';

/// The restore points of bulk changes to roles.
class RoleBulkOperationsProvider extends BulkOperationsProvider {
  RoleBulkOperationsProvider({required RoleManagementRepository repository})
    : super(repository: repository, feature: PermissionFeature.rolePermissions);
}
