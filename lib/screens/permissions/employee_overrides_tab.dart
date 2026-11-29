import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../providers/permissionProviders/employee_access_details_provider.dart';
import '../../providers/permissionProviders/employee_overrides_provider.dart';
import 'shared/permission_grid_tab.dart';

/// What is granted or denied to the person directly, over what their roles
/// give.
class EmployeeOverridesTab extends StatelessWidget {
  final Future<void> Function() onChanged;

  const EmployeeOverridesTab({super.key, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return PermissionGridTab<EmployeeOverridesProvider>(
      canEdit: context.watch<EmployeeAccessDetailsProvider>().canEditOverrides,
      directOverrides: true,
      onReason: (reason) =>
          context.read<EmployeeOverridesProvider>().reason = reason,
      onChanged: onChanged,
    );
  }
}
