import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';

import '../../models/businessCompany/company_designation_models.dart';
import '../../providers/businessCompanyProviders/company_designation_details_provider.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/selection_mode_widgets.dart';
import '../../widgets/general/text_item_display_widgets.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../employees/utils/employee_widgets.dart';
import 'modals/company_designation_assign_modals.dart';
import 'utils/company_group_utils.dart';

/// The "Assigned Employees" tab: every active employee holding the designation.
/// The backend sends them whole with the record, so there is no pagination and
/// the search at the top filters the list on the device.
///
/// Both actions need the `assign` permission. **Assign Employees** opens the
/// picker sheet. **Remove Employees** is a selection mode — the FAB action or a
/// long press on a card starts it, the user ticks who should lose the
/// designation (Select All ticks everyone, search or not), and the bulk button
/// asks to confirm before anyone is taken out; a card's own menu removes just
/// that one.
///
/// [onEmployeesChanged] runs after the employees changed, so the list screen
/// (whose cards count them) can refresh.
class CompanyDesignationEmployeesTab extends StatefulWidget {
  final int designationId;
  final Future<void> Function()? onEmployeesChanged;

  const CompanyDesignationEmployeesTab({
    super.key,
    required this.designationId,
    this.onEmployeesChanged,
  });

  @override
  State<CompanyDesignationEmployeesTab> createState() =>
      _CompanyDesignationEmployeesTabState();
}

