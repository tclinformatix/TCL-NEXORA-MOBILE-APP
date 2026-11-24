import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/salary/salary_structure_models.dart';
import '../../models/salary/salary_type_common_models.dart';
import '../../providers/salaryProviders/salary_structure_details_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../widgets/filters/entity_filter_dropdown.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/pagination_navigation_widget.dart';
import '../../widgets/general/selection_mode_widgets.dart';
import '../../widgets/general/text_item_display_widgets.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import 'modals/salary_structure_employee_modals.dart';
import 'utils/salary_structure_utils.dart';
import 'utils/salary_type_utils.dart';

/// The "Assigned Employees" tab: the employees on a structure, paginated, with a
/// search at the top. The status filter sits in an expansible body under the
/// search bar, opened and closed by the filter button inside the search field.
///
/// Assigning (needs `assign`) and removing all (needs `delete`) are the floating
/// actions; a card's own menu removes just that employee (also `delete`).
class SalaryStructureEmployeesTab extends StatefulWidget {
  final int structureId;

  const SalaryStructureEmployeesTab({super.key, required this.structureId});

  @override
  State<SalaryStructureEmployeesTab> createState() =>
      _SalaryStructureEmployeesTabState();
}

class _SalaryStructureEmployeesTabState
    extends State<SalaryStructureEmployeesTab> {
  final _searchController = TextEditingController();
  final _jumpController = TextEditingController();
  final _filterController = ExpansibleController();
  Timer? _debounce;

  int get _id => widget.structureId;

  @override
  void initState() {
    super.initState();
    // The filter button's look follows the body's open state.
    _filterController.addListener(_rebuild);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _jumpController.dispose();
    _filterController
      ..removeListener(_rebuild)
      ..dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<SalaryStructureDetailsProvider>().searchEmployees(
        _id,
        value,
      );
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _debounce?.cancel();
    setState(() {});
    context.read<SalaryStructureDetailsProvider>().searchEmployees(_id, '');
  }

  void _clearFilters() {
    _debounce?.cancel();
    _searchController.clear();
    _filterController.collapse();
    context.read<SalaryStructureDetailsProvider>().clearEmployeeFilters(_id);
  }

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> _assign(SalaryStructureDetailsProvider provider) async {
    final details = provider.details;
    final companyId = details?.company?.id;
    if (details == null || companyId == null) return;

    final draft = await showModalBottomSheet<SalaryStructureAssignDraft>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => SalaryStructureAssignModal(
        companyId: companyId,
        structureName: details.structureName,
        isHourly: details.isHourly,
        defaultAmount: details.amount,
      ),
    );
    if (draft == null || !mounted) return;
    await provider.assignEmployees(
      _id,
      employeeCodes: draft.employeeCodes,
      effectiveFrom: draft.effectiveFrom,
      effectiveTo: draft.effectiveTo,
      customBaseSalary: draft.customBaseSalary,
      customHourlyRate: draft.customHourlyRate,
      remarks: draft.remarks,
    );
  }

  Future<void> _remove(
    SalaryStructureDetailsProvider provider,
    List<SalaryStructureEmployeeModel> employees, {
    bool isAll = false,
  }) async {
    final draft = await showModalBottomSheet<SalaryStructureRemoveDraft>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => SalaryStructureRemoveModal(
        structureName: provider.details?.structureName ?? 'this structure',
        employees: employees,
        isAll: isAll,
      ),
    );
    if (draft == null || !mounted) return;
    await provider.removeEmployees(
      _id,
      employeeCodes: draft.employeeCodes,
      effectiveTo: draft.effectiveTo,
    );
  }

  /// Enters selection mode with **every** employee of the structure selected
  /// (not just the page on screen), so they are all fetched first, 100 at a
  /// time, behind a blocking progress dialog. Both the "Remove All" action and
  /// a long press on a card come here; the user then unselects any they want
  /// to keep and confirms with the bulk button.
  Future<void> _startSelection(SalaryStructureDetailsProvider provider) async {
    if (provider.isSelectionMode || provider.selectionLoading) return;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const PopScope(
        canPop: false,
        child: Center(child: CircularProgressIndicator()),
      ),
    );
    await provider.startRemovalSelection(_id);
    if (!mounted) return;
    Navigator.of(context, rootNavigator: true).pop();
  }

  /// Opens the Remove Employees sheet for the selection. Cancelling it keeps
  /// the selection; a successful removal ends selection mode.
  Future<void> _removeSelected(SalaryStructureDetailsProvider provider) {
    return _remove(
      provider,
      provider.selectedEmployees,
      isAll: provider.allAssignedSelected,
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  Widget? _buildFab(SalaryStructureDetailsProvider provider) {
    final details = provider.details;
    if (details == null || provider.detailsStatus != DataUiStatus.loaded) {
      return null;
    }
    if (provider.isSelectionMode) {
      final all = provider.allAssignedSelected;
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
      if (provider.canRemoveEmployees && details.employeesCount > 0)
        (
          icon: Icons.person_remove_alt_1_rounded,
          color: AppTheme.dangerColor,
          tooltip: 'Remove All Employees',
          onPressed: () => _startSelection(provider),
        ),
      if (provider.hasAssignPermission && details.company != null)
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
      distance: 70,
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
    final provider = context.watch<SalaryStructureDetailsProvider>();
    final isLoading = provider.employeesStatus == DataUiStatus.loading;
    final hasItems = provider.employees.isNotEmpty;
    final hasPagination =
        hasItems &&
        provider.employeesCurrentPage != null &&
        provider.employeesTotalPages != null;

    return Scaffold(
      resizeToAvoidBottomInset: false,
      floatingActionButton: _buildFab(provider),
      bottomNavigationBar: hasPagination
          ? PaginationNavigationWidget(
              currentPage: provider.employeesCurrentPage!,
              totalPages: provider.employeesTotalPages!,
              pageSize: provider.employeesPageSize,
              onPageSizeChanged: (size) =>
                  provider.changeEmployeesPageSize(_id, size),
              canGoPrevious: provider.employeesCanGoPrevious,
              canGoNext: provider.employeesCanGoNext,
              onPrevious: () => provider.goToPreviousEmployeesPage(_id),
              onNext: () => provider.goToNextEmployeesPage(_id),
              onFirst: () => provider.goToFirstEmployeesPage(_id),
              onLast: () => provider.goToLastEmployeesPage(_id),
              jumpToPage: (page) => provider.jumpToEmployeesPage(_id, page),
              isLoading: isLoading,
              jumpController: _jumpController,
            )
          : null,
      body: RefreshIndicator(
        onRefresh: () => provider.fetchEmployees(_id),
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(child: _searchAndFilters(provider)),
            if (provider.isSelectionMode)
              SliverToBoxAdapter(
                child: SelectionModeBar(
                  selectedCount: provider.selectedCount,
                  selectableCount: provider.allAssignedEmployees.length,
                  onToggleSelectAll: provider.toggleSelectAllAssigned,
                  onCancel: provider.cancelRemovalSelection,
                ),
              ),

            if (isLoading && !hasItems) ...[
              const SliverFillRemaining(
                child: GenericSkeletonLoader(itemCount: 6, itemHeight: 110),
              ),
            ] else if (provider.employeesStatus == DataUiStatus.error) ...[
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      provider.employeesError ??
                          'Failed to load assigned employees',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
            ] else if (provider.employeesStatus == DataUiStatus.empty) ...[
              _emptyView(provider),
            ] else if (hasItems) ...[
              SliverPadding(
                padding: const EdgeInsets.only(bottom: 96),
                sliver: SliverList.builder(
                  itemCount: provider.employees.length,
                  itemBuilder: (context, index) {
                    final employee = provider.employees[index];
                    final canSelect =
                        provider.canRemoveEmployees &&
                        (provider.details?.employeesCount ?? 0) > 0;
                    return SelectableListItem(
                      isSelectionMode: provider.isSelectionMode,
                      isSelected: provider.isSelected(employee.employeeCode),
                      onLongPress: canSelect && !provider.isSelectionMode
                          ? () => _startSelection(provider)
                          : null,
                      onToggleSelected: () =>
                          provider.toggleSelection(employee.employeeCode),
                      child: AssignedEmployeeCard(
                        employee: employee,
                        // The menu would compete with the selection gestures.
                        canRemove:
                            provider.canRemoveEmployees &&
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

  /// The search field (its filter button opens the body) and, under it, the
  /// status filter in an [Expansible] body.
  Widget _searchAndFilters(SalaryStructureDetailsProvider provider) {
    final theme = Theme.of(context);
    final expanded = _filterController.isExpanded;
    final statusActive = provider.employeesStatusFilter != null;

    return Expansible(
      controller: _filterController,
      headerBuilder: (context, animation) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: CustomTextFormField(
          controller: _searchController,
          hint: 'Search assigned employees...',
          prefixIcon: const Icon(Icons.search_rounded),
          suffix: _searchController.text.isNotEmpty
              ? IconButton(
                  onPressed: _clearSearch,
                  icon: const Icon(Icons.close_rounded),
                )
              : null,
          suffixIcon: IconButton(
            tooltip: expanded ? 'Hide Filters' : 'Employee Filters',
            onPressed: () => expanded
                ? _filterController.collapse()
                : _filterController.expand(),
            color: expanded || statusActive ? AppTheme.primaryColor : null,
            icon: Badge(
              isLabelVisible: statusActive,
              label: const Text('1'),
              child: Icon(
                expanded
                    ? Icons.filter_alt_off_rounded
                    : Icons.filter_alt_rounded,
              ),
            ),
          ),
          onChanged: (v) => _onSearchChanged(v ?? ''),
          maxLines: 1,
        ),
      ),
      bodyBuilder: (context, animation) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: ShapeDecoration(
            color: Colors.grey.withAlpha(
              theme.brightness == Brightness.dark ? 30 : 40,
            ),
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              EntityFilterDropdown<SalaryTypeFlagOption>(
                isDense: true,
                label: 'Status',
                icon: Icons.toggle_on_outlined,
                defaultValue: 'All Statuses',
                items: provider.employeeStatusOptions,
                displayText: (o) => o.label,
                idOf: (o) => o.value,
                selectedId: provider.employeesStatusFilter,
                onChanged: (value) =>
                    provider.selectEmployeeStatus(_id, value as bool?),
              ),
              if (provider.employeesFiltered)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: _clearFilters,
                    icon: const Icon(Icons.filter_alt_off_rounded, size: 18),
                    label: const Text('Clear filters'),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _emptyView(SalaryStructureDetailsProvider provider) {
    final filtered = provider.employeesFiltered;
    final canAssign =
        provider.hasAssignPermission && provider.details?.company != null;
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
                    : Icons.people_outline_rounded,
                size: 60,
              ),
              const SizedBox(height: 12),
              Text(
                filtered ? 'No Results Found' : 'No Assigned Employees',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                filtered
                    ? 'Try adjusting your search or the status filter.'
                    : 'No employees are assigned to this salary structure.',
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              if (filtered) ...[
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: _clearFilters,
                  icon: const Icon(Icons.filter_alt_off_rounded),
                  label: const Text('Clear filters'),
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

/// One employee assigned to a structure: who, what they are paid on it, from
/// when to when, and whether the assignment is active. The menu removes just
/// this employee and is absent without the `delete` permission.
class AssignedEmployeeCard extends StatelessWidget {
  final SalaryStructureEmployeeModel employee;
  final bool canRemove;
  final VoidCallback? onRemove;

  const AssignedEmployeeCard({
    super.key,
    required this.employee,
    required this.canRemove,
    this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final chipFontSize = theme.textTheme.labelLarge?.fontSize;
    final hasMenu = canRemove && onRemove != null;
    final to = employee.effectiveTo;

    return Card(
      // The horizontal inset is the SelectableListItem's.
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: EdgeInsets.fromLTRB(8, hasMenu ? 0 : 8, hasMenu ? 0 : 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          spacing: 2,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 8, right: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      spacing: 2,
                      children: [
                        SizedBox(
                          width: double.infinity,
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 2,
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              GenericChip(
                                label: employee.employeeCode,
                                color: AppTheme.secondaryColor,
                                fontSize: chipFontSize,
                              ),
                              SolidColorChip(
                                label: salaryTypeStatusLabel(employee.isActive),
                                color: salaryTypeStatusColor(employee.isActive),
                                fontSize: chipFontSize,
                              ),
                            ],
                          ),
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
                        child: const Text('Remove from Structure'),
                      ),
                    ],
                  ),
              ],
            ),

            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: ShapeDecoration(
                color: Colors.blueGrey.withAlpha(40),
                shape: RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: Wrap(
                spacing: 30,
                runSpacing: 2,
                children: [
                  TitleValueText(
                    title: employee.isHourly ? 'Rate:' : 'Salary:',
                    value: formatSalaryStructureAmount(
                      employee.amount,
                      hourly: employee.isHourly,
                    ),
                    style: theme.textTheme.labelLarge,
                  ),
                  TitleValueText(
                    title: 'From:',
                    value: formatSalaryStructureDate(employee.effectiveFrom),
                    style: theme.textTheme.labelLarge,
                  ),
                  TitleValueText(
                    title: 'To:',
                    value: to == null
                        ? 'Present'
                        : formatSalaryStructureDate(to),
                    style: theme.textTheme.labelLarge,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
