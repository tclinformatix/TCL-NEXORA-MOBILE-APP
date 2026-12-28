import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../models/messFooding/mess_fooding_common_models.dart';
import '../../models/messFooding/mess_fooding_header_models.dart';
import '../../models/permission_models.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../providers/messFoodingProviders/mess_fooding_header_provider.dart';
import '../../routes/app_routes.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/filters/company_filter_dropdown.dart';
import '../../widgets/filters/entity_filter_dropdown.dart';
import '../../widgets/filters/feature_filter_drawer.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/infinite_scroll.dart';
import '../../widgets/general/selection_mode_widgets.dart';
import '../../widgets/general/show_toast_message.dart';
import '../../widgets/general/text_item_display_widgets.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import 'modals/mess_fooding_bulk_action_modals.dart';
import 'modals/mess_fooding_header_modals.dart';
import 'modals/mess_fooding_summary_export_modal.dart';
import 'utils/mess_fooding_utils.dart';
import 'utils/mess_fooding_widgets.dart';
import '../../routes/app_navigation.dart';

/// Mess Fooding Management (`mess-fooding-management`): the headers — one per
/// mess fooding and pay period — of a company, filtered by mess fooding, pay
/// period and status. A card opens the header's details page, where its
/// disbursements and collections are kept; the card's menu has the audit
/// history. Creating a header opens it. With a pay period filtered, the app
/// bar's Multi-Select (or a long press) ticks headers for a bulk submit or
/// finalize.
class MessFoodingManagementScreen extends StatefulWidget {
  const MessFoodingManagementScreen({super.key});

  @override
  State<MessFoodingManagementScreen> createState() =>
      _MessFoodingManagementScreenState();
}

