import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/general/text_item_display_widgets.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../models/payroll/pay_period_models.dart';
import '../../models/permission_models.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../providers/payrollProviders/pay_period_provider.dart';
import '../../routes/app_routes.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/dialogs/confirmation_dialogs.dart';
import '../../widgets/filters/company_filter_dropdown.dart';
import '../../widgets/filters/entity_filter_dropdown.dart';
import '../../widgets/filters/feature_filter_drawer.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/infinite_scroll.dart';
import '../../widgets/general/selection_mode_widgets.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import 'modals/pay_period_modals.dart';
import 'utils/pay_period_utils.dart';
import '../../routes/app_navigation.dart';

/// Pay Periods (`pay-period`): a company's periods, newest first, with a filter
/// drawer (company, status).
///
/// A tap on a card opens the period's page (runs, money, disbursement). The
/// card's menu holds the rest: a quick **View** sheet of the period's own
/// fields, Edit, Delete (only while the server says the period may go) and
/// History. A long-press, or the app bar's menu, starts the selection mode for
/// a **bulk status update**; the FAB offers history, "generate periods" and
/// create.
class PayPeriodScreen extends StatefulWidget {
  const PayPeriodScreen({super.key});

  @override
  State<PayPeriodScreen> createState() => _PayPeriodScreenState();
}

