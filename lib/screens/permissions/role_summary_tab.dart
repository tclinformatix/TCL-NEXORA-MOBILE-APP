import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permissions/permission_matrix_models.dart';
import '../../models/permissions/role_models.dart';
import '../../providers/permissionProviders/role_details_provider.dart';
import '../../providers/permissionProviders/role_matrix_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../widgets/cards/info_card.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/expandable_fab.dart';
import 'utils/role_utils.dart';

/// The role itself and, read from the same grid the permissions tab edits,
/// only what it grants, grouped by module.
class RoleSummaryTab extends StatefulWidget {
  final Future<void> Function(RoleModel role) onEdit;
  final Future<void> Function(RoleModel role) onDelete;
  final void Function(RoleModel role) onHistory;
  final VoidCallback onEditPermissions;

  const RoleSummaryTab({
    super.key,
    required this.onEdit,
    required this.onDelete,
    required this.onHistory,
    required this.onEditPermissions,
  });

  @override
  State<RoleSummaryTab> createState() => _RoleSummaryTabState();
}

class _RoleSummaryTabState extends State<RoleSummaryTab>
    with AutomaticKeepAliveClientMixin {
  final TextEditingController _search = TextEditingController();

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final details = context.watch<RoleDetailsProvider>();
    final matrix = context.watch<RoleMatrixProvider>();
    final role = details.role;
    if (role == null) return const SizedBox.shrink();

    return Scaffold(
      resizeToAvoidBottomInset: false,
      floatingActionButton: _buildFab(details, role),
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          onRefresh: () => Future.wait([details.fetchRole(), matrix.load()]),
          child: ListView(
            // Pull to refresh works even when the page does not fill.
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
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
              ..._access(context, details, matrix),
            ],
          ),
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

  List<Widget> _access(
    BuildContext context,
    RoleDetailsProvider details,
    RoleMatrixProvider matrix,
  ) {
    final theme = Theme.of(context);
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
    final modules = summary.search(_search.text);
    final searching = _search.text.trim().isNotEmpty;

    return [
      Text(
        summary.held == 0
            ? 'This role grants no permissions yet.'
            : 'This role grants ${summary.held} of ${summary.available} '
                  'permissions, across ${summary.modules.length} of '
                  '${summary.moduleTotal} modules (${summary.percent}%).',
        style: theme.textTheme.bodySmall,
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
            style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
            onPressed: widget.onEditPermissions,
            icon: const Icon(Icons.edit_outlined),
            label: Text(
              summary.held == 0 ? 'Grant permissions' : 'Edit permissions',
            ),
          ),
        ),
      ],
      if (summary.held > 0) ...[
        const SizedBox(height: 8),
        CustomTextFormField(
          controller: _search,
          hint: 'Search module, feature or action…',
          prefixIcon: const Icon(Icons.search_rounded),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 8),
        if (modules.isEmpty)
          RoleMessageView(
            message: 'Nothing granted matches “${_search.text.trim()}”.',
          ),
        for (final module in modules)
          Card(
            // A search opens what it returns.
            key: ValueKey('${module.key}|$searching'),
            margin: const EdgeInsets.only(bottom: 8),
            child: ExpansionTile(
              shape: const Border(),
              initiallyExpanded: searching,
              title: Row(
                spacing: 8,
                children: [
                  Flexible(
                    child: Text(module.label, style: theme.textTheme.bodySmall),
                  ),
                  if (module.isFull)
                    const GenericChip(
                      label: 'Full access',
                      color: roleSuccessColor,
                    ),
                ],
              ),
              subtitle: Text(
                '${counted(module.features.length, 'feature')} · '
                '${module.held} of ${module.available} permissions',
                style: theme.textTheme.labelMedium,
              ),
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final feature in module.features)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.only(top: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 4,
                      children: [
                        Text(
                          feature.label,
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Wrap(
                          spacing: 4,
                          runSpacing: 4,
                          children: [
                            for (final action in feature.actionLabels)
                              OutlinedChip(
                                label: action,
                                color: Colors.blue,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
      ],
      if (!searching && summary.emptyModules.isNotEmpty)
        ExpansionTile(
          shape: const Border(),
          tilePadding: EdgeInsets.zero,
          title: Text(
            'No access in ${counted(summary.emptyModules.length, 'other module')}',
            style: theme.textTheme.labelLarge,
          ),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: double.infinity,
              child: Wrap(
                spacing: 4,
                runSpacing: 4,
                children: [
                  for (final label in summary.emptyModules)
                    GenericChip(label: label, color: Colors.blueGrey),
                ],
              ),
            ),
          ],
        ),
    ];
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
          onPressed: () => widget.onHistory(role),
        ),
      if (custom && details.hasDeletePermission)
        (
          icon: Icons.delete_outline_rounded,
          color: AppTheme.dangerColor,
          tooltip: 'Delete Role',
          onPressed: () => widget.onDelete(role),
        ),
      if (custom && details.hasUpdatePermission)
        (
          icon: Icons.edit_outlined,
          color: AppTheme.primaryColor,
          tooltip: 'Edit Role',
          onPressed: () => widget.onEdit(role),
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
