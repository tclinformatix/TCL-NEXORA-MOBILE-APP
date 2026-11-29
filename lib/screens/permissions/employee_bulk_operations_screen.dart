import 'package:material_ui/material_ui.dart';

import '../../providers/permissionProviders/employee_bulk_operations_provider.dart';
import '../../routes/app_routes.dart';
import 'shared/bulk_operations_view.dart';

/// Bulk grant / revoke on employees. Opened from Employee Permissions.
class EmployeeBulkOperationsScreen extends StatelessWidget {
  const EmployeeBulkOperationsScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      const BulkOperationsView<EmployeeBulkOperationsProvider>(
        currentRoute: AppRoutes.employeePermissions,
        backTooltip: 'Back to employee permissions',
        noun: 'employee',
      );
}
