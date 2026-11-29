import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../providers/permissionProviders/role_details_provider.dart';
import '../../providers/permissionProviders/role_scope_provider.dart';
import 'shared/permission_scope_tab.dart';

/// Which companies and locations the role's records are visible for.
class RoleScopeTab extends StatelessWidget {
  final Future<void> Function() onChanged;

  const RoleScopeTab({super.key, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final details = context.watch<RoleDetailsProvider>();
    final role = details.role;
    // The server refuses scope changes on system and inactive roles.
    final locked = role == null || role.isSystemRole || !role.isActive;

    return PermissionScopeTab<RoleScopeProvider>(
      canAdd: !locked && details.canAddScope,
      canRemove: !locked && details.canRemoveScope,
      lockedMessage: locked
          ? 'The data scope of a system or inactive role cannot be changed.'
          : null,
      onChanged: onChanged,
    );
  }
}
