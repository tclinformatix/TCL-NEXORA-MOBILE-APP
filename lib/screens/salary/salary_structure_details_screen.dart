import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../modals/audit_history_by_id_modal.dart';
import '../../models/permission_models.dart';
import '../../models/salary/salary_structure_models.dart';
import '../../providers/salaryProviders/salary_structure_details_provider.dart';
import '../../providers/salaryProviders/salary_structure_provider.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/info_card.dart';
import '../../widgets/dialogs/confirmation_dialogs.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/details_app_bar_actions.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/show_toast_message.dart';
import '../../widgets/general/text_item_display_widgets.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import 'modals/salary_structure_action_modals.dart';
import 'modals/salary_structure_analysis_modals.dart';
import 'modals/salary_structure_compare_modal.dart';
import 'modals/salary_structure_form_modal.dart';
import 'salary_structure_components_tab.dart';
import 'salary_structure_employees_tab.dart';
import 'utils/salary_structure_utils.dart';
import 'utils/salary_type_utils.dart';

/// One salary structure, from `{pk}/details/`, in three tabs: the details
/// (with edit, delete and the audit history as the floating actions), its
/// components (allowance and deduction types) and the employees assigned to it.
/// Breakdown, validate, compare and clone are app bar actions.
class SalaryStructureDetailsScreen extends StatefulWidget {
  final int structureId;

  const SalaryStructureDetailsScreen({super.key, required this.structureId});

  @override
  State<SalaryStructureDetailsScreen> createState() =>
      _SalaryStructureDetailsScreenState();
}

