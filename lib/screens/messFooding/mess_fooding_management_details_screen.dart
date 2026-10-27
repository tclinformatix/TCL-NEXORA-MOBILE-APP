import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../modals/audit_history_by_id_modal.dart';
import '../../models/messFooding/mess_fooding_common_models.dart';
import '../../models/messFooding/mess_fooding_header_models.dart';
import '../../models/permission_models.dart';
import '../../providers/messFoodingProviders/mess_fooding_header_details_provider.dart';
import '../../providers/messFoodingProviders/mess_fooding_header_provider.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/info_card.dart';
import '../../widgets/dialogs/confirmation_dialogs.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/details_app_bar_actions.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/text_item_display_widgets.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import 'mess_fooding_collections_tab.dart';
import 'mess_fooding_disbursements_tab.dart';
import 'modals/mess_fooding_header_modals.dart';
import 'utils/mess_fooding_utils.dart';
import 'utils/mess_fooding_widgets.dart';

/// One mess fooding header, from `{pk}/details/`: its details (with edit,
/// delete and the audit history as the floating actions, and the payroll
/// collections), and — for the users who may see them — its collection records
/// and disbursements as tabs. Submit, finalize and the PDF are app bar actions.
class MessFoodingManagementDetailsScreen extends StatefulWidget {
  final int headerId;

  const MessFoodingManagementDetailsScreen({super.key, required this.headerId});

  @override
  State<MessFoodingManagementDetailsScreen> createState() =>
      _MessFoodingManagementDetailsScreenState();
}