class _PayPeriodScreenState extends State<PayPeriodScreen> {
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _filterCompanySearchController =
      TextEditingController();
  final TextEditingController _filterStatusSearchController =
      TextEditingController();

  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final provider = context.read<PayPeriodProvider>();
      provider.resetDataAndState();
      // Back navigation returning here brings the user's filters back; any
      // other visit starts fresh.
      final restored = AppNavigation.bindRestorable(context, provider);
      if (restored != null) {
        provider.restoreNavigationState(restored);
        _searchController.text = restored['search'] as String? ?? '';
        setState(() {});
      }
      await provider.checkActionPermissions(
        context: context,
        forceRefresh: true,
      );
      if (!mounted) return;
      if (!provider.hasViewPermission) return;
      await provider.fetchUtils();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _filterCompanySearchController.dispose();
    _filterStatusSearchController.dispose();
    _searchDebounce?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    final provider = context.read<PayPeriodProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted) return;
    if (!provider.hasViewPermission) return;
    await provider.fetchUtils(force: true);
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<PayPeriodProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<PayPeriodProvider>().clearSearch();
  }

  // ── Navigation, sheets and dialogs ────────────────────────────────────────

  void _openPeriodPage(PayPeriodModel period) {
    AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.payPeriodDetails,
      arguments: period.id,
    );
  }

  Future<void> _openQuickView(
    BuildContext context,
    PayPeriodProvider provider,
    PayPeriodModel period,
  ) async {
    unawaited(provider.fetchDetail(period.id));
    await showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => PayPeriodDetailsSheet(listed: period),
    );
    provider.clearDetail();
  }

  void _openModelHistoryModal(BuildContext context) {
    showAppSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => const AuditHistoryModal(
        baseEndpoint: ApiEndpoints.payPeriodModelHistory,
        fallbackModelName: 'Pay Period',
        backend: BackendSource.hrm,
      ),
    );
  }

  void _openHistoryByIdModal(BuildContext context, PayPeriodModel period) {
    showAppSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<PayPeriodProvider>(
        builder: (context, provider, _) {
          return AuditHistoryByIdModal(
            fetchAuditHistory: () =>
                provider.fetchHistoryById(id: period.id, force: true),
            title: 'Pay Period History',
            moduleHeaderWidget: Text(
              period.periodName,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            data: provider.historyById,
            status: provider.historyByIdStatus,
            error: provider.historyByIdError,
          );
        },
      ),
    );
  }

  Future<void> _openCreateModal(
    BuildContext context,
    PayPeriodProvider provider,
  ) async {
    final result = await showAppSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => PayPeriodFormModal(
        companies: provider.filterCompanies,
        statusOptions: provider.statusOptions,
        defaultCompanyId: provider.selectedCompanyId,
      ),
    );

    if (result == null || !context.mounted) return;
    await provider.createPayPeriod(result);
  }

  Future<void> _openEditModal(
    BuildContext context,
    PayPeriodProvider provider,
    PayPeriodModel period,
  ) async {
    final result = await showAppSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => PayPeriodFormModal(
        companies: provider.filterCompanies,
        statusOptions: provider.statusOptions,
        defaultCompanyId: provider.selectedCompanyId,
        initial: period,
      ),
    );

    if (result == null || !context.mounted) return;
    await provider.updatePayPeriod(period.id, result);
  }

  Future<void> _openGenerateModal(
    BuildContext context,
    PayPeriodProvider provider,
  ) async {
    final result = await showAppSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => PayPeriodGenerateModal(
        companies: provider.filterCompanies,
        companyId: provider.selectedCompanyId,
      ),
    );

    if (result == null || !context.mounted) return;
    await provider.generatePeriods(
      startDate: result['start_date'] as String,
      count: result['periods_count'] as int,
    );
  }

  Future<void> _openBulkStatusModal(
    BuildContext context,
    PayPeriodProvider provider,
  ) async {
    if (!provider.hasSelection) return;
    final status = await showAppSheet<String>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => PayPeriodBulkStatusModal(
        periods: provider.selectedPeriods,
        statusOptions: provider.statusOptions,
      ),
    );

    if (status == null || !context.mounted) return;
    await provider.bulkUpdateStatus(status);
  }

  void _confirmDelete(
    BuildContext context,
    PayPeriodProvider provider,
    PayPeriodModel period,
  ) {
    var busy = false;
    showAppDialog(
      context: context,
      builder: (dialogContext) => DeleteDialog(
        title: 'Delete Pay Period',
        subtitle:
            'Are you sure you want to delete this pay period? Payroll runs '
            'can no longer be created for it.',
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 2,
          children: [
            Text(
              period.periodName,
              style: Theme.of(
                dialogContext,
              ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            Text(
              payPeriodRange(period.startDate, period.endDate),
              style: Theme.of(dialogContext).textTheme.labelLarge,
            ),
          ],
        ),
        isIrreversible: true,
        onDelete: () async {
          if (busy) return;
          busy = true;
          await provider.deletePayPeriod(period.id);
          if (!dialogContext.mounted) return;
          Navigator.pop(dialogContext);
        },
      ),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PayPeriodProvider>();
    final isSelecting = provider.isSelectionMode;

    return AppShell(
      currentRoute: AppRoutes.payPeriod,
      endDrawer: _buildFilters(),
      floatingActionButton: isSelecting
          ? _buildBulkActionBar(context, provider)
          : _buildFab(context, provider),
      child: Builder(
        builder: (context) {
          return RefreshIndicator(
            onRefresh: _refresh,
            child: InfiniteScroll(
              list: provider.list,
              child: CustomScrollView(
                key: const PageStorageKey('pay_period_list'),
                slivers: [
                  CustomSliverAppBar(
                    floating: true,
                    pinned: true,
                    title: isSelecting
                        ? '${provider.selectedCount} Selected'
                        : 'Pay Periods',
                    subtitle: isSelecting
                        ? null
                        : provider.selectedCompany?.name,
                    appBarBottomWidget: PreferredSize(
                      preferredSize: Size.fromHeight(
                        kToolbarHeight + 6 + (isSelecting ? 28 : 0),
                      ),
                      child: Column(
                        children: [
                          Padding(
                            padding: EdgeInsets.only(
                              left: 16,
                              right: 16,
                              bottom: isSelecting ? 4 : 8,
                              top: 6,
                            ),
                            child: CustomTextFormField(
                              controller: _searchController,
                              hint: 'Search by period name...',
                              prefixIcon: const Icon(Icons.search_rounded),
                              suffix: _searchController.text.isNotEmpty
                                  ? IconButton(
                                      tooltip: 'Clear',
                                      onPressed: _clearSearch,
                                      icon: const Icon(Icons.close_rounded),
                                    )
                                  : null,
                              suffixIcon: IconButton(
                                tooltip: 'Pay Period Filters',
                                onPressed: () =>
                                    Scaffold.of(context).openEndDrawer(),
                                icon: Badge(
                                  isLabelVisible:
                                      provider.activeFilterCount > 0,
                                  label: Text('${provider.activeFilterCount}'),
                                  child: const Icon(Icons.filter_alt_rounded),
                                ),
                              ),
                              onChanged: (v) => _onSearchChanged(v ?? ''),
                              maxLines: 1,
                            ),
                          ),
                          if (isSelecting)
                            SelectionModeBar(
                              selectedCount: provider.selectedCount,
                              selectableCount: provider.selectableIds.length,
                              onToggleSelectAll: provider.toggleSelectAll,
                              onCancel: provider.exitSelectionMode,
                            ),
                        ],
                      ),
                    ),
                    actions: isSelecting
                        ? const []
                        : [
                            if (provider.canBulkUpdate &&
                                provider.selectedCompany != null)
                              PopupMenuButton(
                                tooltip: 'More',
                                style: IconButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                ),
                                itemBuilder: (context) => [
                                  PopupMenuItem(
                                    onTap: provider.startBulkSelection,
                                    child: const Text('Bulk Status Update'),
                                  ),
                                ],
                              ),
                          ],
                  ),

                  if (provider.permissionStatus == DataUiStatus.initial ||
                      provider.permissionStatus == DataUiStatus.loading) ...[
                    const SliverFillRemaining(
                      child: GenericSkeletonLoader(
                        itemCount: 7,
                        itemHeight: 110,
                      ),
                    ),
                  ] else if (!provider.hasViewPermission) ...[
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: NoPermissionDialog(
                        requiredPermission: PermissionCheckRequest(
                          PermissionFeature.payPeriod,
                          PermissionAction.view,
                        ),
                      ),
                    ),
                  ] else if (provider.utilsStatus == DataUiStatus.loading ||
                      provider.listStatus == DataUiStatus.loading) ...[
                    const SliverFillRemaining(
                      child: GenericSkeletonLoader(
                        itemCount: 7,
                        itemHeight: 110,
                      ),
                    ),
                  ] else if (provider.utilsStatus == DataUiStatus.error) ...[
                    _messageView(
                      provider.utilsError ?? 'Failed to load filter data',
                    ),
                  ] else if (provider.selectedCompany == null &&
                      provider.utilsStatus == DataUiStatus.loaded) ...[
                    _noCompanySelectedView(),
                  ] else if (provider.listStatus == DataUiStatus.error) ...[
                    _messageView(
                      provider.listError ?? 'Failed to load pay periods',
                    ),
                  ] else if (provider.listStatus == DataUiStatus.empty) ...[
                    _noItemsView(provider),
                  ] else if (provider.listStatus == DataUiStatus.initial) ...[
                    const SliverToBoxAdapter(child: SizedBox.shrink()),
                  ] else ...[
                    _buildListView(provider),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildBulkActionBar(BuildContext context, PayPeriodProvider provider) {
    return BulkActionBar(
      actions: [
        ElevatedButton.icon(
          onPressed: provider.hasSelection
              ? () => _openBulkStatusModal(context, provider)
              : null,
          icon: const Icon(Icons.published_with_changes_rounded),
          label: const Text('Update Status'),
        ),
      ],
    );
  }

  Widget? _buildFab(BuildContext context, PayPeriodProvider provider) {
    if (!provider.hasViewPermission) return null;
    if (provider.listStatus == DataUiStatus.loading) return null;

    final canCreate =
        provider.hasCreatePermission && provider.selectedCompany != null;
    final canShowModelHistory = provider.hasAuditViewModelPermission;

    final actions = [
      if (canShowModelHistory)
        (
          icon: Icons.history_rounded,
          color: AppTheme.secondaryColor,
          tooltip: 'View Pay Period History',
          onPressed: () => _openModelHistoryModal(context),
        ),
      if (canCreate)
        (
          icon: Icons.edit_calendar_outlined,
          color: Colors.teal,
          tooltip: 'Generate Pay Periods',
          onPressed: () => _openGenerateModal(context, provider),
        ),
      if (canCreate)
        (
          icon: Icons.add_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Create Pay Period',
          onPressed: () => _openCreateModal(context, provider),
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

  Widget _buildListView(PayPeriodProvider provider) {
    final periods = provider.payPeriods;
    final isSelecting = provider.isSelectionMode;
    return SliverMainAxisGroup(
      slivers: [
        SliverList.builder(
          itemCount: periods.length,
          itemBuilder: (context, index) {
            final period = periods[index];
            return SelectableListItem(
              isSelectionMode: isSelecting,
              onRangeSelect: () => provider.selectRangeTo(
                periods,
                period,
                idOf: (e) => e.id,
                select: provider.toggleItemSelection,
              ),
              isSelected: provider.isSelected(period.id),
              onTap: () => _openPeriodPage(period),
              onLongPress: () => provider.startSelectionMode(period),
              onToggleSelected: () => provider.toggleItemSelection(period),
              child: PayPeriodListCard(
                period: period,
                hasUpdatePermission: provider.hasUpdatePermission,
                hasDeletePermission: provider.hasDeletePermission,
                hasAuditViewPermission: provider.hasAuditViewPermission,
                // The card's own menu competes with the selection gestures.
                onView: isSelecting
                    ? null
                    : () => _openQuickView(context, provider, period),
                onEdit: isSelecting
                    ? null
                    : () => _openEditModal(context, provider, period),
                onDelete: isSelecting
                    ? null
                    : () => _confirmDelete(context, provider, period),
                onViewHistory: isSelecting
                    ? null
                    : () => _openHistoryByIdModal(context, period),
              ),
            );
          },
        ),
        PagedListFooter(list: provider.list),
      ],
    );
  }

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double filterWidth = constraints.maxWidth > 600
            ? 300
            : constraints.maxWidth;
        return Consumer<PayPeriodProvider>(
          builder: (context, provider, _) {
            return FeatureFilterDrawer(
              width: filterWidth,
              maxHeight: constraints.maxHeight,
              utilsStatus: provider.utilsStatus,
              utilsError: provider.utilsError,
              skeletonItemCount: 2,
              onReset: () {
                _searchDebounce?.cancel();
                provider.resetFilters();
                setState(() {
                  _filterCompanySearchController.clear();
                  _filterStatusSearchController.clear();
                  _searchController.clear();
                });
              },
              children: [
                CompanyFilterDropdown<PayPeriodCompany>(
                  isDense: true,
                  width: filterWidth,
                  items: provider.filterCompanies,
                  displayText: (c) => c.name,
                  idOf: (c) => c.id,
                  selectedId: provider.selectedCompanyId,
                  searchController: _filterCompanySearchController,
                  filterLocally: true,
                  onChanged: (id) {
                    provider.selectCompany(id as int?);
                    _filterCompanySearchController.clear();
                  },
                ),

                EntityFilterDropdown<PayPeriodStatusOption>(
                  isDense: true,
                  width: filterWidth,
                  label: 'Status',
                  icon: Icons.flag_outlined,
                  defaultValue: 'All Statuses',
                  items: provider.statusOptions,
                  displayText: (s) => s.label,
                  idOf: (s) => s.value,
                  selectedId: provider.selectedStatus,
                  searchController: _filterStatusSearchController,
                  filterLocally: true,
                  onChanged: (value) {
                    provider.selectStatus(value as String?);
                    _filterStatusSearchController.clear();
                  },
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _messageView(String message) {
    return SliverFillRemaining(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(message, textAlign: TextAlign.center),
        ),
      ),
    );
  }

  Widget _noItemsView(PayPeriodProvider provider) {
    final isFiltered = provider.hasActiveFilters;
    final canCreate =
        provider.hasCreatePermission && provider.selectedCompany != null;

    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                isFiltered
                    ? Icons.search_off_rounded
                    : Icons.event_note_outlined,
                size: 60,
              ),
              const SizedBox(height: 12),
              Text(
                isFiltered ? 'No Results Found' : 'No Pay Periods Found',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                isFiltered
                    ? 'Try adjusting your search or filters.'
                    : 'No pay periods found. Create the first one, or '
                          'generate a whole year at once.',
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              if (!isFiltered && canCreate) ...[
                const SizedBox(height: 16),
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    ElevatedButton.icon(
                      onPressed: () => _openCreateModal(context, provider),
                      icon: const Icon(Icons.add),
                      label: const Text('Create Pay Period'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _openGenerateModal(context, provider),
                      icon: const Icon(Icons.edit_calendar_outlined),
                      label: const Text('Generate Periods'),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _noCompanySelectedView() {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            'No Company Selected.\nSelect a company from filters to load Pay Periods.',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}

// ── Pay Period List Card ──────────────────────────────────────────────────────

/// One pay period. It drops its own horizontal margin: the list wraps it in a
/// `SelectableListItem`, which pads the row, owns the tap (the period's page)
/// and puts the selection checkbox beside it. The menu holds the record's
/// actions, each only when its permission is held (Delete also only while the
/// server lets the period go), and is absent when none is — or while selecting.
class PayPeriodListCard extends StatelessWidget {
  final PayPeriodModel period;
  final bool hasUpdatePermission;
  final bool hasDeletePermission;
  final bool hasAuditViewPermission;
  final VoidCallback? onView;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onViewHistory;

  const PayPeriodListCard({
    super.key,
    required this.period,
    required this.hasUpdatePermission,
    required this.hasDeletePermission,
    required this.hasAuditViewPermission,
    this.onView,
    this.onEdit,
    this.onDelete,
    this.onViewHistory,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final canView = onView != null;
    final canEdit = hasUpdatePermission && onEdit != null;
    final canDelete =
        hasDeletePermission && period.canDelete && onDelete != null;
    final canViewHistory = hasAuditViewPermission && onViewHistory != null;
    final hasMenu = canView || canEdit || canDelete || canViewHistory;
    final chipFontSize = theme.textTheme.labelLarge?.fontSize;

    return Card(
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
                    padding: EdgeInsets.only(top: hasMenu ? 8 : 0, right: 8),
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
                                label: payPeriodDays(period.daysCount),
                                color: AppTheme.primaryColor,
                                fontSize: chipFontSize,
                              ),
                              SolidColorChip(
                                label: period.statusLabel,
                                color: payPeriodStatusColor(period.status),
                                fontSize: chipFontSize,
                              ),
                            ],
                          ),
                        ),
                        Text(
                          period.periodName,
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

                if (hasMenu) ...[
                  PopupMenuButton(
                    itemBuilder: (context) => [
                      if (canView)
                        PopupMenuItem(onTap: onView, child: const Text('View')),
                      if (canEdit)
                        PopupMenuItem(onTap: onEdit, child: const Text('Edit')),
                      if (canDelete)
                        PopupMenuItem(
                          onTap: onDelete,
                          child: const Text('Delete'),
                        ),
                      if (canViewHistory)
                        PopupMenuItem(
                          onTap: onViewHistory,
                          child: const Text('View History'),
                        ),
                    ],
                  ),
                ],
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
                    title: 'Period:',
                    value: payPeriodRange(period.startDate, period.endDate),
                    style: theme.textTheme.labelLarge,
                  ),
                  TitleValueText(
                    title: 'Payment:',
                    value: payPeriodDate(period.paymentDate),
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
