import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';

import '../../theme/app_status_colors.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../models/employee/employee_common_models.dart';
import '../../models/employee/employee_salary_structure_models.dart';
import '../../models/permission_models.dart';
import '../../providers/employeeProviders/employee_salary_structure_details_provider.dart';
import '../../providers/employeeProviders/employee_salary_structures_provider.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/info_card.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../salary/utils/salary_structure_utils.dart';
import '../salary/utils/salary_type_utils.dart';
import 'modals/employee_salary_structure_form_modal.dart';
import 'utils/employee_widgets.dart';

/// What the details route is opened with. The details response carries only
/// names, no company id, and the edit form needs one to scope its lookups, so
/// the list hands over the company it was open on.
class EmployeeSalaryStructureDetailsArgs {
  final int id;
  final int companyId;

  const EmployeeSalaryStructureDetailsArgs({
    required this.id,
    required this.companyId,
  });
}

/// One employee's salary structure assignment, from `{pk}/details/`: who, which
/// structure, what they are actually paid and the monthly breakdown with the
/// allowances and deductions in effect today. Edit, delete and the audit history
/// are the floating actions; a change refreshes the list too, because the two
/// providers share no state.
class EmployeeSalaryStructureDetailsScreen extends StatefulWidget {
  final EmployeeSalaryStructureDetailsArgs args;

  const EmployeeSalaryStructureDetailsScreen({super.key, required this.args});

  @override
  State<EmployeeSalaryStructureDetailsScreen> createState() =>
      _EmployeeSalaryStructureDetailsScreenState();
}

