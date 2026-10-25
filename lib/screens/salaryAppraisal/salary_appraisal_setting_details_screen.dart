import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../modals/audit_history_by_id_modal.dart';
import '../../models/permission_models.dart';
import '../../models/salaryAppraisal/salary_appraisal_models.dart';
import '../../providers/salaryAppraisalProviders/salary_appraisal_setting_details_provider.dart';
import '../../providers/salaryAppraisalProviders/salary_appraisal_setting_provider.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/info_card.dart';
import '../../widgets/dialogs/confirmation_dialogs.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/text_item_display_widgets.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import 'modals/salary_appraisal_setting_modals.dart';
import 'salary_appraisal_setting_exempted_tab.dart';
import 'utils/salary_appraisal_utils.dart';
import '../salary/utils/salary_structure_utils.dart';

/// One company salary appraisal setting, from `{pk}/details/`, in two tabs: the
/// details (with edit, delete and the audit history as the floating actions) and
/// the employees exempted from the yearly run.
class SalaryAppraisalSettingDetailsScreen extends StatefulWidget {
  final int settingId;

  const SalaryAppraisalSettingDetailsScreen({
    super.key,
    required this.settingId,
  });

  @override
  State<SalaryAppraisalSettingDetailsScreen> createState() =>
      _SalaryAppraisalSettingDetailsScreenState();
}

