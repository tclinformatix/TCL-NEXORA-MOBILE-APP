import 'package:material_ui/material_ui.dart';

import '../../providers/permissionProviders/default_bulk_operations_provider.dart';
import '../../routes/app_routes.dart';
import 'shared/bulk_operations_view.dart';

/// The restore points of default-permission changes, each undoable.
class DefaultOperationsScreen extends StatelessWidget {
  const DefaultOperationsScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      const BulkOperationsView<DefaultBulkOperationsProvider>(
        currentRoute: AppRoutes.defaultPermissions,
        backTooltip: 'Back to Default Permissions',
        noun: 'employee',
        title: 'Operations',
        subtitle: 'Default role changes and back-fills',
      );
}