class _CompanyDesignationEmployeesTabState
    extends State<CompanyDesignationEmployeesTab> {
  final _searchController = TextEditingController();

  int get _id => widget.designationId;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    context.read<CompanyDesignationDetailsProvider>().setEmployeeSearch(value);
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    context.read<CompanyDesignationDetailsProvider>().setEmployeeSearch('');
    setState(() {});
  }

  void _openEmployee(DesignationEmployee employee) {
    AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.employeesEmployeeDetails,
      arguments: employee.employeeId,
    );
  }

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> _assign(CompanyDesignationDetailsProvider provider) async {
    final details = provider.details;
    if (details == null) return;

    final request = await showAppSheet<DesignationAssignRequest>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => CompanyDesignationAssignModal(
        companyId: details.companyId,
        companyName: details.companyName,
        designationId: details.id,
        designationTitle: details.title,
      ),
    );
    if (request == null || !mounted) return;
    final result = await provider.assignEmployees(
      _id,
      employeeIds: request.employeeIds,
    );
    if (result == null || !mounted) return;
    await widget.onEmployeesChanged?.call();
    if (!mounted) return;
    await showDesignationSkippedEmployees(
      context,
      title: 'Some employees were not assigned',
      outcome: result.skipped.length == 1
          ? 'was left alone'
          : 'were left alone',
      result: result,
    );
  }

  Future<void> _remove(
    CompanyDesignationDetailsProvider provider,
    List<DesignationEmployee> employees, {
    bool isAll = false,
  }) async {
    final details = provider.details;
    if (employees.isEmpty || details == null) return;
    final confirmed = await confirmRemoveDesignationEmployees(
      context,
      employees: employees,
      designationTitle: details.title,
      isAll: isAll,
    );
    if (!confirmed || !mounted) return;
    final result = await provider.removeEmployees(_id, employees: employees);
    if (!mounted) return;
    if (result.succeeded > 0) await widget.onEmployeesChanged?.call();
    if (!mounted) return;
    await showDesignationSkippedEmployees(
      context,
      title: 'Some employees were not removed',
      outcome: 'could not be removed',
      result: result,
    );
  }

  /// Opens the confirmation for the selection. Cancelling it keeps the
  /// selection; a removal attempt ends selection mode.
  Future<void> _removeSelected(CompanyDesignationDetailsProvider provider) {
    return _remove(
      provider,
      provider.selectedEmployees,
      isAll: provider.allEmployeesSelected,
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  Widget? _buildFab(CompanyDesignationDetailsProvider provider) {
    if (provider.details == null ||
        provider.detailsStatus != DataUiStatus.loaded) {
      return null;
    }
    if (provider.isSelectionMode) {
      final all = provider.allEmployeesSelected;
      return BulkActionBar(
        actions: [
          ElevatedButton.icon(
            onPressed: provider.hasSelection
                ? () => _removeSelected(provider)
                : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.dangerColor,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.person_remove_alt_1_rounded),
            label: Text(
              all
                  ? 'Remove All'
                  : 'Remove Selected (${provider.selectedCount})',
            ),
          ),
        ],
      );
    }

    final actions = [
      if (provider.hasAssignPermission && provider.allEmployees.isNotEmpty)
        (
          icon: Icons.person_remove_alt_1_rounded,
          color: AppTheme.dangerColor,
          tooltip: 'Remove Employees',
          onPressed: provider.startRemovalSelection,
        ),
      if (provider.hasAssignPermission)
        (
          icon: Icons.person_add_alt_1_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Assign Employees',
          onPressed: () => _assign(provider),
        ),
    ];
    if (actions.isEmpty) return null;

    if (actions.length == 1) {
      final action = actions.single;
      return FloatingActionButton(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        onPressed: action.onPressed,
        tooltip: action.tooltip,
        child: Icon(action.icon),
      );
    }
    return ExpandableFab(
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

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CompanyDesignationDetailsProvider>();
    final status = provider.detailsStatus;
    final isLoading =
        status == DataUiStatus.initial || status == DataUiStatus.loading;
    final visible = provider.employees;

    return Scaffold(
      resizeToAvoidBottomInset: false,
      floatingActionButton: _buildFab(provider),
      body: RefreshIndicator(
        onRefresh: () => provider.fetchDetails(_id, force: true, silent: true),
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(child: _searchField()),
            if (provider.isSelectionMode)
              SliverToBoxAdapter(
                child: SelectionModeBar(
                  selectedCount: provider.selectedCount,
                  selectableCount: provider.allEmployees.length,
                  onToggleSelectAll: provider.toggleSelectAllEmployees,
                  onCancel: provider.cancelRemovalSelection,
                ),
              ),

            if (isLoading) ...[
              const SliverFillRemaining(
                child: GenericSkeletonLoader(itemCount: 6, itemHeight: 90),
              ),
            ] else if (status == DataUiStatus.error) ...[
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      provider.detailsError ??
                          'Failed to load the assigned employees',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
            ] else if (provider.allEmployees.isEmpty) ...[
              _emptyView(provider, filtered: false),
            ] else if (visible.isEmpty) ...[
              _emptyView(provider, filtered: true),
            ] else ...[
              SliverPadding(
                padding: const EdgeInsets.only(bottom: 96),
                sliver: SliverList.builder(
                  itemCount: visible.length,
                  itemBuilder: (context, index) {
                    final employee = visible[index];
                    return SelectableListItem(
                      isSelectionMode: provider.isSelectionMode,
                      onRangeSelect: () => provider.selectRangeTo(
                        visible,
                        employee,
                        idOf: (e) => e.employeeId,
                      ),
                      isSelected: provider.isSelected(employee.employeeId),
                      onTap: provider.isSelectionMode
                          ? null
                          : () => _openEmployee(employee),
                      onLongPress:
                          provider.hasAssignPermission &&
                              !provider.isSelectionMode
                          ? () => provider.startRemovalSelection(
                              employee.employeeId,
                            )
                          : null,
                      onToggleSelected: () =>
                          provider.toggleSelection(employee.employeeId),
                      child: DesignationEmployeeCard(
                        employee: employee,
                        // The menu would compete with the selection gestures.
                        canRemove:
                            provider.hasAssignPermission &&
                            !provider.isSelectionMode,
                        onRemove: () => _remove(provider, [employee]),
                      ),
                    );
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _searchField() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: CustomTextFormField(
        controller: _searchController,
        hint: 'Search by name, ID, department, location...',
        prefixIcon: const Icon(Icons.search_rounded),
        suffix: _searchController.text.isNotEmpty
            ? IconButton(
                tooltip: 'Clear',
                onPressed: _clearSearch,
                icon: const Icon(Icons.close_rounded),
              )
            : null,
        onChanged: (v) => _onSearchChanged(v ?? ''),
        maxLines: 1,
      ),
    );
  }

  Widget _emptyView(
    CompanyDesignationDetailsProvider provider, {
    required bool filtered,
  }) {
    final canAssign = provider.hasAssignPermission;
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                filtered ? Icons.search_off_rounded : Icons.groups_2_outlined,
                size: 60,
              ),
              const SizedBox(height: 12),
              Text(
                filtered ? 'No Results Found' : 'No Employees Assigned',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                filtered
                    ? 'No assigned employee matches your search.'
                    : 'No active employee holds this designation yet. Assign '
                          'employees to track seniority, headcount and roles.',
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              if (filtered) ...[
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: _clearSearch,
                  icon: const Icon(Icons.close_rounded),
                  label: const Text('Clear search'),
                ),
              ] else if (canAssign) ...[
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => _assign(provider),
                  icon: const Icon(Icons.person_add_alt_1_rounded),
                  label: const Text('Assign Employees'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// One assigned employee: code and status, name, then department, working
/// location and joining date. The menu removes just this employee from the
/// designation and is absent without the `assign` permission.
class DesignationEmployeeCard extends StatelessWidget {
  final DesignationEmployee employee;
  final bool canRemove;
  final VoidCallback? onRemove;

  const DesignationEmployeeCard({
    super.key,
    required this.employee,
    required this.canRemove,
    this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final labelStyle = theme.textTheme.labelLarge;
    final hasMenu = canRemove && onRemove != null;

    return Card(
      // The horizontal inset is the SelectableListItem's.
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: EdgeInsets.fromLTRB(8, hasMenu ? 0 : 8, hasMenu ? 0 : 8, 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(top: hasMenu ? 8 : 0, right: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  spacing: 4,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        GenericChip(
                          label: employee.employeeId,
                          color: AppTheme.secondaryColor,
                          fontSize: labelStyle?.fontSize,
                        ),
                        if (employee.status.isNotEmpty)
                          EmployeeStatusChip(status: employee.status),
                      ],
                    ),
                    Text(
                      employee.displayName,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Wrap(
                      spacing: 30,
                      runSpacing: 2,
                      children: [
                        if (employee.departmentName.isNotEmpty)
                          TitleValueText(
                            title: 'Department:',
                            value: employee.departmentName,
                            style: labelStyle,
                          ),
                        if (employee.workingLocationName.isNotEmpty)
                          TitleValueText(
                            title: 'Location:',
                            value: employee.workingLocationName,
                            style: labelStyle,
                          ),
                        TitleValueText(
                          title: 'Joined:',
                          value: formatCompanyGroupDate(employee.joiningDate),
                          style: labelStyle,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            if (hasMenu)
              PopupMenuButton(
                padding: EdgeInsets.zero,
                itemBuilder: (context) => [
                  PopupMenuItem(
                    onTap: onRemove,
                    child: const Text('Remove from Designation'),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