class _EmployeeSalaryStructureDetailsScreenState
    extends State<EmployeeSalaryStructureDetailsScreen> {
  int get _id => widget.args.id;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final provider = context.read<EmployeeSalaryStructureDetailsProvider>();
    provider.resetState();
    await provider.checkPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.fetchDetails(_id);
  }

  /// The list provider doesn't share state with this one, so refresh it
  /// explicitly after a change or the list would be stale on going back.
  Future<void> _refreshList() {
    return context.read<EmployeeSalaryStructuresProvider>().refreshList();
  }

  Future<void> _openEdit(EmployeeSalaryStructureDetailModel details) async {
    final provider = context.read<EmployeeSalaryStructureDetailsProvider>();
    final result = await showAppSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => EmployeeSalaryStructureFormModal(
        companyId: widget.args.companyId,
        initial: details,
      ),
    );
    if (result == null || !mounted) return;
    final success = await provider.updateAssignment(_id, result);
    if (!mounted || !success) return;
    await _refreshList();
  }

  Future<void> _confirmDelete(
    EmployeeSalaryStructureDetailModel details,
  ) async {
    final provider = context.read<EmployeeSalaryStructureDetailsProvider>();
    final deleted = await confirmEmployeeDelete(
      context,
      title: 'Delete Salary Structure Assignment',
      message:
          'Are you sure you want to delete the salary structure '
          'assignment of ${details.title}?',
      onDelete: () => provider.deleteAssignment(_id),
    );
    if (!deleted || !mounted) return;
    await _refreshList();
    AppRoutes.navigatorKey.currentState?.pop();
  }

  void _openHistory(EmployeeSalaryStructureDetailModel details) {
    showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => Consumer<EmployeeSalaryStructureDetailsProvider>(
        builder: (context, provider, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () =>
              provider.fetchHistoryById('$_id', force: true),
          title: 'Employee Salary Structure History',
          moduleHeaderWidget: Text(
            details.title,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          data: provider.historyById,
          status: provider.historyStatus,
          error: provider.historyError,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<EmployeeSalaryStructureDetailsProvider>();
    if (provider.permissionStatus == DataUiStatus.initial ||
        provider.permissionStatus == DataUiStatus.loading) {
      return _loadingShell();
    }
    if (!provider.hasViewPermission) {
      return Scaffold(
        appBar: AppBar(leading: _backButton()),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: NoPermissionDialog(
              requiredPermission: PermissionCheckRequest(
                PermissionFeature.employeeSalaryStructures,
                PermissionAction.view,
              ),
            ),
          ),
        ),
      );
    }

    final details = provider.details;
    return Scaffold(
      floatingActionButton: _buildFab(provider, details),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => provider.fetchDetails(_id, force: true),
          child: CustomScrollView(
            slivers: [
              CustomSliverAppBar(
                floating: true,
                pinned: true,
                leading: _backButton(),
                title: 'Salary Structure Details',
                subtitle: details?.title,
              ),
              ..._body(provider, details),
            ],
          ),
        ),
      ),
    );
  }

  Widget _loadingShell() {
    return Scaffold(
      appBar: AppBar(leading: _backButton()),
      body: const Center(child: CircularProgressIndicator()),
    );
  }

  Widget _backButton() {
    return IconButton(
      tooltip: 'Back',
      onPressed: () => AppRoutes.navigatorKey.currentState?.pop(),
      icon: const Icon(Icons.arrow_back_ios_new_rounded),
    );
  }

  List<Widget> _body(
    EmployeeSalaryStructureDetailsProvider provider,
    EmployeeSalaryStructureDetailModel? details,
  ) {
    if (provider.detailsStatus == DataUiStatus.initial ||
        provider.detailsStatus == DataUiStatus.loading) {
      return const [
        SliverFillRemaining(
          child: GenericSkeletonLoader(itemCount: 4, itemHeight: 145),
        ),
      ];
    }
    if (provider.detailsStatus == DataUiStatus.error) {
      return [
        EmployeeMessageSliver(
          message: provider.detailsError ?? 'Failed to load details',
          onRetry: () => provider.fetchDetails(_id, force: true),
        ),
      ];
    }
    if (details == null) {
      return const [
        EmployeeMessageSliver(message: 'No salary structure assignment found'),
      ];
    }

    final breakdown = details.breakdown;
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
        sliver: SliverList.list(
          children: [
            _informationCard(details),
            const SizedBox(height: 12),
            _employeeCard(details),
            const SizedBox(height: 12),
            _payCard(details),
            const SizedBox(height: 12),
            _periodCard(details),
            if (breakdown != null) ...[
              const SizedBox(height: 12),
              _breakdownCard(breakdown),
              if (breakdown.allowances.isNotEmpty) ...[
                const SizedBox(height: 12),
                _linesCard(
                  title: 'Allowances',
                  icon: Icons.add_card_rounded,
                  color: AppStatusColors.base(StatusTone.success),
                  lines: breakdown.allowances,
                ),
              ],
              if (breakdown.deductions.isNotEmpty) ...[
                const SizedBox(height: 12),
                _linesCard(
                  title: 'Deductions',
                  icon: Icons.remove_circle_outline_rounded,
                  color: AppStatusColors.base(StatusTone.warning),
                  lines: breakdown.deductions,
                ),
              ],
            ],
            const SizedBox(height: 12),
            _remarksCard(details),
            const SizedBox(height: 12),
            _auditCard(details),
          ],
        ),
      ),
    ];
  }

  Widget _informationCard(EmployeeSalaryStructureDetailModel details) {
    final chipTextStyle = Theme.of(context).textTheme.labelLarge;
    return InfoCardDetailed(
      icon: Icons.info_outline_rounded,
      color: AppTheme.secondaryColor,
      title: 'Assignment Information',
      rows: [
        InfoRow(
          icon: Icons.person_outline_rounded,
          label: 'Employee',
          value: details.employeeName,
        ),
        InfoRow(
          icon: Icons.tag_rounded,
          label: 'Employee ID',
          valueWidget: details.employeeId.isEmpty
              ? Text(
                  '—',
                  style: chipTextStyle?.copyWith(fontWeight: FontWeight.bold),
                )
              : GenericChip(
                  label: details.employeeId,
                  color: AppTheme.primaryColor,
                  fontSize: chipTextStyle?.fontSize,
                ),
        ),
        InfoRow(
          icon: Icons.account_balance_wallet_outlined,
          label: 'Salary Structure',
          value: details.structureName,
        ),
        InfoRow(
          icon: Icons.toggle_on_outlined,
          label: 'Status',
          valueWidget: SolidColorChip(
            label: salaryTypeStatusLabel(details.isActive),
            color: salaryTypeStatusColor(details.isActive),
            fontSize: chipTextStyle?.fontSize,
          ),
        ),
      ],
    );
  }

  Widget _employeeCard(EmployeeSalaryStructureDetailModel details) {
    final employee = details.employee;
    return InfoCardDetailed(
      icon: Icons.badge_outlined,
      color: AppTheme.primaryColor,
      title: 'Employee Profile',
      rows: [
        InfoRow(
          icon: Icons.apartment_rounded,
          label: 'Company',
          value: employee?.companyName ?? '—',
        ),
        InfoRow(
          icon: Icons.account_tree_outlined,
          label: 'Department',
          value: employee?.department ?? '—',
        ),
        InfoRow(
          icon: Icons.work_outline_rounded,
          label: 'Designation',
          value: employee?.designation ?? '—',
        ),
      ],
    );
  }

  /// What the employee is paid, and how that compares with the structure's own
  /// figure and the overrides on the assignment.
  Widget _payCard(EmployeeSalaryStructureDetailModel details) {
    final structure = details.structure;
    return InfoCardDetailed(
      icon: Icons.payments_outlined,
      color: context.statusColors.readableGraphic(
        AppStatusColors.base(StatusTone.success),
      ),
      title: 'Structure & Pay',
      rows: [
        InfoRow(
          icon: Icons.stacked_bar_chart_rounded,
          label: 'Salary Grade',
          value: structure?.salaryGradeName ?? '—',
        ),
        InfoRow(
          icon: Icons.category_outlined,
          label: 'Salary Type',
          value: salaryStructureTypeLabel(details.salaryType),
        ),
        InfoRow(
          icon: Icons.account_balance_wallet_outlined,
          label: salaryStructureAmountLabel(details.isHourly),
          value: formatSalaryStructureAmount(
            details.amount,
            hourly: details.isHourly,
          ),
        ),
        InfoRow(
          icon: Icons.layers_outlined,
          label: 'Structure Default',
          value: structure == null
              ? '—'
              : formatSalaryStructureAmount(
                  structure.amount,
                  hourly: structure.isHourly,
                ),
        ),
        InfoRow(
          icon: Icons.edit_note_rounded,
          label: 'Custom Base Salary',
          value: details.hasCustomBaseSalary
              ? formatSalaryTypeAmount(details.customBaseSalary!)
              : 'Not overridden',
        ),
        InfoRow(
          icon: Icons.schedule_rounded,
          label: 'Custom Hourly Rate',
          value: details.hasCustomHourlyRate
              ? formatSalaryStructureAmount(
                  details.customHourlyRate,
                  hourly: true,
                )
              : 'Not overridden',
        ),
      ],
    );
  }

  Widget _periodCard(EmployeeSalaryStructureDetailModel details) {
    return InfoCardDetailed(
      icon: Icons.date_range_rounded,
      color: context.statusColors.readableGraphic(
        AppStatusColors.hue(AccentHue.teal),
      ),
      title: 'Effective Period',
      rows: [
        InfoRow(
          icon: Icons.play_arrow_rounded,
          label: 'Effective From',
          value: formatEmployeeDate(details.effectiveFrom),
        ),
        InfoRow(
          icon: Icons.stop_rounded,
          label: 'Effective To',
          value: details.effectiveTo == null
              ? 'Present / Open'
              : formatEmployeeDate(details.effectiveTo),
        ),
      ],
    );
  }

  Widget _breakdownCard(EmployeeSalaryBreakdown breakdown) {
    final totals = breakdown.totals;
    return InfoCardDetailed(
      icon: Icons.calculate_outlined,
      color: AppTheme.primaryColor,
      title: 'Salary Breakdown',
      subtitle: breakdown.calculationDate == null
          ? null
          : 'As of ${formatEmployeeDate(breakdown.calculationDate)}',
      rows: [
        InfoRow(
          icon: Icons.payments_outlined,
          label: 'Monthly Salary',
          value: formatSalaryTypeAmount(breakdown.monthlySalary),
        ),
        InfoRow(
          icon: Icons.add_card_rounded,
          label: 'Total Allowances',
          value: formatSalaryTypeAmount(totals.totalAllowances),
        ),
        InfoRow(
          icon: Icons.account_balance_wallet_outlined,
          label: 'Gross Salary',
          value: formatSalaryTypeAmount(totals.grossSalary),
        ),
        InfoRow(
          icon: Icons.remove_circle_outline_rounded,
          label: 'Total Deductions',
          value: formatSalaryTypeAmount(totals.totalDeductions),
        ),
        InfoRow(
          icon: Icons.savings_outlined,
          label: 'Net Salary',
          value: formatSalaryTypeAmount(totals.netSalary),
        ),
      ],
    );
  }

  /// The allowances or deductions in effect, each with what it comes to. A line
  /// the employee carries themselves says so, and one with its own amount says
  /// that too.
  Widget _linesCard({
    required String title,
    required IconData icon,
    required Color color,
    required List<EmployeeSalaryBreakdownLine> lines,
  }) {
    final chipFontSize = Theme.of(context).textTheme.labelLarge?.fontSize;
    return InfoCardDetailed(
      icon: icon,
      color: context.statusColors.readableGraphic(color),
      title: title,
      rows: [
        for (final line in lines)
          InfoRow(
            icon: line.isPercentage
                ? Icons.percent_rounded
                : Icons.payments_outlined,
            label: line.label,
            // InfoRow drops a value widget straight into its Row, so it must
            // bring its own bounds or the chips push past the card.
            valueWidget: Expanded(
              flex: 1,
              child: Align(
                alignment: Alignment.centerRight,
                child: Wrap(
                  alignment: WrapAlignment.end,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 6,
                  runSpacing: 2,
                  children: [
                    if (line.isEmployeeSpecific)
                      GenericChip(
                        label: line.isOverridden
                            ? 'Employee · Custom'
                            : 'Employee',
                        color: AppStatusColors.hue(AccentHue.indigo),
                        fontSize: chipFontSize,
                      ),
                    if (line.isPercentage)
                      GenericChip(
                        label: formatSalaryTypePercentage(line.rate),
                        color: AppTheme.primaryColor,
                        fontSize: chipFontSize,
                      ),
                    Text(
                      formatSalaryTypeAmount(line.amount),
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _remarksCard(EmployeeSalaryStructureDetailModel details) {
    final theme = Theme.of(context);
    final isEmpty = details.remarks.isEmpty;
    return InfoCardDetailed(
      icon: Icons.notes_rounded,
      color: context.statusColors.readableGraphic(
        AppStatusColors.base(StatusTone.neutral),
      ),
      title: 'Remarks',
      rows: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            isEmpty ? 'No remarks provided.' : details.remarks,
            style: theme.textTheme.bodySmall?.copyWith(
              color: isEmpty ? theme.textTheme.labelLarge?.color : null,
            ),
          ),
        ),
      ],
    );
  }

  Widget _auditCard(EmployeeSalaryStructureDetailModel details) {
    return InfoCardDetailed(
      icon: Icons.event_note_rounded,
      color: AppTheme.secondaryColor,
      title: 'Audit Information',
      rows: [
        InfoRow(
          icon: Icons.event_outlined,
          label: 'Assigned At',
          value: formatSalaryTypeDateTime(details.createdAt),
        ),
        InfoRow(
          icon: Icons.update_rounded,
          label: 'Last Updated',
          value: formatSalaryTypeDateTime(details.updatedAt),
        ),
      ],
    );
  }

  Widget? _buildFab(
    EmployeeSalaryStructureDetailsProvider provider,
    EmployeeSalaryStructureDetailModel? details,
  ) {
    if (details == null || provider.detailsStatus != DataUiStatus.loaded) {
      return null;
    }
    final actions = <ActionButton>[
      if (provider.hasAuditViewPermission)
        ActionButton(
          onPressed: () => _openHistory(details),
          icon: Icons.history_rounded,
          color: AppTheme.secondaryColor,
          tooltip: 'Audit History',
        ),
      if (provider.hasDeletePermission)
        ActionButton(
          onPressed: () => _confirmDelete(details),
          icon: Icons.delete_rounded,
          color: AppTheme.dangerColor,
          tooltip: 'Delete Assignment',
        ),
      if (provider.hasUpdatePermission)
        ActionButton(
          onPressed: () => _openEdit(details),
          icon: Icons.edit_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Edit Assignment',
        ),
    ];
    if (actions.isEmpty) return null;
    if (actions.length == 1) {
      return FloatingActionButton(
        onPressed: actions.first.onPressed,
        tooltip: actions.first.tooltip,
        backgroundColor: actions.first.color,
        child: Icon(actions.first.icon),
      );
    }
    return ExpandableFab(children: actions);
  }
}
