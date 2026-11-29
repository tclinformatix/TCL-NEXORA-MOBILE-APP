import '../../repositories/permissionRepositories/employee_permission_repository.dart';
import '../../utils/permission_registry.dart';
import 'bulk_operations_provider.dart';

export 'bulk_operations_provider.dart';

/// The restore points of bulk changes to employees.
class EmployeeBulkOperationsProvider extends BulkOperationsProvider {
  EmployeeBulkOperationsProvider({
    required EmployeePermissionRepository repository,
  }) : super(
         repository: repository,
         feature: PermissionFeature.employeePermissions,
       );
}