class _MessFoodingManagementScreenState
    extends State<MessFoodingManagementScreen> {
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _filterCompanySearchController =
      TextEditingController();
  final TextEditingController _filterMessFoodingSearchController =
      TextEditingController();
  final TextEditingController _filterPayPeriodSearchController =
      TextEditingController();

  Timer? _searchDebounce;
  Timer? _messFoodingSearchDebounce;
  Timer? _payPeriodSearchDebounce;

  @override
  void initState() {
    super.initState();
    // SearchableDropdown's search box has no onChanged of its own, so the
    // server-side searches are driven by listening on the controllers.
    _filterMessFoodingSearchController.addListener(_onMessFoodingSearchChanged);
    _filterPayPeriodSearchController.addListener(_onPayPeriodSearchChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final provider = context.read<MessFoodingHeaderProvider>();
      provider.resetDataAndState();
      // Back navigation returning here brings the user's filters back; any
      // other visit starts fresh.
      final restored = AppNavigation.bindRestorable(
        context,
        provider,
        extra: () => {
          'picks': captureFilterPicks({
            'messFooding': _filterMessFoodingSearchController,
            'payPeriod': _filterPayPeriodSearchController,
          }),
        },
      );
      if (restored != null) {
        provider.restoreNavigationState(restored);
        _searchController.text = restored['search'] as String? ?? '';
        restoreFilterPicks(restored['picks'], {
          'messFooding': _filterMessFoodingSearchController,
          'payPeriod': _filterPayPeriodSearchController,
        });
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
    _filterMessFoodingSearchController
      ..removeListener(_onMessFoodingSearchChanged)
      ..dispose();
    _filterPayPeriodSearchController
      ..removeListener(_onPayPeriodSearchChanged)
      ..dispose();
    _searchDebounce?.cancel();
    _messFoodingSearchDebounce?.cancel();
    _payPeriodSearchDebounce?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    final provider = context.read<MessFoodingHeaderProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted) return;
    if (!provider.hasViewPermission) return;
    await provider.fetchUtils(force: true);
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<MessFoodingHeaderProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<MessFoodingHeaderProvider>().clearSearch();
  }

  void _onMessFoodingSearchChanged() {
    _messFoodingSearchDebounce?.cancel();
    _messFoodingSearchDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context.read<MessFoodingHeaderProvider>().searchFilterMessFoodings(
        _filterMessFoodingSearchController.text,
      );
    });
  }

  void _onPayPeriodSearchChanged() {
    _payPeriodSearchDebounce?.cancel();
    _payPeriodSearchDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context.read<MessFoodingHeaderProvider>().searchFilterPayPeriods(
        _filterPayPeriodSearchController.text,
      );
    });
  }

  // ── Sheets and navigation ─────────────────────────────────────────────────

  void _openDetails(MessFoodingHeaderModel header) {
    AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.messFoodingManagementDetails,
      arguments: header.id,
    );
  }

  void _openModelHistoryModal(BuildContext context) {
    showAppSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => const AuditHistoryModal(
        baseEndpoint: ApiEndpoints.messFoodingHeaderModelHistory,
        fallbackModelName: 'Mess Fooding Header',
        backend: BackendSource.hrm,
      ),
    );
  }

  void _openHistoryByIdModal(
    BuildContext context,
    MessFoodingHeaderModel header,
  ) {
    showAppSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<MessFoodingHeaderProvider>(
        builder: (context, provider, _) {
          return AuditHistoryByIdModal(
            fetchAuditHistory: () =>
                provider.fetchHistoryById(header.id, force: true),
            title: 'Mess Fooding Header History',
            moduleHeaderWidget: Text(
              '${header.locationName} — ${header.payPeriodName}',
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
    MessFoodingHeaderProvider provider,
  ) async {
    final company = provider.selectedCompany;
    if (company == null) return;
    final result = await showAppSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => MessFoodingHeaderFormModal(company: company),
    );

    if (result == null || !context.mounted) return;
    final created = await provider.createHeader(result);
    if (created == null || !mounted) return;
    // The next step is entering its disbursements and collections.
    AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.messFoodingManagementDetails,
      arguments: created.id,
    );
  }

  // ── Pay period summary ────────────────────────────────────────────────────

  Future<void> _openSummaryExport(MessFoodingHeaderProvider provider) async {
    final companyId = provider.selectedCompanyId;
    final payPeriodId = provider.selectedPayPeriodId;
    if (companyId == null || payPeriodId == null) return;
    final name = [
      for (final period in provider.filterPayPeriods)
        if (period.id == payPeriodId) period.periodName,
      for (final header in provider.headers) header.payPeriodName,
    ].firstOrNull;
    await showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => MessFoodingSummaryExportModal(
        payPeriodName: name ?? '—',
        loadHeaders: () => provider.fetchPeriodHeaders(companyId, payPeriodId),
        onExport: (headerIds) => provider.exportSummaryPdf(
          companyId: companyId,
          payPeriodId: payPeriodId,
          headerIds: headerIds,
        ),
      ),
    );
  }

  // ── Bulk submit / finalize ────────────────────────────────────────────────

  /// Confirm, then report per header. The headers are captured when the sheet
  /// opens: acting clears the selection and reloads the list under it.
  Future<void> _confirmBulkAction(
    MessFoodingBulkAction action,
    MessFoodingHeaderProvider provider,
  ) async {
    final headers = action == MessFoodingBulkAction.submit
        ? provider.submitRows
        : provider.finalizeRows;
    if (headers.isEmpty) {
      CustomToast.showToast(
        'Select at least one header to ${action.verb}',
        type: ToastType.warning,
      );
      return;
    }
    final confirmed = await showAppSheet<bool>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => MessFoodingBulkActionConfirmationModal(
        action: action,
        headers: headers,
      ),
    );
    if (confirmed != true || !mounted) return;

    final result = await provider.performBulkAction(
      action: action,
      headers: headers,
    );
    if (result == null || !mounted) return;
    await showAppDialog<void>(
      context: context,
      builder: (_) =>
          MessFoodingBulkActionResultsDialog(action: action, result: result),
    );
  }

  Widget _buildBulkActionBar(MessFoodingHeaderProvider provider) {
    final busy = provider.isBulkRunning;
    final submitCount = provider.submitRows.length;
    final finalizeCount = provider.finalizeRows.length;
    return BulkActionBar(
      actions: [
        if (provider.hasSubmitPermission)
          ElevatedButton.icon(
            onPressed: submitCount > 0 && !busy
                ? () =>
                      _confirmBulkAction(MessFoodingBulkAction.submit, provider)
                : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryColor,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.upload_rounded),
            label: Text('Submit ($submitCount)'),
          ),
        if (provider.hasFinalizePermission)
          ElevatedButton.icon(
            onPressed: finalizeCount > 0 && !busy
                ? () => _confirmBulkAction(
                    MessFoodingBulkAction.finalize,
                    provider,
                  )
                : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green.shade700,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.verified_rounded),
            label: Text('Finalize ($finalizeCount)'),
          ),
      ],
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MessFoodingHeaderProvider>();
    final isSelecting = provider.isSelectionMode;

    return AppShell(
      currentRoute: AppRoutes.messFoodingManagement,
      endDrawer: _buildFilters(),
      floatingActionButton: isSelecting
          ? _buildBulkActionBar(provider)
          : _buildFab(context, provider),
      child: Builder(
        builder: (context) {
          return RefreshIndicator(
            onRefresh: _refresh,
            child: InfiniteScroll(
              list: provider.list,
              child: CustomScrollView(
                // A header opens a page of its own; this keeps the list where it
                // was when the user comes back.
                key: const PageStorageKey('mess_fooding_management_list'),
                slivers: [
                  CustomSliverAppBar(
                    floating: true,
                    pinned: true,
                    title: isSelecting
                        ? '${provider.selectedCount} Selected'
                        : 'Mess Fooding Management',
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
                              hint: 'Search company, location or period...',
                              prefixIcon: const Icon(Icons.search_rounded),
                              suffix: _searchController.text.isNotEmpty
                                  ? IconButton(
                                      tooltip: 'Clear',
                                      onPressed: _clearSearch,
                                      icon: const Icon(Icons.close_rounded),
                                    )
                                  : null,
                              suffixIcon: IconButton(
                                tooltip: 'Mess Fooding Management Filters',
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
                    actions:
                        isSelecting ||
                            !(provider.hasBulkActionPermission ||
                                provider.canExportSummary)
                        ? const []
                        : [
                            PopupMenuButton<void>(
                              tooltip: 'More',
                              itemBuilder: (context) => [
                                if (provider.hasBulkActionPermission)
                                  PopupMenuItem(
                                    onTap: provider.startMultiSelect,
                                    child: const ListTile(
                                      leading: Icon(Icons.checklist_rounded),
                                      title: Text('Multi-Select'),
                                      contentPadding: EdgeInsets.zero,
                                    ),
                                  ),
                                if (provider.canExportSummary)
                                  PopupMenuItem(
                                    onTap: () => _openSummaryExport(provider),
                                    child: const ListTile(
                                      leading: Icon(
                                        Icons.picture_as_pdf_outlined,
                                      ),
                                      title: Text('Export Summary PDF'),
                                      contentPadding: EdgeInsets.zero,
                                    ),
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
                          PermissionFeature.messFoodingManagement,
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
                      provider.listError ??
                          'Failed to load mess fooding headers',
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

  Widget? _buildFab(BuildContext context, MessFoodingHeaderProvider provider) {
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
          tooltip: 'View Mess Fooding Header History',
          onPressed: () => _openModelHistoryModal(context),
        ),
      if (canCreate)
        (
          icon: Icons.add_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Create Mess Fooding Header',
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

  Widget _buildListView(MessFoodingHeaderProvider provider) {
    final headers = provider.headers;
    return SliverMainAxisGroup(
      slivers: [
        SliverList.builder(
          itemCount: headers.length,
          itemBuilder: (context, index) {
            final header = headers[index];
            return SelectableListItem(
              isSelectionMode: provider.isSelectionMode,
              onRangeSelect: () => provider.selectRangeTo(
                headers,
                header,
                idOf: (e) => e.id,
                isSelectable: provider.isItemSelectable,
                select: provider.toggleItemSelection,
              ),
              isSelected: provider.isSelected(header.id),
              isSelectable: provider.isItemSelectable(header),
              onTap: () => _openDetails(header),
              onLongPress: () => provider.startSelectionMode(header),
              onToggleSelected: () => provider.toggleItemSelection(header),
              child: MessFoodingHeaderListCard(
                header: header,
                hasAuditViewPermission:
                    provider.hasAuditViewPermission &&
                    !provider.isSelectionMode,
                onViewHistory: () => _openHistoryByIdModal(context, header),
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
        return Consumer<MessFoodingHeaderProvider>(
          builder: (context, provider, _) {
            return FeatureFilterDrawer(
              width: filterWidth,
              maxHeight: constraints.maxHeight,
              utilsStatus: provider.utilsStatus,
              utilsError: provider.utilsError,
              skeletonItemCount: 4,
              onReset: () {
                _searchDebounce?.cancel();
                provider.resetFilters();
                setState(() {
                  _filterCompanySearchController.clear();
                  _filterMessFoodingSearchController.clear();
                  _filterPayPeriodSearchController.clear();
                  _searchController.clear();
                });
              },
              children: [
                CompanyFilterDropdown<MessFoodingCompanyModel>(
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
                    _filterMessFoodingSearchController.clear();
                    _filterPayPeriodSearchController.clear();
                  },
                ),

                EntityFilterDropdown<MessFoodingOption>(
                  isDense: true,
                  width: filterWidth,
                  label: 'Mess Fooding',
                  icon: Icons.restaurant_rounded,
                  defaultValue: 'All Mess Foodings',
                  items: provider.filterMessFoodings,
                  displayText: (m) => m.label,
                  idOf: (m) => m.id,
                  selectedId: provider.selectedMessFoodingId,
                  searchController: _filterMessFoodingSearchController,
                  hasMore: provider.filterMessFoodingsHasMore,
                  isLoadingMore: provider.filterMessFoodingsLoadingMore,
                  onLoadMore: provider.loadMoreFilterMessFoodings,
                  onChanged: (id) {
                    provider.selectMessFooding(id as int?);
                    _filterMessFoodingSearchController.clear();
                  },
                ),

                EntityFilterDropdown<MessFoodingPayPeriodModel>(
                  isDense: true,
                  width: filterWidth,
                  label: 'Pay Period',
                  icon: Icons.calendar_month_outlined,
                  defaultValue: 'All Pay Periods',
                  items: provider.filterPayPeriods,
                  displayText: (p) => p.periodName,
                  idOf: (p) => p.id,
                  selectedId: provider.selectedPayPeriodId,
                  searchController: _filterPayPeriodSearchController,
                  hasMore: provider.filterPayPeriodsHasMore,
                  isLoadingMore: provider.filterPayPeriodsLoadingMore,
                  onLoadMore: provider.loadMoreFilterPayPeriods,
                  onChanged: (id) {
                    provider.selectPayPeriod(id as int?);
                    _filterPayPeriodSearchController.clear();
                  },
                ),

                EntityFilterDropdown<MessFoodingStatusOption>(
                  isDense: true,
                  width: filterWidth,
                  label: 'Status',
                  icon: Icons.rule_rounded,
                  defaultValue: 'All Statuses',
                  items: provider.statusOptions,
                  displayText: (s) => s.label,
                  idOf: (s) => s.value,
                  selectedId: provider.selectedStatus,
                  onChanged: (value) => provider.selectStatus(value as String?),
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

  Widget _noItemsView(MessFoodingHeaderProvider provider) {
    final isFiltered = provider.hasActiveFilters;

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
                    : Icons.receipt_long_rounded,
                size: 60,
              ),
              const SizedBox(height: 12),
              Text(
                isFiltered
                    ? 'No Results Found'
                    : 'No Mess Fooding Headers Found',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                isFiltered
                    ? 'Try adjusting your search or filters.'
                    : 'No mess fooding headers found. Create the first one.',
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              if (!isFiltered &&
                  provider.hasCreatePermission &&
                  provider.selectedCompany != null) ...[
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => _openCreateModal(context, provider),
                  icon: const Icon(Icons.add),
                  label: const Text('Create Header'),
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
            'No Company Selected.\nSelect a company from filters to load Mess Fooding Headers.',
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

// ── Mess Fooding Header List Card ─────────────────────────────────────────────

/// One header: its location, pay period and status, its money (disbursed, due
/// from payroll, net) and what payroll has collected against it. The list wraps
/// it in a `SelectableListItem`, which owns the tap, the long press and the side
/// padding; the menu holds the audit history (and is absent without that
/// permission).
class MessFoodingHeaderListCard extends StatelessWidget {
  final MessFoodingHeaderModel header;
  final bool hasAuditViewPermission;
  final VoidCallback? onViewHistory;

  const MessFoodingHeaderListCard({
    super.key,
    required this.header,
    required this.hasAuditViewPermission,
    this.onViewHistory,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasMenu = hasAuditViewPermission && onViewHistory != null;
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
                              Text(
                                header.payPeriodName,
                                style: theme.textTheme.labelLarge,
                              ),
                              MessFoodingStatusChip(
                                status: header.status,
                                fontSize: chipFontSize,
                              ),
                            ],
                          ),
                        ),
                        Text(
                          header.locationName,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          header.companyName,
                          style: theme.textTheme.labelLarge,
                          maxLines: 1,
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
                        onTap: onViewHistory,
                        child: const Text('View History'),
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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Wrap(
                    spacing: 24,
                    runSpacing: 2,
                    children: [
                      TitleValueText(
                        title: 'Disbursed:',
                        value: formatMessFoodingAmount(header.totalDisbursed),
                        style: theme.textTheme.labelLarge,
                      ),
                      TitleValueText(
                        title: 'Payroll Due:',
                        value: formatMessFoodingAmount(header.totalCollectable),
                        style: theme.textTheme.labelLarge,
                      ),
                      TitleValueText(
                        title: 'Net Balance:',
                        value: formatMessFoodingAmount(header.netBalance),
                        style: theme.textTheme.labelLarge,
                      ),
                    ],
                  ),
                  _collectedSummary(context),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _collectedSummary(BuildContext context) {
    final theme = Theme.of(context);
    final collections = header.payrollCollections;
    if (collections.isEmpty) {
      return Text(
        'Not collected by payroll yet',
        style: theme.textTheme.labelLarge,
      );
    }

    final unposted = header.unpostedVouchers;
    return Wrap(
      spacing: 24,
      runSpacing: 2,
      children: [
        TitleValueText(
          title: 'Collected by Payroll:',
          value: formatMessFoodingAmount(header.collectedByPayroll),
          style: theme.textTheme.labelLarge,
        ),
        Text(
          unposted > 0
              ? '$unposted of ${collections.length} voucher(s) not posted'
              : '${collections.length} voucher(s) posted',
          style: theme.textTheme.labelLarge?.copyWith(
            color: unposted > 0 ? Colors.orange : Colors.green,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}