class _MessFoodingManagementDetailsScreenState
    extends State<MessFoodingManagementDetailsScreen>
    with TickerProviderStateMixin {
  /// Created once the permission check says which tabs there are.
  TabController? _tabController;

  int get _id => widget.headerId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _tabController?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted) return;
    final provider = context.read<MessFoodingHeaderDetailsProvider>();
    provider.resetState();
    await provider.checkPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    _syncTabs(provider);
    await provider.fetchDetails(_id);
    if (!mounted) return;
    await provider.fetchTotals(_id);
  }

  /// One tab per thing the user may see: the details always, then the
  /// collection records and the disbursements (separate features, each with its
  /// own `view`).
  List<_HeaderTab> _tabsFor(MessFoodingHeaderDetailsProvider provider) => [
    _HeaderTab.details,
    if (provider.canViewCollections) _HeaderTab.collections,
    if (provider.canViewDisbursements) _HeaderTab.disbursements,
  ];

  void _syncTabs(MessFoodingHeaderDetailsProvider provider) {
    final length = _tabsFor(provider).length;
    if (_tabController?.length == length) return;
    final old = _tabController;
    setState(() {
      _tabController = TabController(length: length, vsync: this);
    });
    // After the frame that stops using it.
    WidgetsBinding.instance.addPostFrameCallback((_) => old?.dispose());
  }

  /// The list provider doesn't share state with this one, so refresh it
  /// explicitly after a change or the list would be stale on going back.
  Future<void> _refreshList({bool afterDelete = false}) {
    return context.read<MessFoodingHeaderProvider>().refreshList(
      afterDelete: afterDelete,
    );
  }

  /// A disbursement or collection changed: the summary figures are stale.
  Future<void> _onEntriesChanged() async {
    await context.read<MessFoodingHeaderDetailsProvider>().fetchTotals(_id);
  }

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> _openEdit(MessFoodingHeaderDetailModel details) async {
    final period = details.payPeriod;
    final companyId = period?.companyId;
    if (period == null || companyId == null) return;
    final provider = context.read<MessFoodingHeaderDetailsProvider>();
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => MessFoodingHeaderFormModal(
        company: MessFoodingCompanyModel(
          id: companyId,
          name: period.companyName ?? details.companyName,
        ),
        initial: details,
      ),
    );
    if (result == null || !mounted) return;
    final success = await provider.updateHeader(_id, result);
    if (!mounted || !success) return;
    await _refreshList();
    if (mounted) await provider.fetchTotals(_id);
  }

  Future<void> _confirmDelete(MessFoodingHeaderDetailModel details) async {
    var busy = false;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => DeleteDialog(
        title: 'Delete Mess Fooding Header',
        subtitle:
            'Are you sure you want to delete this mess fooding header? '
            'Its disbursements and collection records are deleted with it.',
        content: Text(
          details.title,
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
              .read<MessFoodingHeaderDetailsProvider>()
              .deleteHeader(_id);
          if (!mounted || !success) return;
          await _refreshList(afterDelete: true);
          AppRoutes.navigatorKey.currentState?.pop();
        },
      ),
    );
  }

  /// Submit and finalize ask first: neither can be taken back.
  Future<void> _confirmWorkflow({
    required MessFoodingHeaderDetailModel details,
    required String title,
    required String message,
    required String confirmLabel,
    required IconData icon,
    required Future<bool> Function(MessFoodingHeaderDetailsProvider) action,
  }) async {
    var busy = false;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => ActionConfirmationDialog(
        icon: icon,
        primaryColor: AppTheme.primaryColor,
        title: title,
        subtitle: message,
        content: Text(
          details.title,
          style: Theme.of(
            dialogContext,
          ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        isContentBoxed: true,
        isIrreversible: false,
        confirmLabel: confirmLabel,
        confirmIcon: icon,
        onConfirm: () async {
          if (busy) return;
          busy = true;
          Navigator.pop(dialogContext);
          final success = await action(
            context.read<MessFoodingHeaderDetailsProvider>(),
          );
          if (!mounted || !success) return;
          await _refreshList();
        },
      ),
    );
  }

  void _openHistory(MessFoodingHeaderDetailModel details) {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => Consumer<MessFoodingHeaderDetailsProvider>(
        builder: (context, provider, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () => provider.fetchHistoryById(_id, force: true),
          title: 'Mess Fooding Header History',
          moduleHeaderWidget: Text(
            details.title,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          data: provider.historyById,
          status: provider.historyByIdStatus,
          error: provider.historyByIdError,
        ),
      ),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MessFoodingHeaderDetailsProvider>();
    final tabController = _tabController;
    if (provider.permissionStatus == DataUiStatus.initial ||
        provider.permissionStatus == DataUiStatus.loading ||
        (provider.hasViewPermission && tabController == null)) {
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
                PermissionFeature.messFoodingManagement,
                PermissionAction.view,
              ),
            ),
          ),
        ),
      );
    }

    final details = provider.details;
    // Only a successfully loaded record is shown; a failed reload keeps the
    // old one in the provider but must not hide the error.
    final loadedDetails = provider.detailsStatus == DataUiStatus.loaded
        ? details
        : null;
    final tabs = _tabsFor(provider);

    return Scaffold(
      body: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) => [
          CustomSliverAppBar(
            floating: true,
            pinned: true,
            leading: _backButton(),
            title: 'Mess Fooding Header',
            subtitle: details?.title,
            actions: _appBarActions(provider, details),
            appBarBottomWidget: loadedDetails != null && tabs.length > 1
                ? PreferredSize(
                    preferredSize: const Size.fromHeight(kToolbarHeight - 14),
                    child: TabBar(
                      controller: tabController,
                      isScrollable: true,
                      tabAlignment: TabAlignment.start,
                      tabs: [for (final tab in tabs) tab.header],
                    ),
                  )
                : null,
          ),
        ],
        body: SafeArea(
          top: false,
          child: loadedDetails == null
              ? _StatusBody(provider: provider, headerId: _id)
              : tabs.length == 1
              ? _DetailsTab(
                  headerId: _id,
                  onEdit: _openEdit,
                  onDelete: _confirmDelete,
                  onHistory: _openHistory,
                )
              : TabBarView(
                  controller: tabController,
                  children: [
                    for (final tab in tabs)
                      switch (tab) {
                        _HeaderTab.details => _DetailsTab(
                          headerId: _id,
                          onEdit: _openEdit,
                          onDelete: _confirmDelete,
                          onHistory: _openHistory,
                        ),
                        _HeaderTab.collections => _guardedTab(
                          loadedDetails,
                          (companyId) => MessFoodingCollectionsTab(
                            header: loadedDetails,
                            companyId: companyId,
                            remainingBudget:
                                provider.totalsStatus == DataUiStatus.loaded
                                ? provider.totals.netBalance
                                : null,
                            onChanged: _onEntriesChanged,
                          ),
                        ),
                        _HeaderTab.disbursements => _guardedTab(
                          loadedDetails,
                          (companyId) => MessFoodingDisbursementsTab(
                            header: loadedDetails,
                            companyId: companyId,
                            onChanged: _onEntriesChanged,
                          ),
                        ),
                      },
                  ],
                ),
        ),
      ),
    );
  }

  /// The entry tabs list under the header's company; the detail response always
  /// carries it in the pay period, but say so rather than crash if it didn't.
  Widget _guardedTab(
    MessFoodingHeaderDetailModel details,
    Widget Function(int companyId) build,
  ) {
    final companyId = details.payPeriod?.companyId;
    if (companyId == null) {
      return const Center(child: Text("This header's company is unknown."));
    }
    return build(companyId);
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

  /// Submit and finalize (each only while the header's status allows it and the
  /// user may), and the PDF.
  List<Widget> _appBarActions(
    MessFoodingHeaderDetailsProvider provider,
    MessFoodingHeaderDetailModel? details,
  ) {
    if (details == null || provider.detailsStatus != DataUiStatus.loaded) {
      return const [];
    }
    final busy = provider.actionInFlight;
    return buildDetailsAppBarActions(
      actions: [
        if (provider.hasSubmitPermission && details.canSubmit)
          DetailsBarAction(
            label: 'Submit Header',
            icon: Icons.send_rounded,
            onPressed: busy
                ? null
                : () => _confirmWorkflow(
                    details: details,
                    title: 'Submit Mess Fooding Header',
                    message:
                        'Once submitted, the header and its records can no '
                        'longer be edited. It then waits to be finalized.',
                    confirmLabel: 'Submit',
                    icon: Icons.send_rounded,
                    action: (p) => p.submitHeader(_id),
                  ),
          ),
        if (provider.hasFinalizePermission && details.canFinalize)
          DetailsBarAction(
            label: 'Finalize Header',
            icon: Icons.verified_rounded,
            onPressed: busy
                ? null
                : () => _confirmWorkflow(
                    details: details,
                    title: 'Finalize Mess Fooding Header',
                    message:
                        'A finalized header is deducted from the employees\' '
                        'salaries by the next payroll run for this pay period.',
                    confirmLabel: 'Finalize',
                    icon: Icons.verified_rounded,
                    action: (p) => p.finalizeHeader(_id),
                  ),
          ),
        if (provider.hasExportPermission)
          DetailsBarAction(
            label: 'Export PDF',
            icon: Icons.picture_as_pdf_outlined,
            loading: provider.exporting,
            onPressed: provider.exporting ? null : provider.exportPdf,
          ),
      ],
    );
  }
}

