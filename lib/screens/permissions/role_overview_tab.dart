import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permissions/permission_matrix_models.dart';
import '../../models/permissions/role_models.dart';
import '../../providers/permissionProviders/role_details_provider.dart';
import '../../providers/permissionProviders/role_matrix_provider.dart';
import '../../utils/common_primitives.dart';
import '../../widgets/cards/info_card.dart';
import 'utils/role_utils.dart';

/// The role itself and how much of the grid it covers.
class RoleOverviewTab extends StatefulWidget {
  final VoidCallback onEditPermissions;

  const RoleOverviewTab({super.key, required this.onEditPermissions});

  @override
  State<RoleOverviewTab> createState() => _RoleOverviewTabState();
}

class _RoleOverviewTabState extends State<RoleOverviewTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final details = context.watch<RoleDetailsProvider>();
    final matrix = context.watch<RoleMatrixProvider>();
    final role = details.role;
    if (role == null) return const SizedBox.shrink();

    return SafeArea(
      top: false,
      child: RefreshIndicator(
        onRefresh: () => Future.wait([details.fetchRole(), matrix.load()]),
        child: ListView(
          // Pull to refresh works even when the page does not fill.
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            if (role.isSystemRole) ...[
              RoleNotice.text(
                color: roleWarningColor,
                icon: Icons.warning_amber_rounded,
                message:
                    'This is a system role. Changing its permissions affects '
                    'built-in behaviour.',
              ),
              const SizedBox(height: 12),
            ],
            _overview(context, role, matrix),
            const SizedBox(height: 12),
            ..._coverage(context, details, matrix),
          ],
        ),
      ),
    );
  }

  Widget _overview(
    BuildContext context,
    RoleModel role,
    RoleMatrixProvider matrix,
  ) {
    return InfoCardDetailed(
      icon: roleIcon(role),
      color: roleColor(role),
      title: 'Overview',
      rows: [
        if (role.description.trim().isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              role.description,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        InfoRow(
          icon: Icons.category_outlined,
          label: 'Type',
          value: role.isSystemRole ? 'System' : 'Custom',
        ),
        InfoRow(
          icon: Icons.toggle_on_outlined,
          label: 'Status',
          value: role.isActive ? 'Active' : 'Inactive',
        ),
        InfoRow(
          icon: Icons.verified_user_outlined,
          label: 'Permissions',
          value: '${matrix.full?.grantedTotal ?? role.permissionsCount}',
        ),
        InfoRow(
          icon: Icons.groups_2_outlined,
          label: 'Members',
          value: '${role.usersCount}',
        ),
        InfoRow(
          icon: Icons.event_outlined,
          label: 'Created',
          value: roleDate(role.createdAt),
        ),
        InfoRow(
          icon: Icons.update_rounded,
          label: 'Last updated',
          value: roleDate(role.updatedAt),
        ),
      ],
    );
  }

  List<Widget> _coverage(
    BuildContext context,
    RoleDetailsProvider details,
    RoleMatrixProvider matrix,
  ) {
    final data = matrix.full;
    if (data == null) {
      return [
        if (matrix.status == DataUiStatus.error)
          RoleMessageView(
            message: matrix.error ?? 'Failed to load the access summary',
            onAction: matrix.load,
          )
        else
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          ),
      ];
    }

    final summary = AccessSummary.fromMatrix(data);

    return [
      Text(
        summary.held == 0
            ? 'This role grants no permissions yet.'
            : 'This role grants ${summary.held} of ${summary.available} '
                  'permissions, across ${summary.modules.length} of '
                  '${summary.moduleTotal} modules (${summary.percent}%).',
        style: Theme.of(context).textTheme.bodySmall,
      ),
      const SizedBox(height: 8),
      LinearProgressIndicator(
        value: summary.available == 0 ? 0 : summary.held / summary.available,
        minHeight: 6,
        borderRadius: BorderRadius.circular(4),
      ),
      if (details.canEditPermissions) ...[
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              visualDensity: VisualDensity.compact,
            ),
            onPressed: widget.onEditPermissions,
            icon: const Icon(Icons.edit_outlined),
            label: Text(
              summary.held == 0 ? 'Grant permissions' : 'Edit permissions',
            ),
          ),
        ),
      ],
    ];
  }
}
