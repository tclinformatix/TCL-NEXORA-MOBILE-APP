import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/businessCompany/company_department_models.dart';
import '../../models/permission_models.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../providers/businessCompanyProviders/company_department_details_provider.dart';
import '../../providers/businessCompanyProviders/company_department_provider.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/info_card.dart';
import '../../widgets/dialogs/confirmation_dialogs.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/text_item_display_widgets.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import 'company_department_employees_tab.dart';
import 'modals/company_department_modals.dart';
import 'utils/company_department_utils.dart';
import 'utils/company_group_utils.dart';

/// One company department, from `{pk}/details/`, in two tabs: the **primary
/// details** (overview, description and audit information, with edit, delete
/// and audit history as the floating actions) and the **assigned employees**
/// (see [CompanyDepartmentEmployeesTab]).
class CompanyDepartmentDetailsScreen extends StatefulWidget {
  final int departmentId;

  const CompanyDepartmentDetailsScreen({super.key, required this.departmentId});

  @override
  State<CompanyDepartmentDetailsScreen> createState() =>
      _CompanyDepartmentDetailsScreenState();
}

class _CompanyDepartmentDetailsScreenState
    extends State<CompanyDepartmentDetailsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  int get _id => widget.departmentId;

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
    final provider = context.read<CompanyDepartmentDetailsProvider>();
    provider.resetState();
    await provider.checkPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.fetchDetails(_id);
  }

  /// The list provider doesn't share state with this one, so refresh it
  /// explicitly after a change or the list would be stale on going back. (Not
  /// when the list was never opened, e.g. this page was reached directly: it
  /// has no company to ask for.)
  Future<void> _refreshList({bool afterDelete = false}) {
    final list = context.read<CompanyDepartmentProvider>();
    if (list.listStatus == DataUiStatus.initial) return Future.value();
    return list.refreshList(afterDelete: afterDelete);
  }

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> _openEdit(CompanyDepartmentDetailModel details) async {
    final provider = context.read<CompanyDepartmentDetailsProvider>();
    final result = await showModalBottomSheet<CompanyDepartmentFormData>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => CompanyDepartmentFormModal(
        // The company is read-only on edit, so it needs no list of companies.
        companies: const [],
        initial: details,
      ),
    );
    if (result == null || !mounted) return;
    final success = await provider.updateDepartment(_id, result);
    if (!mounted || !success) return;
    await _refreshList();
  }

  Future<void> _confirmDelete(CompanyDepartmentDetailModel details) async {
    var busy = false;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => DeleteDialog(
        title: 'Delete Company Department',
        subtitle:
            'Are you sure you want to delete this company department? '
            'It cannot be deleted while employees are assigned to it.',
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            Text(
              details.name,
              style: Theme.of(
                dialogContext,
              ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            if (details.employeeCount > 0)
              Text(
                '${departmentEmployeeCountLabel(details.employeeCount)} '
                'assigned',
                style: Theme.of(dialogContext).textTheme.labelLarge,
              ),
          ],
        ),
        isIrreversible: true,
        onDelete: () async {
          if (busy) return;
          busy = true;
          Navigator.pop(dialogContext);
          final success = await context
              .read<CompanyDepartmentDetailsProvider>()
              .deleteDepartment(_id);
          if (!mounted || !success) return;
          await _refreshList(afterDelete: true);
          AppRoutes.navigatorKey.currentState?.pop();
        },
      ),
    );
  }

  void _openHistory(CompanyDepartmentDetailModel details) {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => Consumer<CompanyDepartmentDetailsProvider>(
        builder: (context, provider, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () => provider.fetchHistoryById(_id, force: true),
          title: 'Company Department History',
          moduleHeaderWidget: Text(
            details.name,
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
    final provider = context.watch<CompanyDepartmentDetailsProvider>();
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
                PermissionFeature.companyDepartment,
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
            title: 'Company Department Details',
            subtitle: details?.name,
            appBarBottomWidget: PreferredSize(
              preferredSize: const Size.fromHeight(kToolbarHeight - 14),
              child: TabBar(
                controller: _tabController,
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                tabs: const [
                  TabHeader(
                    title: 'Primary Details',
                    icon: Icons.info_outline_rounded,
                  ),
                  TabHeader(
                    title: 'Assigned Employees',
                    icon: Icons.groups_2_outlined,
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
              departmentId: _id,
              onEdit: _openEdit,
              onDelete: _confirmDelete,
              onHistory: _openHistory,
            ),
            CompanyDepartmentEmployeesTab(departmentId: _id),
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

// ── Primary details tab ───────────────────────────────────────────────────────

class _DetailsTab extends StatelessWidget {
  final int departmentId;
  final Future<void> Function(CompanyDepartmentDetailModel) onEdit;
  final Future<void> Function(CompanyDepartmentDetailModel) onDelete;
  final void Function(CompanyDepartmentDetailModel) onHistory;

  const _DetailsTab({
    required this.departmentId,
    required this.onEdit,
    required this.onDelete,
    required this.onHistory,
  });

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CompanyDepartmentDetailsProvider>();
    final details = provider.details;

    return Scaffold(
      resizeToAvoidBottomInset: false,
      floatingActionButton: _buildFab(provider, details),
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          onRefresh: () => provider.fetchDetails(departmentId, force: true),
          child: CustomScrollView(slivers: _body(context, provider, details)),
        ),
      ),
    );
  }

  List<Widget> _body(
    BuildContext context,
    CompanyDepartmentDetailsProvider provider,
    CompanyDepartmentDetailModel? details,
  ) {
    if (provider.detailsStatus == DataUiStatus.initial ||
        provider.detailsStatus == DataUiStatus.loading) {
      return const [
        SliverFillRemaining(
          child: GenericSkeletonLoader(itemCount: 3, itemHeight: 145),
        ),
      ];
    }
    if (provider.detailsStatus == DataUiStatus.error) {
      return [_message(provider.detailsError ?? 'Failed to load details')];
    }
    if (details == null) {
      return [_message('No company department details found')];
    }
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
        sliver: SliverList.list(
          children: [
            _overviewCard(details),
            const SizedBox(height: 12),
            _descriptionCard(context, details),
            const SizedBox(height: 12),
            _auditCard(details),
          ],
        ),
      ),
    ];
  }

  static String _orDash(String value) => value.trim().isEmpty ? '—' : value;

  /// `InfoRow` puts its `valueWidget` straight into a `Row`, so a wide chip
  /// would squeeze the label to nothing; this gives it a flexible,
  /// right-aligned slot that wraps instead.
  Widget _valueSlot(Widget child) => Expanded(
    child: Align(alignment: Alignment.centerRight, child: child),
  );

  Widget _overviewCard(CompanyDepartmentDetailModel details) {
    return InfoCardDetailed(
      icon: Icons.account_tree_outlined,
      color: AppTheme.secondaryColor,
      title: 'Department Overview',
      rows: [
        InfoRow(
          icon: Icons.badge_outlined,
          label: 'Department Name',
          value: details.name,
        ),
        InfoRow(
          icon: Icons.qr_code_2_rounded,
          label: 'Department Code',
          value: details.departmentCode.isEmpty ? '—' : null,
          valueWidget: details.departmentCode.isEmpty
              ? null
              : _valueSlot(DepartmentCodeChip(code: details.departmentCode)),
        ),
        InfoRow(
          icon: Icons.pin_outlined,
          label: 'Department ID Prefix',
          value: _orDash(details.departmentIdPrefix),
        ),
        InfoRow(
          icon: Icons.business_rounded,
          label: 'Affiliated Company',
          value: _orDash(details.companyName),
        ),
        InfoRow(
          icon: Icons.location_on_outlined,
          label: 'Location',
          value: _orDash(details.locationName),
        ),
        InfoRow(
          icon: Icons.subdirectory_arrow_right_rounded,
          label: 'Parent Department',
          value: _orDash(details.parentDepartmentName),
        ),
        InfoRow(
          icon: Icons.folder_copy_outlined,
          label: 'Department Types',
          value: details.departmentTypeNames.isEmpty ? '—' : null,
          valueWidget: details.departmentTypeNames.isEmpty
              ? null
              : _valueSlot(
                  Align(
                    alignment: Alignment.centerRight,
                    child: DepartmentTypeChips(
                      names: details.departmentTypeNames,
                      isRightAlign: true,
                    ),
                  ),
                ),
        ),
        InfoRow(
          icon: Icons.groups_2_outlined,
          label: 'Assigned Employees',
          value: departmentEmployeeCountLabel(details.employeeCount),
        ),
      ],
    );
  }

  Widget _descriptionCard(
    BuildContext context,
    CompanyDepartmentDetailModel details,
  ) {
    final theme = Theme.of(context);
    final hasDescription = details.description.trim().isNotEmpty;
    return InfoCardDetailed(
      icon: Icons.notes_rounded,
      color: Colors.blueGrey,
      title: 'Description & Responsibilities',
      rows: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            hasDescription ? details.description : 'No description provided.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: hasDescription ? null : theme.textTheme.labelLarge?.color,
            ),
          ),
        ),
      ],
    );
  }

  Widget _auditCard(CompanyDepartmentDetailModel details) {
    return InfoCardDetailed(
      icon: Icons.event_note_rounded,
      color: AppTheme.secondaryColor,
      title: 'System & Audit Information',
      rows: [
        InfoRow(
          icon: Icons.event_outlined,
          label: 'Created',
          value: formatCompanyGroupDateTime(details.createdAt),
        ),
        InfoRow(
          icon: Icons.update_rounded,
          label: 'Last Updated',
          value: formatCompanyGroupDateTime(details.updatedAt),
        ),
      ],
    );
  }

  Widget? _buildFab(
    CompanyDepartmentDetailsProvider provider,
    CompanyDepartmentDetailModel? details,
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
      if (provider.hasUpdatePermission)
        ActionButton(
          onPressed: () => onEdit(details),
          icon: Icons.edit_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Edit Company Department',
        ),
      if (provider.hasDeletePermission)
        ActionButton(
          onPressed: () => onDelete(details),
          icon: Icons.delete_rounded,
          color: AppTheme.dangerColor,
          tooltip: 'Delete Company Department',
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
