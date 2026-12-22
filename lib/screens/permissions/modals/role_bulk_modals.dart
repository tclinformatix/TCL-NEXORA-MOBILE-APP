import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';

import '../../../models/permissions/role_access_models.dart';
import '../../../providers/permissionProviders/role_bulk_access_controller.dart';
import '../../../repositories/permissionRepositories/role_management_repository.dart';
import '../shared/bulk_access_sheet.dart';
import '../utils/role_utils.dart';

/// Grant-all / revoke-all for the roles in [roleIds], or for every role with
/// [allRoles]. Answers whether anything was changed.
Future<bool> showRoleBulkAccessModal(
  BuildContext context, {
  required RoleManagementRepository repository,
  required BulkAccessMode initialMode,
  List<int> roleIds = const [],
  List<String> roleNames = const [],
  bool allRoles = false,
  required bool canGrant,
  required bool canRevoke,
}) async =>
    await showAppSheet<bool>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) =>
          BulkAccessSheet<RoleBulkPreview, RoleBulkAccessController>(
            createController: () => RoleBulkAccessController(
              repository: repository,
              initialMode: initialMode,
              roleIds: roleIds,
              allRoles: allRoles,
            ),
            canGrant: canGrant,
            canRevoke: canRevoke,
            targetLabel: allRoles
                ? 'All roles'
                : counted(roleIds.length, 'role'),
            names: allRoles ? const [] : roleNames,
            total: allRoles ? null : roleIds.length,
            everyone: 'all roles',
            revokeReasonHint: 'e.g. Retiring this access',
            grantReasonHint: 'e.g. Temporary system administrator',
            options: (controller) => [
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Include system roles'),
                subtitle: const Text('Such as the default employee role.'),
                value: controller.includeSystemRoles,
                onChanged: controller.setIncludeSystemRoles,
              ),
            ],
            nothingMessage: 'No role would be changed.',
            impact: (controller, preview) => controller.isRevoke
                ? '${counted(preview.toRemove, 'permission')} will be removed '
                      'from ${counted(preview.subjects, 'role')}. Members keep '
                      'the role but gain nothing from it.'
                : '${counted(preview.subjects, 'role')} will hold all '
                      '${preview.permissionsTotal} permissions — '
                      '${preview.toGrant} new.',
          ),
    ) ??
    false;
