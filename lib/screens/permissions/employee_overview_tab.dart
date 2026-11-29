import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permissions/employee_access_models.dart';
import '../../models/permissions/role_access_models.dart';
import '../../providers/permissionProviders/employee_access_details_provider.dart';
import '../../providers/permissionProviders/employee_overrides_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../widgets/cards/info_card.dart';
import '../../widgets/general/chips.dart';
import 'employee_access_details_screen.dart';
import 'utils/role_utils.dart';

/// Who the person is, how much they can do and which roles they hold.
class EmployeeOverviewTab extends StatefulWidget {
  final void Function(EmployeeAccessTab tab) onOpenTab;

  const EmployeeOverviewTab({super.key, required this.onOpenTab});

  @override
  State<EmployeeOverviewTab> createState() => _EmployeeOverviewTabState();
}

class _EmployeeOverviewTabState extends State<EmployeeOverviewTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final details = context.watch<EmployeeAccessDetailsProvider>();
    final overrides = context.watch<EmployeeOverridesProvider>();
    final employee = details.employee;
    if (employee == null) return const SizedBox.shrink();

    return SafeArea(
      top: false,
      child: RefreshIndicator(
        onRefresh: () => Future.wait([
          details.reload(),
          if (employee.hasLogin) overrides.load(),
        ]),
        child: ListView(
          // Pull to refresh works even when the page does not fill.
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            if (employee.isSuperuser) ...[
              RoleNotice.text(
                color: roleWarningColor,
                icon: Icons.warning_amber_rounded,
                message:
                    'A superuser holds every permission, whatever is listed '
                    'here.',
              ),
              const SizedBox(height: 12),
            ],
            if (!employee.hasLogin) ...[
              RoleNotice.text(
                color: roleWarningColor,
                icon: Icons.no_accounts_outlined,
                message:
                    'This person has no login, so they hold no permissions and '
                    'cannot be given any.',
              ),
              const SizedBox(height: 12),
            ],
            _overview(employee),
            if (employee.hasLogin) ...[
              const SizedBox(height: 12),
              ..._access(context, details, overrides),
            ],
          ],
        ),
      ),
    );
  }

  Widget _overview(DirectoryEmployee employee) {
    InfoRow row(IconData icon, String label, String value) =>
        InfoRow(icon: icon, label: label, value: value.isEmpty ? '—' : value);

    return InfoCardDetailed(
      icon: Icons.person_outline_rounded,
      color: AppTheme.primaryColor,
      title: 'Overview',
      rows: [
        row(Icons.badge_outlined, 'Employee ID', employee.employeeId),
        row(Icons.work_outline_rounded, 'Designation', employee.designation),
        row(Icons.account_tree_outlined, 'Department', employee.department),
        row(Icons.business_outlined, 'Company', employee.company),
        row(Icons.location_on_outlined, 'Location', employee.location),
        row(Icons.toggle_on_outlined, 'Status', employee.status),
      ],
    );
  }

  List<Widget> _access(
    BuildContext context,
    EmployeeAccessDetailsProvider details,
    EmployeeOverridesProvider overrides,
  ) {
    final theme = Theme.of(context);
    final EffectiveAccess? effective = details.effective;
    if (effective == null) {
      return [
        if (details.effectiveStatus == DataUiStatus.error)
          RoleMessageView(
            message: details.effectiveError ?? 'Failed to load their access',
            onAction: details.fetchEffective,
          )
        else
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          ),
      ];
    }

    // How many pairs there are to hold, from the grid the overrides edit.
    final features = overrides.full?.features;
    final available = features?.fold<int>(0, (n, f) => n + f.cells.length);
    final held = effective.allowed;
    final percent = available == null || available == 0
        ? null
        : (held * 100 / available).round();

    Widget button(String label, IconData icon, EmployeeAccessTab tab) =>
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
          onPressed: () => widget.onOpenTab(tab),
          icon: Icon(icon),
          label: Text(label),
        );

    return [
      Text(
        held == 0
            ? 'This employee holds no permissions yet.'
            : percent == null
            ? 'This employee holds ${counted(held, 'permission')}.'
            : 'This employee holds $held of $available permissions '
                  '($percent%).',
        style: theme.textTheme.bodySmall,
      ),
      if (percent != null) ...[
        const SizedBox(height: 8),
        LinearProgressIndicator(
          value: (held / available!).clamp(0, 1),
          minHeight: 6,
          borderRadius: BorderRadius.circular(4),
        ),
      ],
      const SizedBox(height: 8),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          GenericChip(
            label: '${effective.fromRoles} from roles',
            color: Colors.blue,
          ),
          GenericChip(
            label: counted(effective.direct, 'direct grant'),
            color: roleSuccessColor,
          ),
          GenericChip(
            label: '${effective.denied} denied',
            color: AppTheme.dangerColor,
          ),
        ],
      ),
      const SizedBox(height: 12),
      Text(
        'Roles held',
        style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 4),
      if (effective.roles.isEmpty)
        Text('No role assigned.', style: theme.textTheme.labelLarge)
      else
        Wrap(
          spacing: 4,
          runSpacing: 4,
          children: [
            for (final role in effective.roles)
              OutlinedChip(label: role, color: Colors.blue),
          ],
        ),
      const SizedBox(height: 12),
      Wrap(
        alignment: WrapAlignment.end,
        spacing: 8,
        children: [
          if (details.canAssignRoles)
            button(
              'Manage roles',
              Icons.admin_panel_settings_outlined,
              EmployeeAccessTab.roles,
            ),
          if (details.canEditOverrides)
            button(
              'Edit overrides',
              Icons.edit_outlined,
              EmployeeAccessTab.overrides,
            ),
        ],
      ),
    ];
  }
}
