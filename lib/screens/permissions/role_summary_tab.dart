import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permissions/role_models.dart';
import '../../providers/permissionProviders/role_details_provider.dart';
import '../../providers/permissionProviders/role_matrix_provider.dart';
import '../../theme/app_theme.dart';
import '../../widgets/general/expandable_fab.dart';
import 'shared/access_summary_view.dart';

/// Only what the role grants, grouped by module and read from the same grid the
/// permissions tab edits, under a search field that stays put.
class RoleSummaryTab extends StatelessWidget {
  final Future<void> Function(RoleModel role) onEdit;
  final Future<void> Function(RoleModel role) onDelete;
  final void Function(RoleModel role) onHistory;

  const RoleSummaryTab({
    super.key,
    required this.onEdit,
    required this.onDelete,
    required this.onHistory,
  });

  @override
  Widget build(BuildContext context) {
    final details = context.watch<RoleDetailsProvider>();
    final matrix = context.read<RoleMatrixProvider>();
    final role = details.role;
    if (role == null) return const SizedBox.shrink();

    return Scaffold(
      resizeToAvoidBottomInset: false,
      floatingActionButton: _buildFab(details, role),
      body: SafeArea(
        top: false,
        child: AccessSummaryView<RoleMatrixProvider>(
          onRefresh: () => Future.wait([details.fetchRole(), matrix.load()]),
          emptyMessage: 'This role grants no permissions yet.',
          bottomPadding: 88,
        ),
      ),
    );
  }

  /// A system role has its history, but is neither edited nor deleted.
  Widget? _buildFab(RoleDetailsProvider details, RoleModel role) {
    final custom = !role.isSystemRole;
    final actions = [
      if (details.canViewHistory)
        (
          icon: Icons.history_rounded,
          color: AppTheme.secondaryColor,
          tooltip: 'View Role History',
          onPressed: () => onHistory(role),
        ),
      if (custom && details.hasDeletePermission)
        (
          icon: Icons.delete_outline_rounded,
          color: AppTheme.dangerColor,
          tooltip: 'Delete Role',
          onPressed: () => onDelete(role),
        ),
      if (custom && details.hasUpdatePermission)
        (
          icon: Icons.edit_outlined,
          color: AppTheme.primaryColor,
          tooltip: 'Edit Role',
          onPressed: () => onEdit(role),
        ),
    ];
    if (actions.isEmpty) return null;
    if (actions.length == 1) {
      final action = actions.single;
      return FloatingActionButton(
        heroTag: 'role_summary_fab',
        onPressed: action.onPressed,
        tooltip: action.tooltip,
        child: Icon(action.icon),
      );
    }
    return ExpandableFab(
      distance: 112,
      children: [
        for (final action in actions)
          ActionButton(
            onPressed: action.onPressed,
            icon: action.icon,
            color: action.color,
            tooltip: action.tooltip,
          ),
      ],
    );
  }
}