class _SalaryAppraisalSettingDetailsScreenState
    extends State<SalaryAppraisalSettingDetailsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  int get _id => widget.settingId;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted) return;
    final provider = context.read<SalaryAppraisalSettingDetailsProvider>();
    provider.resetState();
    await provider.checkPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.fetchDetails(_id);
  }

  /// The list provider doesn't share state with this one, so refresh it
  /// explicitly after a change or the list would be stale on going back.
  Future<void> _refreshList({bool afterDelete = false}) {
    return context.read<SalaryAppraisalSettingProvider>().refreshList(
      afterDelete: afterDelete,
    );
  }

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> _openEdit(SalaryAppraisalSettingDetailModel details) async {
    final provider = context.read<SalaryAppraisalSettingDetailsProvider>();
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => SalaryAppraisalSettingFormModal(
        companies: const [],
        initial: details,
      ),
    );
    if (result == null || !mounted) return;
    final success = await provider.updateSetting(_id, result);
    if (!mounted || !success) return;
    await _refreshList();
  }

  Future<void> _confirmDelete(SalaryAppraisalSettingDetailModel details) async {
    var busy = false;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => DeleteDialog(
        title: 'Delete Salary Appraisal Setting',
        subtitle:
            'Are you sure you want to delete this salary appraisal setting? '
            'It cannot be deleted once salary increment requests belong to it.',
        content: Text(
          details.company?.name ?? 'Salary appraisal setting',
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
              .read<SalaryAppraisalSettingDetailsProvider>()
              .deleteSetting(_id);
          if (!mounted || !success) return;
          await _refreshList(afterDelete: true);
          AppRoutes.navigatorKey.currentState?.pop();
        },
      ),
    );
  }

  void _openHistory(SalaryAppraisalSettingDetailModel details) {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => Consumer<SalaryAppraisalSettingDetailsProvider>(
        builder: (context, provider, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () => provider.fetchHistoryById(_id, force: true),
          title: 'Salary Appraisal Setting History',
          moduleHeaderWidget: Text(
            details.company?.name ?? 'Salary Appraisal Setting',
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

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SalaryAppraisalSettingDetailsProvider>();
    if (provider.permissionStatus == DataUiStatus.initial ||
        provider.permissionStatus == DataUiStatus.loading) {
      return Scaffold(
        appBar: AppBar(leading: _backButton()),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    if (!provider.hasViewPermission) {
      return Scaffold(
        appBar: AppBar(leading: _backButton()),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: NoPermissionDialog(
              requiredPermission: PermissionCheckRequest(
                PermissionFeature.companySalaryAppraisalSettings,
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
            title: 'Salary Appraisal Setting',
            subtitle: details?.company?.name,
            appBarBottomWidget: PreferredSize(
              preferredSize: const Size.fromHeight(kToolbarHeight - 14),
              child: TabBar(
                controller: _tabController,
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                tabs: const [
                  TabHeader(title: 'Details', icon: Icons.info_outline_rounded),
                  TabHeader(
                    title: 'Exempted Employees',
                    icon: Icons.person_off_outlined,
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
              settingId: _id,
              onEdit: _openEdit,
              onDelete: _confirmDelete,
              onHistory: _openHistory,
            ),
            SalaryAppraisalSettingExemptedTab(settingId: _id),
          ],
        ),
      ),
    );
  }

  Widget _backButton() {
    return IconButton(
      onPressed: () => AppRoutes.navigatorKey.currentState?.pop(),
      icon: const Icon(Icons.arrow_back_ios_new_rounded),
    );
  }
}

// ── Details tab ───────────────────────────────────────────────────────────────

class _DetailsTab extends StatelessWidget {
  final int settingId;
  final Future<void> Function(SalaryAppraisalSettingDetailModel) onEdit;
  final Future<void> Function(SalaryAppraisalSettingDetailModel) onDelete;
  final void Function(SalaryAppraisalSettingDetailModel) onHistory;

  const _DetailsTab({
    required this.settingId,
    required this.onEdit,
    required this.onDelete,
    required this.onHistory,
  });

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SalaryAppraisalSettingDetailsProvider>();
    final details = provider.details;

    return Scaffold(
      resizeToAvoidBottomInset: false,
      floatingActionButton: _buildFab(provider, details),
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          onRefresh: () => provider.fetchDetails(settingId, force: true),
          child: CustomScrollView(slivers: _body(context, provider, details)),
        ),
      ),
    );
  }

  List<Widget> _body(
    BuildContext context,
    SalaryAppraisalSettingDetailsProvider provider,
    SalaryAppraisalSettingDetailModel? details,
  ) {
    if (provider.detailsStatus == DataUiStatus.initial ||
        provider.detailsStatus == DataUiStatus.loading) {
      return const [
        SliverFillRemaining(
          child: GenericSkeletonLoader(itemCount: 2, itemHeight: 190),
        ),
      ];
    }
    if (provider.detailsStatus == DataUiStatus.error) {
      return [_message(provider.detailsError ?? 'Failed to load details')];
    }
    if (details == null) {
      return [_message('No salary appraisal setting found')];
    }
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
        sliver: SliverList.list(
          children: [
            _policyCard(context, details),
            const SizedBox(height: 12),
            _exemptionsCard(details),
          ],
        ),
      ),
    ];
  }

  Widget _policyCard(
    BuildContext context,
    SalaryAppraisalSettingDetailModel details,
  ) {
    final chipFontSize = Theme.of(context).textTheme.labelLarge?.fontSize;
    return InfoCardDetailed(
      icon: Icons.settings_suggest_outlined,
      color: AppTheme.primaryColor,
      title: 'Appraisal Policy & Schedule',
      rows: [
        InfoRow(
          icon: Icons.apartment_rounded,
          label: 'Company',
          value: details.company?.label ?? '—',
        ),
        InfoRow(
          icon: Icons.percent_rounded,
          label: 'Appraisal Policy',
          valueWidget: GenericChip(
            label: formatAppraisalPercentage(details.policy),
            color: AppTheme.primaryColor,
            fontSize: chipFontSize,
          ),
        ),
        InfoRow(
          icon: Icons.calendar_month_outlined,
          label: 'Execution Month',
          value: details.monthName,
        ),
        InfoRow(
          icon: Icons.today_outlined,
          label: 'Execution Day',
          value: 'Day ${details.date}',
        ),
      ],
    );
  }

  Widget _exemptionsCard(SalaryAppraisalSettingDetailModel details) {
    final count = details.skipEmployees.length;
    return InfoCardDetailed(
      icon: Icons.person_off_outlined,
      color: Colors.orange,
      title: 'Exemptions',
      rows: [
        InfoRow(
          icon: Icons.groups_2_outlined,
          label: 'Exempted Employees',
          value: salaryStructureCountLabel(count, 'employee'),
        ),
      ],
    );
  }

  Widget? _buildFab(
    SalaryAppraisalSettingDetailsProvider provider,
    SalaryAppraisalSettingDetailModel? details,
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
          tooltip: 'Delete Salary Appraisal Setting',
        ),
      if (provider.hasUpdatePermission)
        ActionButton(
          onPressed: () => onEdit(details),
          icon: Icons.edit_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Edit Salary Appraisal Setting',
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