class _SalaryStructureDetailsScreenState
    extends State<SalaryStructureDetailsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  int get _id => widget.structureId;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted) return;
    final provider = context.read<SalaryStructureDetailsProvider>();
    provider.resetState();
    await provider.checkPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await Future.wait([
      provider.fetchDetails(_id),
      provider.fetchSalaryTypes(),
      provider.fetchEmployees(_id),
    ]);
  }

  /// The list provider doesn't share state with this one, so refresh it
  /// explicitly after a change or the list would be stale on going back.
  Future<void> _refreshList({bool afterDelete = false}) {
    return context.read<SalaryStructureProvider>().refreshList(
      afterDelete: afterDelete,
    );
  }

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> _openEdit(SalaryStructureDetailModel details) async {
    final provider = context.read<SalaryStructureDetailsProvider>();
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => SalaryStructureFormModal(
        companies: const [],
        salaryTypes: provider.salaryTypes,
        initial: details,
      ),
    );
    if (result == null || !mounted) return;
    final success = await provider.updateStructure(_id, result);
    if (!mounted || !success) return;
    await _refreshList();
  }

  Future<void> _confirmDelete(SalaryStructureDetailModel details) async {
    // The backend refuses while employees are assigned (the assignments would
    // be lost with the structure), so say so before asking.
    if (details.employeesCount > 0) {
      CustomToast.showToast(
        'This structure is assigned to '
        '${salaryStructureCountLabel(details.employeesCount, 'employee')}. '
        'Remove them from it before deleting.',
        type: ToastType.warning,
      );
      return;
    }

    var busy = false;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => DeleteDialog(
        title: 'Delete Salary Structure',
        subtitle: 'Are you sure you want to delete this salary structure?',
        content: Text(
          details.structureName,
          style: Theme.of(
            dialogContext,
          ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        isIrreversible: true,
        onDelete: () async {
          if (busy) return;
          busy = true;
          Navigator.pop(dialogContext);
          final success = await context
              .read<SalaryStructureDetailsProvider>()
              .deleteStructure(_id);
          if (!mounted || !success) return;
          await _refreshList(afterDelete: true);
          AppRoutes.navigatorKey.currentState?.pop();
        },
      ),
    );
  }

  void _openHistory(SalaryStructureDetailModel details) {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => Consumer<SalaryStructureDetailsProvider>(
        builder: (context, provider, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () => provider.fetchHistoryById(_id, force: true),
          title: 'Salary Structure History',
          moduleHeaderWidget: Text(
            details.structureName,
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

  void _openBreakdown(SalaryStructureDetailModel details) {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => SalaryStructureBreakdownModal(
        structureId: _id,
        structureName: details.structureName,
        isHourly: details.isHourly,
        amount: details.amount,
      ),
    );
  }

  void _openValidate(SalaryStructureDetailModel details) {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => SalaryStructureValidateModal(
        structureId: _id,
        structureName: details.structureName,
      ),
    );
  }

  void _openCompare(SalaryStructureDetailModel details) {
    final companyId = details.company?.id;
    if (companyId == null) return;
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) =>
          SalaryStructureCompareModal(companyId: companyId, initialIds: [_id]),
    );
  }

  Future<void> _clone(SalaryStructureDetailModel details) async {
    final provider = context.read<SalaryStructureDetailsProvider>();
    final name = await askSalaryStructureCloneName(
      context,
      structureName: details.structureName,
    );
    if (name == null || !mounted) return;
    final copyId = await provider.cloneStructure(_id, name);
    if (copyId == null || !mounted) return;
    await _refreshList();
    if (!mounted) return;
    // The copy is a new record: open it, as the web does.
    AppRoutes.navigatorKey.currentState?.pushReplacementNamed(
      AppRoutes.salaryStructureDetails,
      arguments: copyId,
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SalaryStructureDetailsProvider>();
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
                PermissionFeature.salaryStructures,
                PermissionAction.view,
              ),
            ),
          ),
        ),
      );
    }

    final details = provider.details;
    return Scaffold(
      body: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) => [
          CustomSliverAppBar(
            floating: true,
            pinned: true,
            leading: _backButton(),
            title: 'Salary Structure Details',
            subtitle: details?.structureName,
            actions: _appBarActions(provider, details),
            appBarBottomWidget: PreferredSize(
              preferredSize: const Size.fromHeight(kToolbarHeight - 14),
              child: TabBar(
                controller: _tabController,
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                tabs: const [
                  TabHeader(title: 'Details', icon: Icons.info_outline_rounded),
                  TabHeader(
                    title: 'Components & Structure Adjustments',
                    icon: Icons.tune_rounded,
                  ),
                  TabHeader(
                    title: 'Assigned Employees',
                    icon: Icons.people_outline_rounded,
                  ),
                ],
              ),
            ),
          ),
        ],
        body: TabBarView(
          controller: _tabController,
          children: [
            _DetailsTab(
              structureId: _id,
              onEdit: _openEdit,
              onDelete: _confirmDelete,
              onHistory: _openHistory,
            ),
            SalaryStructureComponentsTab(structureId: _id),
            SalaryStructureEmployeesTab(structureId: _id),
          ],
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
      onPressed: () => AppRoutes.navigatorKey.currentState?.pop(),
      icon: const Icon(Icons.arrow_back_ios_new_rounded),
    );
  }

  /// Breakdown (any viewer), validate and compare (`analysis`) and clone
  /// (`create`). With more than three they fold into one overflow menu.
  List<Widget> _appBarActions(
    SalaryStructureDetailsProvider provider,
    SalaryStructureDetailModel? details,
  ) {
    if (details == null || provider.detailsStatus != DataUiStatus.loaded) {
      return const [];
    }
    return buildDetailsAppBarActions(
      actions: [
        DetailsBarAction(
          label: 'Salary Breakdown',
          icon: Icons.calculate_outlined,
          onPressed: () => _openBreakdown(details),
        ),
        if (provider.hasAnalysisPermission)
          DetailsBarAction(
            label: 'Validate Structure',
            icon: Icons.verified_user_outlined,
            onPressed: () => _openValidate(details),
          ),
        if (provider.hasAnalysisPermission && details.company != null)
          DetailsBarAction(
            label: 'Compare Structures',
            icon: Icons.compare_arrows_rounded,
            onPressed: () => _openCompare(details),
          ),
        if (provider.hasCreatePermission)
          DetailsBarAction(
            label: 'Clone Structure',
            icon: Icons.copy_rounded,
            onPressed: () => _clone(details),
          ),
      ],
    );
  }
}

// ── Details tab ───────────────────────────────────────────────────────────────

class _DetailsTab extends StatelessWidget {
  final int structureId;
  final Future<void> Function(SalaryStructureDetailModel) onEdit;
  final Future<void> Function(SalaryStructureDetailModel) onDelete;
  final void Function(SalaryStructureDetailModel) onHistory;

  const _DetailsTab({
    required this.structureId,
    required this.onEdit,
    required this.onDelete,
    required this.onHistory,
  });

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SalaryStructureDetailsProvider>();
    final details = provider.details;

