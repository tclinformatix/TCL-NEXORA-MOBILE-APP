import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permissions/default_permission_models.dart';
import '../../providers/permissionProviders/default_matrix_provider.dart';
import '../../providers/permissionProviders/default_permissions_provider.dart';
import '../../theme/app_theme.dart';
import '../../widgets/cards/info_card.dart';
import 'default_permissions_screen.dart';
import 'shared/access_summary_view.dart';
import 'shared/list_widgets.dart';
import 'utils/role_utils.dart';

/// What the defaults are, who holds them and how much of the grid they cover.
class DefaultOverviewTab extends StatefulWidget {
  final Future<void> Function() onRefresh;
  final void Function(DefaultPermissionsTab tab) onOpenTab;

  const DefaultOverviewTab({
    super.key,
    required this.onRefresh,
    required this.onOpenTab,
  });

  @override
  State<DefaultOverviewTab> createState() => _DefaultOverviewTabState();
}

class _DefaultOverviewTabState extends State<DefaultOverviewTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final page = context.watch<DefaultPermissionsProvider>();
    final matrix = context.watch<DefaultMatrixProvider>();
    final coverage = page.coverage;
    if (coverage == null) return const SizedBox.shrink();
    final role = coverage.role;

    final warning = role == null
        ? 'The default employee role has not been set up yet. An '
              'administrator has to seed the default permissions on the server.'
        : !role.isActive
        ? 'The default role is inactive, so new employees are not given it.'
        : null;

    return SafeArea(
      top: false,
      child: RefreshIndicator(
        onRefresh: widget.onRefresh,
        child: ListView(
          // Pull to refresh works even when the page does not fill.
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            if (warning != null) ...[
              RoleNotice.text(
                color: roleWarningColor,
                icon: Icons.warning_amber_rounded,
                message: warning,
              ),
              const SizedBox(height: 12),
            ],
            _overview(context, role),
            const SizedBox(height: 12),
            ..._tiles(coverage, matrix),
            if (role != null) ...[
              const SizedBox(height: 12),
              AccessCoverage(
                matrix: matrix,
                subject: 'The default role',
                onEdit: page.canUpdate
                    ? () => widget.onOpenTab(DefaultPermissionsTab.permissions)
                    : null,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _overview(BuildContext context, DefaultRole? role) {
    return InfoCardDetailed(
      icon: Icons.verified_user_outlined,
      color: AppTheme.primaryColor,
      title: 'Overview',
      rows: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            'Every employee receives these permissions when their account is '
            'created: their workspace, attendance, leave, loans, advances and '
            'payslips. Revoking all access keeps them unless you choose '
            'otherwise.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        if (role != null) ...[
          InfoRow(icon: Icons.badge_outlined, label: 'Role', value: role.name),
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
        ],
      ],
    );
  }

  List<Widget> _tiles(DefaultCoverage coverage, DefaultMatrixProvider matrix) {
    return [
      Row(
        spacing: 8,
        children: [
          PermissionSummaryTile(
            label: 'Permissions',
            value: matrix.full?.grantedTotal ?? coverage.permissionsCount,
            icon: Icons.shield_outlined,
            color: AppTheme.primaryColor,
          ),
          PermissionSummaryTile(
            label: 'Employees',
            value: coverage.employees,
            icon: Icons.groups_2_outlined,
            color: Colors.blueGrey,
          ),
        ],
      ),
      const SizedBox(height: 8),
      Row(
        spacing: 8,
        children: [
          PermissionSummaryTile(
            label: 'Covered',
            value: coverage.covered,
            icon: Icons.how_to_reg_outlined,
            color: roleSuccessColor,
          ),
          PermissionSummaryTile(
            label: 'Missing',
            value: coverage.missing,
            icon: Icons.person_off_outlined,
            color: coverage.missing > 0 ? roleWarningColor : roleSuccessColor,
            onTap: () => widget.onOpenTab(DefaultPermissionsTab.coverage),
          ),
        ],
      ),
    ];
  }
}