enum _HeaderTab {
  details,
  collections,
  disbursements;

  Widget get header => switch (this) {
    details => const TabHeader(
      title: 'Details',
      icon: Icons.info_outline_rounded,
    ),
    collections => const TabHeader(
      title: 'Collection Records',
      icon: Icons.groups_2_outlined,
    ),
    disbursements => const TabHeader(
      title: 'Disbursements',
      icon: Icons.wallet_outlined,
    ),
  };
}

// ── Loading / error body ──────────────────────────────────────────────────────

class _StatusBody extends StatelessWidget {
  final MessFoodingHeaderDetailsProvider provider;
  final int headerId;

  const _StatusBody({required this.provider, required this.headerId});

  @override
  Widget build(BuildContext context) {
    final loading =
        provider.detailsStatus == DataUiStatus.initial ||
        provider.detailsStatus == DataUiStatus.loading;
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: () async {
          await provider.fetchDetails(headerId, force: true);
          await provider.fetchTotals(headerId);
        },
        child: CustomScrollView(
          slivers: [
            if (loading)
              const SliverFillRemaining(
                child: GenericSkeletonLoader(itemCount: 4, itemHeight: 145),
              )
            else
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      provider.detailsError ??
                          'No mess fooding header details found',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ── Details tab ───────────────────────────────────────────────────────────────

class _DetailsTab extends StatelessWidget {
  final int headerId;
  final Future<void> Function(MessFoodingHeaderDetailModel) onEdit;
  final Future<void> Function(MessFoodingHeaderDetailModel) onDelete;
  final void Function(MessFoodingHeaderDetailModel) onHistory;

  const _DetailsTab({
    required this.headerId,
    required this.onEdit,
    required this.onDelete,
    required this.onHistory,
  });

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MessFoodingHeaderDetailsProvider>();
    final details = provider.details;

    return Scaffold(
      resizeToAvoidBottomInset: false,
      floatingActionButton: _buildFab(provider, details),
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          onRefresh: () async {
            await provider.fetchDetails(headerId, force: true);
            await provider.fetchTotals(headerId);
          },
          child: CustomScrollView(
            slivers: [
              if (details != null)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
                  sliver: SliverList.list(
                    children: [
                      _informationCard(context, details),
                      if (provider.canViewCollections) ...[
                        const SizedBox(height: 12),
                        MessFoodingSummaryCard(totals: provider.totals),
                      ],
                      const SizedBox(height: 12),
                      MessFoodingPayrollCollectionsCard(
                        collections: details.payrollCollections,
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _informationCard(
    BuildContext context,
    MessFoodingHeaderDetailModel details,
  ) {
    final chipFontSize = Theme.of(context).textTheme.labelLarge?.fontSize;
    final period = details.payPeriod;
    return InfoCardDetailed(
      icon: Icons.info_outline_rounded,
      color: AppTheme.secondaryColor,
      title: 'Header Information',
      rows: [
        InfoRow(
          icon: Icons.restaurant_rounded,
          label: 'Location',
          value: details.locationName.isEmpty ? '—' : details.locationName,
        ),
        InfoRow(
          icon: Icons.apartment_rounded,
          label: 'Company',
          value: details.companyName.isEmpty ? '—' : details.companyName,
        ),
        InfoRow(
          icon: Icons.calendar_month_outlined,
          label: 'Pay Period',
          value: period?.periodName ?? '—',
        ),
        InfoRow(
          icon: Icons.date_range_outlined,
          label: 'Period Dates',
          value: messFoodingPeriodRange(period?.startDate, period?.endDate),
        ),
        InfoRow(
          icon: Icons.rule_rounded,
          label: 'Status',
          valueWidget: MessFoodingStatusChip(
            status: details.status,
            fontSize: chipFontSize,
          ),
        ),
      ],
    );
  }

  Widget? _buildFab(
    MessFoodingHeaderDetailsProvider provider,
    MessFoodingHeaderDetailModel? details,
  ) {
    if (details == null || provider.detailsStatus != DataUiStatus.loaded) {
      return null;
    }
    final busy = provider.actionInFlight;
    final actions = <ActionButton>[
      if (provider.hasAuditViewPermission)
        ActionButton(
          onPressed: () => onHistory(details),
          icon: Icons.history_rounded,
          color: AppTheme.secondaryColor,
          tooltip: 'Audit History',
        ),
      if (provider.hasDeletePermission && details.canDelete)
        ActionButton(
          onPressed: busy ? null : () => onDelete(details),
          icon: Icons.delete_rounded,
          color: AppTheme.dangerColor,
          tooltip: 'Delete Header',
        ),
      if (provider.hasUpdatePermission && details.canEdit)
        ActionButton(
          onPressed: busy ? null : () => onEdit(details),
          icon: Icons.edit_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Edit Header',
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
}
