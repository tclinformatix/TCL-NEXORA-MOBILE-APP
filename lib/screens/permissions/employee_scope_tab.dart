import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../providers/permissionProviders/employee_access_details_provider.dart';
import '../../providers/permissionProviders/employee_scope_provider.dart';
import 'shared/permission_scope_tab.dart';

/// Which companies and locations the person sees records of.
class EmployeeScopeTab extends StatelessWidget {
  final Future<void> Function() onChanged;

  const EmployeeScopeTab({super.key, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final details = context.watch<EmployeeAccessDetailsProvider>();

    return PermissionScopeTab<EmployeeScopeProvider>(
      canAdd: details.canAddScope,
      canRemove: details.canRemoveScope,
      lockedMessage: details.canAddScope && !details.canRemoveScope
          ? 'Only a superuser can take access away from a data scope.'
          : null,
      onChanged: onChanged,
    );
  }
}