    return Scaffold(
      resizeToAvoidBottomInset: false,
      floatingActionButton: _buildFab(provider, details),
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          onRefresh: () => provider.fetchDetails(structureId, force: true),
          child: CustomScrollView(slivers: _body(context, provider, details)),
        ),
      ),
    );
  }

  List<Widget> _body(
    BuildContext context,
    SalaryStructureDetailsProvider provider,
    SalaryStructureDetailModel? details,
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
      return [_message(provider.detailsError ?? 'Failed to load details')];
    }
    if (details == null) {
      return [_message('No salary structure details found')];
    }
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
        sliver: SliverList.list(
          children: [
            _informationCard(context, details, provider),
            const SizedBox(height: 12),
            _compensationCard(details),
            const SizedBox(height: 12),
            _descriptionCard(context, details),
            const SizedBox(height: 12),
            _auditCard(details),
          ],
        ),
      ),
    ];
  }

  Widget _informationCard(
    BuildContext context,
    SalaryStructureDetailModel details,
    SalaryStructureDetailsProvider provider,
  ) {
    final chipTextStyle = Theme.of(context).textTheme.labelLarge;
    final grade = details.salaryGrade;
    return InfoCardDetailed(
      icon: Icons.info_outline_rounded,
      color: AppTheme.secondaryColor,
      title: 'Structure Information',
      rows: [
        InfoRow(
          icon: Icons.layers_outlined,
          label: 'Structure Name',
          value: details.structureName,
        ),
        InfoRow(
          icon: Icons.apartment_rounded,
          label: 'Company',
          value: details.company?.label ?? '—',
        ),
        InfoRow(
          icon: Icons.stacked_bar_chart_rounded,
          label: 'Salary Grade',
          valueWidget: grade == null
              ? Text(
                  '—',
                  style: chipTextStyle?.copyWith(fontWeight: FontWeight.bold),
                )
              : Wrap(
                  spacing: 8,
                  runSpacing: 2,
                  alignment: WrapAlignment.end,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      grade.gradeName,
                      style: chipTextStyle?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (grade.gradeCode.isNotEmpty)
                      GenericChip(
                        label: grade.gradeCode,
                        color: AppTheme.primaryColor,
                        fontSize: chipTextStyle?.fontSize,
                      ),
                  ],
                ),
        ),
        InfoRow(
          icon: Icons.toggle_on_outlined,
          label: 'Status',
          value: salaryTypeStatusLabel(details.isActive),
          valueWidget: SolidColorChip(
            label: salaryTypeStatusLabel(details.isActive),
            color: salaryTypeStatusColor(details.isActive),
            fontSize: chipTextStyle?.fontSize,
          ),
        ),
      ],
    );
  }

  Widget _compensationCard(SalaryStructureDetailModel details) {
    final grade = details.salaryGrade;
    return InfoCardDetailed(
      icon: Icons.payments_outlined,
      color: AppTheme.primaryColor,
      title: 'Compensation',
      rows: [
        InfoRow(
          icon: Icons.sync_alt_rounded,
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
        if (grade != null)
          InfoRow(
            icon: Icons.straighten_rounded,
            label: 'Grade Range',
            value:
                '${formatSalaryTypeAmount(grade.minSalary)}'
                ' – ${formatSalaryTypeAmount(grade.maxSalary)}',
          ),
        InfoRow(
          icon: Icons.add_circle_outline_rounded,
          label: 'Allowances',
          value: '${details.allowances.length}',
        ),
        InfoRow(
          icon: Icons.remove_circle_outline_rounded,
          label: 'Deductions',
          value: '${details.deductions.length}',
        ),
        InfoRow(
          icon: Icons.groups_2_outlined,
          label: 'Assigned Employees',
          value: '${details.employeesCount}',
        ),
      ],
    );
  }

  Widget _descriptionCard(
    BuildContext context,
    SalaryStructureDetailModel details,
  ) {
    final theme = Theme.of(context);
    final isEmpty = details.description.isEmpty;
    return InfoCardDetailed(
      icon: Icons.notes_rounded,
      color: Colors.blueGrey,
      title: 'Description',
      rows: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            isEmpty ? 'No description provided.' : details.description,
            style: theme.textTheme.bodySmall?.copyWith(
              color: isEmpty ? theme.textTheme.labelLarge?.color : null,
            ),
          ),
        ),
      ],
    );
  }

  Widget _auditCard(SalaryStructureDetailModel details) {
    return InfoCardDetailed(
      icon: Icons.event_note_rounded,
      color: AppTheme.secondaryColor,
      title: 'Audit Information',
      rows: [
        InfoRow(
          icon: Icons.event_outlined,
          label: 'Created',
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
    SalaryStructureDetailsProvider provider,
    SalaryStructureDetailModel? details,
  ) {
    if (details == null || provider.detailsStatus != DataUiStatus.loaded) {
      return null;
    }
    final actions = <ActionButton>[
      if (provider.hasAuditViewPermission)
        ActionButton(
          onPressed: () => onHistory(details),
          icon: Icons.history_rounded,
          color: AppTheme.secondaryColor,
          tooltip: 'Audit History',
        ),
      if (provider.hasDeletePermission)
        ActionButton(
          onPressed: () => onDelete(details),
          icon: Icons.delete_rounded,
          color: AppTheme.dangerColor,
          tooltip: 'Delete Salary Structure',
        ),
      if (provider.hasUpdatePermission)
        ActionButton(
          onPressed: () => onEdit(details),
          icon: Icons.edit_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Edit Salary Structure',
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
    return ExpandableFab(
      distance: actions.length == 2 ? 70 : 112,
      children: actions,
    );
  }

  Widget _message(String text) {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(text, textAlign: TextAlign.center),
        ),
      ),
    );
  }
}
