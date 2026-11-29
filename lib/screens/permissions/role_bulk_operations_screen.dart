import 'package:material_ui/material_ui.dart';

import '../../providers/permissionProviders/role_bulk_operations_provider.dart';
import '../../routes/app_routes.dart';
import 'shared/bulk_operations_view.dart';

/// Bulk grant / revoke on roles. Opened from Role Management.
class RoleBulkOperationsScreen extends StatelessWidget {
  const RoleBulkOperationsScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      const BulkOperationsView<RoleBulkOperationsProvider>(
        currentRoute: AppRoutes.roleManagement,
        backTooltip: 'Back to role management',
        noun: 'role',
      );
}
