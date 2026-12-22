import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';

import '../../models/salaryAppraisal/salary_appraisal_models.dart';
import '../../providers/salaryAppraisalProviders/salary_appraisal_setting_details_provider.dart';
import '../../providers/salaryAppraisalProviders/salary_appraisal_setting_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/selection_mode_widgets.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import 'modals/salary_appraisal_setting_modals.dart';

/// The "Exempted Employees" tab: the employees the yearly run skips. The
/// backend sends them whole with the setting, so there is no pagination and the
/// search at the top filters the list on the device.
///
/// Adding and removing both rewrite the setting's list, so both need `update`.
/// Removing is a selection mode: the "Remove Exempted Employees" action or a
/// long press on a card selects **every** exempted employee, the user unticks
/// any to keep, and the bulk button — "Remove All" while everyone is selected,
/// "Remove Selected (n)" otherwise — asks to confirm.
class SalaryAppraisalSettingExemptedTab extends StatefulWidget {
  final int settingId;

  const SalaryAppraisalSettingExemptedTab({super.key, required this.settingId});

  @override
  State<SalaryAppraisalSettingExemptedTab> createState() =>
      _SalaryAppraisalSettingExemptedTabState();
}

class _SalaryAppraisalSettingExemptedTabState
    extends State<SalaryAppraisalSettingExemptedTab> {
  final _searchController = TextEditingController();

  int get _id => widget.settingId;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    context.read<SalaryAppraisalSettingDetailsProvider>().setExemptSearch(
      value,
    );
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    context.read<SalaryAppraisalSettingDetailsProvider>().setExemptSearch('');
    setState(() {});
  }

  /// The list screen's provider doesn't share state with this one; its cards
  /// show the exempted count.
  Future<void> _refreshList() {
    return context.read<SalaryAppraisalSettingProvider>().refreshList();
  }

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> _add(SalaryAppraisalSettingDetailsProvider provider) async {
    final details = provider.details;
    final companyId = details?.company?.id;
    if (details == null || companyId == null) return;

    final codes = await showAppSheet<List<String>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => SalaryAppraisalAddExemptModal(
        companyId: companyId,
        companyName: details.company?.name,
        alreadyExempt: details.skipEmployeeCodes.toSet(),
      ),
    );
    if (codes == null || codes.isEmpty || !mounted) return;
    final success = await provider.addExemptedEmployees(
      _id,
      employeeCodes: codes,
    );
    if (!mounted || !success) return;
    await _refreshList();
  }

  Future<void> _remove(
    SalaryAppraisalSettingDetailsProvider provider,
    List<SalaryAppraisalExemptedEmployee> employees, {
    bool isAll = false,
  }) async {
    if (employees.isEmpty) return;
    final confirmed = await confirmRemoveExemptedEmployees(
      context,
      employees: employees,
      isAll: isAll,
    );
    if (!confirmed || !mounted) return;
    final success = await provider.removeExemptedEmployees(
      _id,
      employeeCodes: [for (final e in employees) e.employeeId],
    );
    if (!mounted || !success) return;
    await _refreshList();
  }

  /// Opens the confirmation for the selection. Cancelling it keeps the
  /// selection; a successful removal ends selection mode.
  Future<void> _removeSelected(SalaryAppraisalSettingDetailsProvider provider) {
    return _remove(
      provider,
      provider.selectedEmployees,
      isAll: provider.allExemptedSelected,
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  Widget? _buildFab(SalaryAppraisalSettingDetailsProvider provider) {
    final details = provider.details;
    if (details == null || provider.detailsStatus != DataUiStatus.loaded) {
      return null;
    }
    if (provider.isSelectionMode) {
      final all = provider.allExemptedSelected;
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
            icon: const Icon(Icons.person_add_alt_1_rounded),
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
      if (provider.canChangeExempted && provider.allExempted.isNotEmpty)
        (
          icon: Icons.person_remove_alt_1_rounded,
          color: AppTheme.dangerColor,
          tooltip: 'Remove Exempted Employees',
          onPressed: provider.startRemovalSelection,
        ),
      if (provider.canChangeExempted && details.company != null)
        (
          icon: Icons.person_off_outlined,
          color: AppTheme.primaryColor,
          tooltip: 'Add Exempted Employees',
          onPressed: () => _add(provider),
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
    final provider = context.watch<SalaryAppraisalSettingDetailsProvider>();
    final status = provider.detailsStatus;
    final isLoading =
        status == DataUiStatus.initial || status == DataUiStatus.loading;
    final visible = provider.exemptedEmployees;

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
                  selectableCount: provider.allExempted.length,
                  onToggleSelectAll: provider.toggleSelectAllExempted,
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
                          'Failed to load exempted employees',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
            ] else if (provider.allExempted.isEmpty) ...[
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
                      onLongPress:
                          provider.canChangeExempted &&
                              !provider.isSelectionMode
                          ? provider.startRemovalSelection
                          : null,
                      onToggleSelected: () =>
                          provider.toggleSelection(employee.employeeId),
                      child: ExemptedEmployeeCard(
                        employee: employee,
                        // The menu would compete with the selection gestures.
                        canRemove:
                            provider.canChangeExempted &&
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
        hint: 'Search exempted employees...',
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
    SalaryAppraisalSettingDetailsProvider provider, {
    required bool filtered,
  }) {
    final canAdd =
        provider.canChangeExempted && provider.details?.company != null;
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                filtered
                    ? Icons.search_off_rounded
                    : Icons.check_circle_outline_rounded,
                size: 60,
              ),
              const SizedBox(height: 12),
              Text(
                filtered ? 'No Results Found' : 'No Exempted Employees',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                filtered
                    ? 'No exempted employee matches your search.'
                    : 'Every eligible employee of this company receives the '
                          'yearly appraisal.',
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
              ] else if (canAdd) ...[
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => _add(provider),
                  icon: const Icon(Icons.person_off_outlined),
                  label: const Text('Add Exempted Employees'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// One exempted employee: their name and code. The menu removes just this
/// exemption and is absent without the `update` permission.
class ExemptedEmployeeCard extends StatelessWidget {
  final SalaryAppraisalExemptedEmployee employee;
  final bool canRemove;
  final VoidCallback? onRemove;

  const ExemptedEmployeeCard({
    super.key,
    required this.employee,
    required this.canRemove,
    this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasMenu = canRemove && onRemove != null;

    return Card(
      // The horizontal inset is the SelectableListItem's.
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: EdgeInsets.fromLTRB(8, hasMenu ? 0 : 8, hasMenu ? 0 : 8, 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(top: hasMenu ? 8 : 0, right: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  spacing: 4,
                  children: [
                    GenericChip(
                      label: employee.employeeId,
                      color: AppTheme.secondaryColor,
                      fontSize: theme.textTheme.labelLarge?.fontSize,
                    ),
                    Text(
                      employee.displayName,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ),
            if (hasMenu)
              PopupMenuButton(
                itemBuilder: (context) => [
                  PopupMenuItem(
                    onTap: onRemove,
                    child: const Text('Remove Exemption'),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
