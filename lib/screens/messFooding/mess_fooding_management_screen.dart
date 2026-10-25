import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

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
import '../../widgets/general/pagination_navigation_widget.dart';
import '../../widgets/general/text_item_display_widgets.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import 'modals/mess_fooding_header_modals.dart';
import 'utils/mess_fooding_utils.dart';
import 'utils/mess_fooding_widgets.dart';

/// Mess Fooding Management (`mess-fooding-management`): the headers — one per
/// mess fooding and pay period — of a company, filtered by mess fooding, pay
/// period and status. A card opens the header's details page, where its
/// disbursements and collections are kept; the card's menu has the audit
/// history. Creating a header opens it.
class MessFoodingManagementScreen extends StatefulWidget {
  const MessFoodingManagementScreen({super.key});

  @override
  State<MessFoodingManagementScreen> createState() =>
      _MessFoodingManagementScreenState();
}

class _MessFoodingManagementScreenState
    extends State<MessFoodingManagementScreen> {
  final TextEditingController _jumpController = TextEditingController();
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
    _jumpController.dispose();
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
    showModalBottomSheet(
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
    showModalBottomSheet(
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
    final result = await showModalBottomSheet<Map<String, dynamic>>(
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

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MessFoodingHeaderProvider>();

    return AppShell(
      currentRoute: AppRoutes.messFoodingManagement,
      endDrawer: _buildFilters(),
      bottomNavBar: provider.headers.isNotEmpty
          ? PaginationNavigationWidget(
              currentPage: provider.currentPage ?? 1,
              totalPages: provider.totalPages ?? 1,
              pageSize: provider.pageSize,
              onPageSizeChanged: provider.changePageSize,
              canGoPrevious: provider.canGoPrevious,
              canGoNext: provider.canGoNext,
              onPrevious: provider.goToPreviousPage,
              onNext: provider.goToNextPage,
              onFirst: provider.goToFirstPage,
              onLast: provider.goToLastPage,
              jumpToPage: provider.jumpToPage,
              isLoading: provider.listStatus == DataUiStatus.loading,
              jumpController: _jumpController,
            )
          : null,
      floatingActionButton: _buildFab(context, provider),
      child: Builder(
        builder: (context) {
          return RefreshIndicator(
            onRefresh: _refresh,
            child: CustomScrollView(
              // A header opens a page of its own; this keeps the list where it
              // was when the user comes back.
              key: const PageStorageKey('mess_fooding_management_list'),
              slivers: [
                CustomSliverAppBar(
                  floating: true,
                  pinned: true,
                  title: 'Mess Fooding Management',
                  subtitle: provider.selectedCompany?.name,
                  appBarBottomWidget: PreferredSize(
                    preferredSize: const Size.fromHeight(kToolbarHeight + 6),
                    child: Padding(
                      padding: const EdgeInsets.only(
                        left: 16,
                        right: 16,
                        bottom: 8,
                        top: 6,
                      ),
                      child: CustomTextFormField(
                        controller: _searchController,
                        hint: 'Search company, location or period...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffix: _searchController.text.isNotEmpty
                            ? IconButton(
                                onPressed: _clearSearch,
                                icon: const Icon(Icons.close_rounded),
                              )
                            : null,
                        suffixIcon: IconButton(
                          tooltip: 'Mess Fooding Management Filters',
                          onPressed: () => Scaffold.of(context).openEndDrawer(),
                          icon: const Icon(Icons.filter_alt_rounded),
                        ),
                        onChanged: (v) => _onSearchChanged(v ?? ''),
                        maxLines: 1,
                      ),
                    ),
                  ),
                ),

                if (provider.permissionStatus == DataUiStatus.initial ||
                    provider.permissionStatus == DataUiStatus.loading) ...[
                  const SliverFillRemaining(
                    child: GenericSkeletonLoader(itemCount: 7, itemHeight: 110),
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
                    child: GenericSkeletonLoader(itemCount: 7, itemHeight: 110),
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
                    provider.listError ?? 'Failed to load mess fooding headers',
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
      distance: 112,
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
    return SliverPadding(
      padding: const EdgeInsets.only(bottom: 64),
      sliver: SliverList.builder(
        itemCount: headers.length,
        itemBuilder: (context, index) {
          final header = headers[index];
          return MessFoodingHeaderListCard(
            header: header,
            hasAuditViewPermission: provider.hasAuditViewPermission,
            onTap: () => _openDetails(header),
            onViewHistory: () => _openHistoryByIdModal(context, header),
          );
        },
      ),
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

/// One header: its location, pay period and status, and what payroll has
/// collected against it. The card opens the details page; the menu holds the
/// audit history (and is absent without that permission).
class MessFoodingHeaderListCard extends StatelessWidget {
  final MessFoodingHeaderModel header;
  final bool hasAuditViewPermission;
  final VoidCallback? onTap;
  final VoidCallback? onViewHistory;

  const MessFoodingHeaderListCard({
    super.key,
    required this.header,
    required this.hasAuditViewPermission,
    this.onTap,
    this.onViewHistory,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasMenu = hasAuditViewPermission && onViewHistory != null;
    final chipFontSize = theme.textTheme.labelLarge?.fontSize;

    return InkWell(
      onTap: onTap,
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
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
                child: _collectedSummary(context),
              ),
            ],
          ),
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
