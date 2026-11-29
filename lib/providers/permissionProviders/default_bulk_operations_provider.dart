import '../../models/permission_models.dart';
import '../../repositories/permissionRepositories/default_permission_repository.dart';
import '../../utils/permission_registry.dart';
import 'bulk_operations_provider.dart';

export 'bulk_operations_provider.dart';

/// The restore points of default-permission changes: role syncs and back-fills.
/// Listed with `view`; undone with `update`.
class DefaultBulkOperationsProvider extends BulkOperationsProvider {
  DefaultBulkOperationsProvider({
    required DefaultPermissionRepository repository,
  }) : super(
         repository: repository,
         feature: PermissionFeature.defaultPermissions,
       );

  @override
  List<PermissionCheckRequest> get permissionRequests => [
    PermissionCheckRequest(feature, PermissionAction.view),
    PermissionCheckRequest(feature, PermissionAction.update),
  ];

  @override
  bool get hasViewPermission => has(feature, PermissionAction.view);

  @override
  PermissionCheckRequest get requiredPermission =>
      PermissionCheckRequest(feature, PermissionAction.view);

  @override
  bool canUndo(String kind) => has(feature, PermissionAction.update);
}
