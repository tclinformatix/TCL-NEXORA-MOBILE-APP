import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../providers/permissionProviders/role_details_provider.dart';
import '../../providers/permissionProviders/role_matrix_provider.dart';
import 'shared/permission_grid_tab.dart';

/// What the role grants.
class RolePermissionsTab extends StatelessWidget {
  final Future<void> Function() onChanged;

  const RolePermissionsTab({super.key, required this.onChanged});

  @override
  Widget build(BuildContext context) => PermissionGridTab<RoleMatrixProvider>(
    canEdit: context.watch<RoleDetailsProvider>().canEditPermissions,
    onChanged: onChanged,
  );
}
