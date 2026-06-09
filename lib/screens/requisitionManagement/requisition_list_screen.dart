import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:nexora/models/permission_models.dart';
import 'package:nexora/models/requisitionManagement/requisition_list_models.dart';
import 'package:nexora/providers/requisitionManagementProviders/requisition_list_provider.dart';
import 'package:nexora/screens/app_shell.dart';
import 'package:nexora/utils/color_resolver.dart';
import 'package:nexora/widgets/filters/search_filter_dropdown.dart';
import 'package:nexora/widgets/general/text_item_display_widgets.dart';
import 'package:provider/provider.dart';

import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/color_utils.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/outlined_cards.dart';
import '../../widgets/dialogs/confirmation_dialogs.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/pagination_navigation_widget.dart';
import '../../widgets/general/show_toast_message.dart';
import '../../widgets/loaders/skeleton/filters_list_skeleton_loader.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';

String _formatDate(String? dateStr) {
  if (dateStr == null || dateStr.isEmpty) return 'N/A';
  final dt = DateTime.tryParse(dateStr);
  if (dt == null) return 'N/A';
  return DateFormat('MMM dd, yyyy').format(dt.toLocal());
}

class RequisitionListScreen extends StatefulWidget {
  const RequisitionListScreen({super.key});

  @override
  State<RequisitionListScreen> createState() => _RequisitionListScreenState();
}

class _RequisitionListScreenState extends State<RequisitionListScreen> {
  final TextEditingController _jumpController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();

  final TextEditingController _filterProjectSearchController = TextEditingController();
  final TextEditingController _filterCreatedBySearchController = TextEditingController();
  final TextEditingController _filterDateFromController = TextEditingController();
  final TextEditingController _filterDateToController = TextEditingController();

  DateTime? _filterDateFrom;
  DateTime? _filterDateTo;

  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final provider = context.read<RequisitionListProvider>();
      await provider.checkActionPermissions(context: context, forceRefresh: true);
      if (!mounted) return;
      if (!provider.hasViewPermission) return;
      await provider.fetchUtils();
      if (!mounted) return;
      await provider.fetchRequisitions();
    });
  }

  @override
  void dispose() {
    _jumpController.dispose();
    _searchController.dispose();
    _filterProjectSearchController.dispose();
    _filterCreatedBySearchController.dispose();
    _filterDateFromController.dispose();
    _filterDateToController.dispose();
    _searchDebounce?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    final provider = context.read<RequisitionListProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted) return;
    if (!provider.hasViewPermission) return;
    await provider.fetchUtils();
    if (!mounted) return;
    await provider.fetchRequisitions();
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<RequisitionListProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<RequisitionListProvider>().clearSearch();
  }

  void _openModelHistoryModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<RequisitionListProvider>(
        builder: (context, provider, _) {
          return AuditHistoryModal(
            fetchHistory: () => provider.fetchModelHistory(),
            modelHistory: provider.modelHistory,
            status: provider.modelHistoryStatus,
            error: provider.modelHistoryError,
          );
        },
      ),
    );
  }

  Future<void> _openCreateModal(BuildContext context) async {
    final provider = context.read<RequisitionListProvider>();

    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => RequisitionFormModal(
        fetchUtils: provider.fetchUtilsForModal,
        fetchCostCenters: provider.fetchCostCentersForModal,
      ),
    );

    if (result == null || !context.mounted) return;
    await provider.createRequisition(result);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<RequisitionListProvider>();

    return AppShell(
      currentRoute: AppRoutes.requisitionList,
      endDrawer: _buildFilters(),
      bottomNavBar: provider.requisitions.isNotEmpty
          ? PaginationNavigationWidget(
              currentPage: provider.currentPage ?? 1,
              totalPages: provider.totalPages ?? 1,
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
      floatingActionButton: provider.listStatus == DataUiStatus.loading
          ? null
          : provider.requisitions.isNotEmpty && provider.listStatus == DataUiStatus.loaded
              ? provider.hasCreatePermission || provider.hasAuditViewModelPermission
                  ? ExpandableFab(
                      distance: 112,
                      children: [
                        if (provider.hasAuditViewModelPermission)
                          ActionButton(
                            onPressed: () => _openModelHistoryModal(context),
                            icon: Icons.history_rounded,
                            color: AppTheme.secondaryColor,
                            tooltip: 'View Requisition History',
                          ),
                        if (provider.hasCreatePermission)
                          ActionButton(
                            onPressed: () => _openCreateModal(context),
                            icon: Icons.add_rounded,
                            color: AppTheme.primaryColor,
                            tooltip: 'Create Requisition',
                          ),
                      ],
                    )
                  : null
              : provider.hasCreatePermission
                  ? FloatingActionButton(
                      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
                      onPressed: () => _openCreateModal(context),
                      tooltip: 'Create Requisition',
                      child: const Icon(Icons.add_rounded),
                    )
                  : null,
      child: Builder(
        builder: (context) {
          return RefreshIndicator(
            onRefresh: _refresh,
            child: CustomScrollView(
              slivers: [
                CustomSliverAppBar(
                  floating: true,
                  pinned: true,
                  title: 'Requisitions',
                  subtitle: provider.selectedCompany?.companyName,
                  appBarBottomWidget: PreferredSize(
                    preferredSize: const Size.fromHeight(kToolbarHeight + 6),
                    child: Padding(
                      padding: const EdgeInsets.only(left: 16, right: 16, bottom: 8, top: 6),
                      child: CustomTextFormField(
                        controller: _searchController,
                        hint: 'Search requisitions...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffix: _searchController.text.isNotEmpty
                            ? IconButton(
                                onPressed: _clearSearch,
                                icon: const Icon(Icons.close_rounded),
                              )
                            : null,
                        onChanged: (v) => _onSearchChanged(v ?? ''),
                        maxLines: 1,
                      ),
                    ),
                  ),
                  actions: [
                    if (provider.statistics != null)...[
                      IconButton(
                        tooltip: 'View Analytics',
                        onPressed: () {
                          showModalBottomSheet(
                            context: context,
                            useSafeArea: true,
                            // isScrollControlled: true,
                            requestFocus: false,
                            builder: (context) => RequisitionAnalyticsModal(statistics: provider.statistics!,),
                          );
                        },
                        icon: const Icon(Icons.bar_chart_rounded),
                      ),
                    ],

                    IconButton(
                      tooltip: 'Requisition Filters',
                      onPressed: () => Scaffold.of(context).openEndDrawer(),
                      icon: const Icon(Icons.filter_alt_rounded),
                    ),
                  ],
                ),

                if (!provider.hasViewPermission) ...[
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: NoPermissionDialog(
                      requiredPermission: PermissionCheckRequest(
                        PermissionFeature.requisitionList,
                        PermissionAction.view,
                      ),
                    ),
                  ),
                ] else if (provider.utilsStatus == DataUiStatus.loading || provider.listStatus == DataUiStatus.loading) ...[
                  const SliverFillRemaining(child: GenericSkeletonLoader(itemCount: 7, itemHeight: 130)),
                ] else if (provider.listStatus == DataUiStatus.error) ...[
                  SliverFillRemaining(
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(provider.listError ?? 'Failed to load requisitions'),
                      ),
                    ),
                  ),
                ] else if (provider.listStatus == DataUiStatus.empty) ...[
                  _noItemsView(),
                ] else if (provider.listStatus == DataUiStatus.initial) ...[
                  const SliverToBoxAdapter(child: SizedBox.shrink()),
                ] else ...[
                  _buildListView(provider.requisitions, provider),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildListView(List<RequisitionListItemModel> items, RequisitionListProvider provider) {
    return SliverPadding(
      padding: const EdgeInsets.only(bottom: 64),
      sliver: SliverList.builder(
        itemCount: items.length,
        itemBuilder: (context, index) => _RequisitionListCard(
          item: items[index],
          fetchHistory: () => provider.fetchHistoryById(id: items[index].id, force: true),
          deleteItem: () => provider.deleteRequisition(items[index].id),
        ),
      ),
    );
  }

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        double filterWidth = constraints.maxWidth > 600 ? 300 : constraints.maxWidth;
        return Consumer<RequisitionListProvider>(
          builder: (context, provider, _) {
            final companyValues = provider.filterCompanies.map((e) => e.companyName).toList();
            final projectValues = provider.filterProjects
                .map((e) => '${e.projectName} (${e.projectCode})')
                .toList();
            final statusValues = provider.statusMap.values.toList();
            final priorityValues = provider.priorityMap.values.toList();
            final createdByValues = provider.filterEmployees
                .map((e) => '${e.employeeFullName} (${e.employeeId})')
                .toList();

            final selectedCompanyName = provider.selectedCompany?.companyName;
            final selectedProjectDisplay = provider.filterProjects
                .where((p) => p.projectCode == provider.selectedProjectCode)
                .map((p) => '${p.projectName} (${p.projectCode})')
                .firstOrNull;
            final selectedStatusDisplay = provider.statusMap.entries
                .where((e) => e.key == provider.selectedStatus)
                .map((e) => e.value)
                .firstOrNull;
            final selectedPriorityDisplay = provider.priorityMap.entries
                .where((e) => e.key == provider.selectedPriority)
                .map((e) => e.value)
                .firstOrNull;
            final selectedCreatedByDisplay = provider.filterEmployees
                .where((e) => e.employeeId == provider.selectedCreatedById)
                .map((e) => '${e.employeeFullName} (${e.employeeId})')
                .firstOrNull;

            return ConstrainedBox(
              constraints: BoxConstraints(maxHeight: constraints.maxHeight, maxWidth: filterWidth),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DrawerHeader(
                    padding: const EdgeInsetsGeometry.only(top: 30),
                    child: Column(
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              const Expanded(child: Text('Filters')),
                              IconButton(
                                onPressed: () => Scaffold.of(context).closeEndDrawer(),
                                icon: const Icon(Icons.close),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Column(
                        children: [
                          if (provider.utilsStatus == DataUiStatus.loading) ...[
                            const FiltersListSkeletonLoader(itemCount: 5),
                          ] else if (provider.utilsStatus == DataUiStatus.error) ...[
                            OutlinedErrorCard(
                              title: 'Filter Data Error',
                              message: provider.utilsError ?? 'Failed to load filter data',
                              isExpanded: true,
                            ),
                          ] else ...[
                            SearchFilterDropdown(
                              isDense: false,
                              label: 'Company',
                              icon: Icons.apartment_rounded,
                              width: filterWidth,
                              defaultValue: 'Select Company',
                              selectedValue: selectedCompanyName,
                              values: companyValues,
                              onChanged: (value) {
                                if (value == null) { provider.selectCompany(null); return; }
                                final match = provider.filterCompanies.where((c) => c.companyName == value).firstOrNull;
                                provider.selectCompany(match?.id);
                              },
                            ),

                            const SizedBox(height: 12),
                            SearchFilterDropdown(
                              isDense: false,
                              label: 'Project',
                              icon: Icons.work_outline_rounded,
                              width: filterWidth,
                              searchController: _filterProjectSearchController,
                              defaultValue: 'All Projects',
                              selectedValue: selectedProjectDisplay,
                              values: projectValues,
                              onChanged: (value) {
                                if (value == null) { provider.selectProject(null); return; }
                                final match = provider.filterProjects
                                    .where((p) => '${p.projectName} (${p.projectCode})' == value)
                                    .firstOrNull;
                                provider.selectProject(match?.projectCode);
                              },
                            ),

                            const SizedBox(height: 12),
                            SearchFilterDropdown(
                              isDense: false,
                              label: 'Status',
                              icon: Icons.flag_outlined,
                              width: filterWidth,
                              defaultValue: 'All Statuses',
                              selectedValue: selectedStatusDisplay,
                              values: statusValues,
                              onChanged: (value) {
                                if (value == null) { provider.selectStatus(null); return; }
                                final match = provider.statusMap.entries.where((e) => e.value == value).firstOrNull;
                                provider.selectStatus(match?.key);
                              },
                            ),

                            const SizedBox(height: 12),
                            SearchFilterDropdown(
                              isDense: false,
                              label: 'Priority',
                              icon: Icons.priority_high_rounded,
                              width: filterWidth,
                              defaultValue: 'All Priorities',
                              selectedValue: selectedPriorityDisplay,
                              values: priorityValues,
                              onChanged: (value) {
                                if (value == null) { provider.selectPriority(null); return; }
                                final match = provider.priorityMap.entries.where((e) => e.value == value).firstOrNull;
                                provider.selectPriority(match?.key);
                              },
                            ),

                            const SizedBox(height: 12),
                            SearchFilterDropdown(
                              isDense: false,
                              label: 'Created By',
                              icon: Icons.person_outline_rounded,
                              width: filterWidth,
                              searchController: _filterCreatedBySearchController,
                              defaultValue: 'All Creators',
                              selectedValue: selectedCreatedByDisplay,
                              values: createdByValues,
                              onChanged: (value) {
                                if (value == null) { provider.selectCreatedBy(null); return; }
                                final match = provider.filterEmployees
                                    .where((e) => '${e.employeeFullName} (${e.employeeId})' == value)
                                    .firstOrNull;
                                provider.selectCreatedBy(match?.employeeId);
                              },
                            ),

                            const SizedBox(height: 12),
                            CustomTextFormField(
                              controller: _filterDateFromController,
                              label: 'Date From',
                              hint: 'Select date',
                              isReadOnly: true,
                              suffixIcon: _filterDateFromController.text.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(Icons.close_rounded, size: 18),
                                      onPressed: () {
                                        setState(() {
                                          _filterDateFrom = null;
                                          _filterDateFromController.clear();
                                        });
                                        provider.selectDateFrom(null);
                                      },
                                    )
                                  : const Icon(Icons.calendar_today_outlined, size: 18),
                              onTap: () async {
                                final picked = await showDatePicker(
                                  context: context,
                                  initialDate: _filterDateFrom ?? DateTime.now(),
                                  firstDate: DateTime(2000),
                                  lastDate: DateTime(2100),
                                );
                                if (picked != null) {
                                  final formatted = DateFormat('yyyy-MM-dd').format(picked);
                                  setState(() {
                                    _filterDateFrom = picked;
                                    _filterDateFromController.text = formatted;
                                  });
                                  if (context.mounted) {
                                    provider.selectDateFrom(formatted);
                                  }
                                }
                              },
                            ),

                            const SizedBox(height: 12),
                            CustomTextFormField(
                              controller: _filterDateToController,
                              label: 'Date To',
                              hint: 'Select date',
                              isReadOnly: true,
                              suffixIcon: _filterDateToController.text.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(Icons.close_rounded, size: 18),
                                      onPressed: () {
                                        setState(() {
                                          _filterDateTo = null;
                                          _filterDateToController.clear();
                                        });
                                        provider.selectDateTo(null);
                                      },
                                    )
                                  : const Icon(Icons.calendar_today_outlined, size: 18),
                              onTap: () async {
                                final picked = await showDatePicker(
                                  context: context,
                                  initialDate: _filterDateTo ?? DateTime.now(),
                                  firstDate: DateTime(2000),
                                  lastDate: DateTime(2100),
                                );
                                if (picked != null) {
                                  final formatted = DateFormat('yyyy-MM-dd').format(picked);
                                  setState(() {
                                    _filterDateTo = picked;
                                    _filterDateToController.text = formatted;
                                  });
                                  if (context.mounted) {
                                    provider.selectDateTo(formatted);
                                  }
                                }
                              },
                            ),

                            const Divider(height: 40),

                            Align(
                              alignment: AlignmentDirectional.centerEnd,
                              child: ElevatedButton(
                                onPressed: () {
                                  provider.resetFilters();
                                  setState(() {
                                    _filterDateFrom = null;
                                    _filterDateTo = null;
                                    _filterProjectSearchController.clear();
                                    _filterCreatedBySearchController.clear();
                                    _filterDateFromController.clear();
                                    _filterDateToController.clear();
                                    _searchController.clear();
                                  });
                                },
                                child: const Text('Reset Filters'),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _noItemsView() {
    final provider = context.read<RequisitionListProvider>();
    final isFiltered = _searchController.text.isNotEmpty ||
        provider.selectedProjectCode != null ||
        provider.selectedStatus != null ||
        provider.selectedPriority != null ||
        provider.selectedCreatedById != null ||
        provider.dateFrom != null ||
        provider.dateTo != null;

    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(isFiltered ? Icons.search_off_rounded : Icons.receipt_long_outlined, size: 60),
              const SizedBox(height: 12),
              Text(
                isFiltered ? 'No Results Found' : 'No Requisitions Found',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                isFiltered
                    ? 'Try adjusting your search or filters.'
                    : 'No requisitions found. Create the first one.',
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              if (!isFiltered && provider.hasCreatePermission) ...[
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => _openCreateModal(context),
                  icon: const Icon(Icons.add),
                  label: const Text('Create Requisition'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ── Requisition Analytics Modal ───────────────────────────────────────────────

class RequisitionAnalyticsModal extends StatefulWidget {
  final RequisitionStatisticsModel statistics;
  const RequisitionAnalyticsModal({super.key, required this.statistics});

  @override
  State<RequisitionAnalyticsModal> createState() => _RequisitionAnalyticsModalState();
}

class _RequisitionAnalyticsModalState extends State<RequisitionAnalyticsModal> {
  final HeroController _heroController = HeroController();
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat.currency(decimalDigits: 3, symbol: "৳");

    return ClipPath(
      clipper: ShapeBorderClipper(shape: Theme.of(context).bottomSheetTheme.shape!),
      child: Navigator(
        key: _navigatorKey,
        observers: [_heroController],
        onGenerateRoute: (settings) => MaterialPageRoute(
          builder: (context) => Scaffold(
            appBar: AppBar(
              title: Text(
                'Requisition Analytics Summary',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
              ),
              actions: [
                IconButton(
                  onPressed: () => AppRoutes.navigatorKey.currentState?.pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            body: SafeArea(
              child: CustomScrollView(
                slivers: [
                  SliverList.list(
                    children: [
                      AnalyticsSummaryListCard(
                        heroTag: 'total-requisitions',
                        title: 'Total Requisitions',
                        value: widget.statistics.totalCount.toString(),
                        subtitle: 'All matching requisitions',
                        navigatorKey: _navigatorKey,
                        isInListView: true,
                        listSectionWidget: AnalyticsDetailListSection(
                          statistics: widget.statistics,
                          heroTag: 'total-requisitions',
                          numberFormat: fmt,
                        ),
                      ),
                      AnalyticsSummaryListCard(
                        heroTag: 'total-value',
                        title: 'Total Value',
                        value: fmt.format(widget.statistics.totalAmount),
                        subtitle: 'Cumulative requested funds',
                        navigatorKey: _navigatorKey,
                        isInListView: true,
                        listSectionWidget: AnalyticsDetailListSection(
                          statistics: widget.statistics,
                          heroTag: 'total-value',
                          numberFormat: fmt,
                        ),
                      ),
                      AnalyticsSummaryListCard(
                        heroTag: 'overdue-deliveries',
                        title: 'Overdue Deliveries',
                        value: widget.statistics.overdueStats.count.toString(),
                        subtitle: 'Requires attention',
                        navigatorKey: _navigatorKey,
                        isInListView: true,
                        listSectionWidget: AnalyticsDetailListSection(
                          statistics: widget.statistics,
                          heroTag: 'overdue-deliveries',
                          numberFormat: fmt,
                        ),
                      ),
                      AnalyticsSummaryListCard(
                        heroTag: 'priority-scale',
                        title: 'Priority Scale',
                        value: '${widget.statistics.priorityBreakdown.length} Tiers',
                        subtitle: 'Distribution of active requisitions',
                        navigatorKey: _navigatorKey,
                        isInListView: true,
                        listSectionWidget: AnalyticsDetailListSection(
                          statistics: widget.statistics,
                          heroTag: 'priority-scale',
                          numberFormat: fmt,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          settings: settings,
        ),
      ),
    );

  }
}

class AnalyticsSummaryListCard extends StatelessWidget {
  final String heroTag;
  final String title;
  final String value;
  final String subtitle;
  final GlobalKey<NavigatorState> navigatorKey;
  final bool isInListView;
  final Widget listSectionWidget;

  const AnalyticsSummaryListCard({super.key, required this.heroTag, required this.title, required this.value, required this.subtitle, required this.navigatorKey, required this.isInListView, required this.listSectionWidget});

  MaterialColor resolveColor(String key) {
    return switch (key) {
      'total-requisitions' => AppTheme.primaryColor.toMaterialColor,
      'total-value' => Colors.green,
      'overdue-deliveries' => AppTheme.dangerColor.toMaterialColor,
      'priority-scale' => Colors.orange,
      _ => Colors.grey
    };
  }

  IconData resolveAnalyticIcon(String key) {
    return switch (key) {
      'total-requisitions' => Icons.receipt_long_rounded,
      'total-value' => Icons.money,
      'overdue-deliveries' => Icons.access_alarm_rounded,
      'priority-scale' => Icons.priority_high_rounded,
      _ => Icons.receipt_long_rounded
    };
  }

  Widget headerLeading(IconData icon) {
    return AspectRatio(
      aspectRatio: 1,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: ShapeDecoration(
            color: resolveColor(heroTag).withAlpha(40),
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(12),
            )
        ),
        child: Icon(icon, color: resolveColor(heroTag),),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Hero(
      tag: heroTag,
      child: Card(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        margin: const EdgeInsets.only(left: 12, right: 12, bottom: 8),
        child: InkWell(
          customBorder: Theme.of(context).cardTheme.shape,
          onTap: !isInListView ? null : () {
            navigatorKey.currentState?.push(
              MaterialPageRoute(
                builder: (context) => AnalyticsDetailView(
                  detailCard: AnalyticsSummaryListCard(
                    heroTag: heroTag,
                    title: title,
                    value: value,
                    subtitle: subtitle,
                    navigatorKey: navigatorKey,
                    isInListView: false,
                    listSectionWidget: listSectionWidget,
                  ),
                )
              ),
            );
          },
          child: ClipPath(
            clipper: ShapeBorderClipper(shape: Theme.of(context).cardTheme.shape!),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                  border: Border(left: BorderSide(color: resolveColor(heroTag), width: 4))
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          spacing: 12,
                          children: [
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 60),
                              child: headerLeading(resolveAnalyticIcon(heroTag)),
                            ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    title,
                                    style: Theme.of(context).textTheme.bodySmall,
                                  ),
                                  Text(
                                    value,
                                    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                                  ),
                                  Text(
                                    subtitle,
                                    style: Theme.of(context).textTheme.labelLarge,
                                  ),
                                ],
                              ),
                            ),

                          ],
                        )
                      ),
                      if (isInListView)...[
                        const Icon(Icons.arrow_forward_ios_rounded),
                      ],

                    ],
                  ),

                  if (!isInListView)...[
                    const Divider(height: 16),

                    Expanded(child: listSectionWidget),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AnalyticsDetailView extends StatelessWidget {
  final Widget detailCard;

  const AnalyticsDetailView({super.key, required this.detailCard});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Requisition Analytics Summary',
          style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            onPressed: () => AppRoutes.navigatorKey.currentState?.pop(),
            icon: const Icon(Icons.close_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: detailCard,
      ),
    );
  }
}

class AnalyticsDetailListSection extends StatelessWidget {
  final String heroTag;
  final RequisitionStatisticsModel statistics;
  final NumberFormat numberFormat;

  const AnalyticsDetailListSection({super.key, required this.statistics, required this.heroTag, required this.numberFormat});


  Widget listHeader(BuildContext context, IconData icon, String title, String chipLabel, MaterialColor color) {
    return Row(
      spacing: 4,
      children: [
        Icon(icon, color: color),
        Expanded(
          child: Text(
              title,
              style: Theme.of(context).textTheme.bodySmall
          ),
        ),
        SolidColorChip(label: chipLabel, color: color)
      ],
    );
  }

  Widget getListSectionTitleRow(BuildContext context, String key) {
    return switch (key) {
      'total-requisitions' =>
          listHeader(context, Icons.rule_folder_outlined, 'Project Allocation',
              "${statistics.projectBreakdowns.length} Projects",
              AppTheme.primaryColor.toMaterialColor),
      'total-value' =>
          listHeader(context, Icons.money, 'Status Distribution',
              'Status Breakdown',
              Colors.green),
      'overdue-deliveries' =>
          listHeader(context, Icons.access_alarm_rounded, 'Overdue Project Breakdown',
              "${statistics.overdueStats.projectBreakdowns.length} Affected",
              AppTheme.dangerColor.toMaterialColor),
      'priority-scale' =>
          listHeader(context, Icons.priority_high_rounded, 'Priority Distribution',
              'Urgency Breakdown',
              Colors.orange),
      _ => listHeader(context, Icons.receipt_long_rounded, 'Project Allocation',
          "${statistics.projectBreakdowns.length} Projects",
          AppTheme.primaryColor.toMaterialColor),
    };
  }



  // Widget buildListItem(BuildContext context, String key) {
  //   return switch (key) {
  //     'total-requisitions' => AnalyticsDetailListItem(
  //       header: resolveListHeader(context, key),
  //       numberFormat: numberFormat,
  //       amount: statistics.totalCount,
  //       ratio: 1,
  //       color: AppTheme.primaryColor.toMaterialColor,
  //     ),
  //     _ => AnalyticsDetailListItem(),
  //   };
  // }

  Widget listHeaderForProjectBreakdown(BuildContext context, ProjectBreakdownModel projectBreakdown) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          projectBreakdown.projectName,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
        ),
        Text(
          projectBreakdown.projectCode,
          style: Theme.of(context).textTheme.labelLarge,
        )
      ],
    );
  }

  Widget listHeaderForStatusPriorityBreakdown(BuildContext context, String label, int count) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        spacing: 12,
        children: [
          SolidColorChip(
            label: label,
            labelStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
            color: heroTag == 'total-value'
                ? ColorResolver.requisitionStatusColor(label)
                : ColorResolver.requisitionPriorityColor(label)
          ),
          Text(
            "($count)",
            style: Theme.of(context).textTheme.labelLarge,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    int itemCount = 0;

    if (heroTag == 'total-requisitions') {
      itemCount = statistics.projectBreakdowns.length;
    } else if (heroTag == 'overdue-deliveries') {
      itemCount = statistics.overdueStats.projectBreakdowns.length;
    } else if (heroTag == 'priority-scale') {
      itemCount = statistics.priorityBreakdown.length;
    } else {
      itemCount = statistics.statusBreakdown.length;
    }

    return Column(
      children: [
        getListSectionTitleRow(context, heroTag),

        const SizedBox(height: 24),

        Expanded(
          child: ListView.separated(
            itemCount: itemCount,
            separatorBuilder: (context, index) => const Divider(height: 16),
            itemBuilder: (context, index) {
              return switch (heroTag) {
                'total-requisitions' => AnalyticsDetailListItem(
                  header: listHeaderForProjectBreakdown(context, statistics.projectBreakdowns[index]),
                  numberFormat: numberFormat,
                  amount: statistics.projectBreakdowns[index].totalAmount,
                  ratio: statistics.projectBreakdowns[index].totalAmount / statistics.totalAmount,
                  color: AppTheme.primaryColor.toMaterialColor,
                ),
                'overdue-deliveries' => AnalyticsDetailListItem(
                  header: listHeaderForProjectBreakdown(context, statistics.overdueStats.projectBreakdowns[index]),
                  numberFormat: numberFormat,
                  amount: statistics.overdueStats.projectBreakdowns[index].totalAmount,
                  ratio: statistics.overdueStats.projectBreakdowns[index].totalAmount / statistics.overdueStats.totalAmount,
                  color: AppTheme.dangerColor.toMaterialColor,
                ),
                'priority-scale' => AnalyticsDetailListItem(
                  header: listHeaderForStatusPriorityBreakdown(context, statistics.priorityBreakdown[index].label, statistics.priorityBreakdown[index].count),
                  numberFormat: numberFormat,
                  amount: statistics.priorityBreakdown[index].totalAmount,
                  ratio: statistics.priorityBreakdown[index].count / statistics.totalCount,
                  color: ColorResolver.requisitionPriorityColor(statistics.priorityBreakdown[index].label),
                ),
                _ => AnalyticsDetailListItem(
                  header: listHeaderForStatusPriorityBreakdown(context, statistics.statusBreakdown[index].label, statistics.statusBreakdown[index].count),
                  numberFormat: numberFormat,
                  amount: statistics.statusBreakdown[index].totalAmount,
                  ratio: statistics.statusBreakdown[index].count / statistics.totalCount,
                  color: ColorResolver.requisitionStatusColor(statistics.statusBreakdown[index].label),
                ),
              };
            },
          ),
        ),
      ],
    );
  }
}


class AnalyticsDetailListItem extends StatelessWidget {
  final Widget header;
  final NumberFormat numberFormat;
  final double amount;
  final double ratio;
  final Color color;

  const AnalyticsDetailListItem({super.key, required this.header, required this.numberFormat, required this.amount, required this.ratio, required this.color});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              Expanded(child: header),
              Text(
                numberFormat.format(amount),
                style: Theme.of(context).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold),
              ),
            ],
          ),
          Row(
            spacing: 12,
            children: [
              Expanded(
                child: LinearProgressIndicator(
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(16),
                  value: ratio,
                  backgroundColor: Colors.grey.withAlpha(120),
                  color: color,
                ),
              ),
              Text(
                '${(ratio * 100).toStringAsFixed(0)}%',
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ],
          ),
        ],
      ),
    );
  }
}


// ── Requisition List Card ─────────────────────────────────────────────────────

class _RequisitionListCard extends StatelessWidget {
  final RequisitionListItemModel item;
  final VoidCallback? fetchHistory;
  final VoidCallback? deleteItem;

  const _RequisitionListCard({
    required this.item,
    this.fetchHistory,
    this.deleteItem,
  });

  void _openHistoryModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<RequisitionListProvider>(
        builder: (context, provider, _) {
          return AuditHistoryByIdModal(
            fetchAuditHistory: fetchHistory!,
            title: 'Requisition History',
            moduleHeaderWidget: _historyHeader(context, provider.historyById?.moduleData),
            data: provider.historyById,
            status: provider.historyByIdStatus,
            error: provider.historyByIdError,
          );
        },
      ),
    );
  }

  Widget _historyHeader(BuildContext context, RequisitionHistoryByIdData? data) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        if (data?.requisitionNo != null)
          GenericChip(
            label: data!.requisitionNo!,
            color: Theme.of(context).brightness == Brightness.dark
                ? AppTheme.secondaryColor.toMaterialColor.shade700
                : AppTheme.secondaryColor,
          ),
        Text(
          data?.projectName ?? 'N/A',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.read<RequisitionListProvider>();
    final isDraft = item.requisitionStatus.toUpperCase() == 'DRAFT';
    final canDelete = provider.hasDeletePermission && isDraft && deleteItem != null;
    final canViewHistory = provider.hasAuditViewPermission && fetchHistory != null;
    final hasActions = canDelete || canViewHistory;

    return InkWell(
      onTap: () {

      },
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: ListTile(
          contentPadding: const EdgeInsets.fromLTRB(12, 0, 0, 0),
          title: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  spacing: 4,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          GenericChip(
                            label: item.requisitionNumber,
                            color: Theme.of(context).brightness == Brightness.dark
                                ? AppTheme.secondaryColor.toMaterialColor.shade700
                                : AppTheme.secondaryColor,
                          ),
                          SolidColorChip(
                            label: item.priorityDisplay,
                            color: ColorResolver.requisitionPriorityColor(item.priority),
                            fontSize: Theme.of(context).textTheme.labelLarge?.fontSize,
                          ),
                          SolidColorChip(
                            label: item.statusDisplay,
                            color: ColorResolver.requisitionStatusColor(item.requisitionStatus),
                            fontSize: Theme.of(context).textTheme.labelLarge?.fontSize,
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '${item.projectName} (${item.projectCode})',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),

              if (hasActions)
                PopupMenuButton(
                  itemBuilder: (context) => [
                    if (canDelete)
                      PopupMenuItem(
                        onTap: () {
                          showDialog(
                            context: context,
                            builder: (context) => DeleteDialog(
                              title: 'Delete Requisition',
                              subtitle: 'Are you sure you want to delete this requisition?',
                              content: Text(
                                item.requisitionNumber,
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                              ),
                              isIrreversible: true,
                              onDelete: () {
                                deleteItem!();
                                if (!context.mounted) return;
                                Navigator.pop(context);
                              },
                            ),
                          );
                        },
                        child: const Text('Delete'),
                      ),
                    if (canViewHistory)
                      PopupMenuItem(
                        onTap: () => _openHistoryModal(context),
                        child: const Text('View History'),
                      ),
                  ],
                ),
            ],
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Container(
              margin: const EdgeInsets.only(top: 4, right: 12),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: ShapeDecoration(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                color: Theme.of(context).colorScheme.surfaceContainerHighest.withAlpha(120),
              ),
              child: Wrap(
                spacing: 24,
                runSpacing: 4,
                children: [
                  TitleValueText(
                    title: 'Line Items:',
                    value: item.lineItemCount.toString(),
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  TitleValueText(
                    title: 'Creator:',
                    value: item.createdByName,
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  TitleValueText(
                    title: 'Total:',
                    value: double.tryParse(item.totalAmount)?.toStringAsFixed(2) ?? item.totalAmount,
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  TitleValueText(
                    title: 'Created:',
                    value: _formatDate(item.createdAt),
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  TitleValueText(
                    title: 'Required By:',
                    value: _formatDate(item.requiredByDate),
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Requisition Form Modal ────────────────────────────────────────────────────

class RequisitionFormModal extends StatefulWidget {
  final Future<RequisitionModalUtils> Function() fetchUtils;
  final Future<List<RequisitionCostCenterModel>> Function(String projectCode) fetchCostCenters;

  const RequisitionFormModal({
    super.key,
    required this.fetchUtils,
    required this.fetchCostCenters,
  });

  @override
  State<RequisitionFormModal> createState() => _RequisitionFormModalState();
}

class _RequisitionFormModalState extends State<RequisitionFormModal> {
  final _formKey = GlobalKey<FormState>();

  final _descriptionController = TextEditingController();
  final _remarksController = TextEditingController();
  final _requiredByDateController = TextEditingController();
  final _expectedDeliveryDateController = TextEditingController();

  final _projectSearchController = TextEditingController();
  final _costCenterSearchController = TextEditingController();
  final _fromStoreSearchController = TextEditingController();
  final _toStoreSearchController = TextEditingController();

  RequisitionModalUtils? _utils;
  bool _loadingUtils = false;
  String? _utilsError;

  List<RequisitionCostCenterModel> _costCenters = [];
  bool _loadingCostCenters = false;

  String? _selectedProjectCode;
  String? _selectedCostCenterId;
  String? _selectedFromStoreId;
  String? _selectedToStoreId;
  String? _selectedPriority;
  DateTime? _requiredByDate;
  DateTime? _expectedDeliveryDate;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadInitialData());
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    _remarksController.dispose();
    _requiredByDateController.dispose();
    _expectedDeliveryDateController.dispose();
    _projectSearchController.dispose();
    _costCenterSearchController.dispose();
    _fromStoreSearchController.dispose();
    _toStoreSearchController.dispose();
    super.dispose();
  }

  Future<void> _loadInitialData() async {
    if (!mounted) return;
    setState(() {
      _loadingUtils = true;
      _utilsError = null;
    });
    try {
      final utils = await widget.fetchUtils();
      if (!mounted) return;
      setState(() {
        _utils = utils;
        _loadingUtils = false;
      });
    }
    catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingUtils = false;
        _utilsError = 'Failed to load form data. Please try again.';
      });
    }
  }

  Future<void> _onProjectChanged(String? projectCode) async {
    if (projectCode == _selectedProjectCode) return;
    setState(() {
      _selectedProjectCode = projectCode;
      _selectedCostCenterId = null;
      _costCenters = [];
    });
    _costCenterSearchController.clear();

    if (projectCode == null) return;

    setState(() => _loadingCostCenters = true);
    try {
      final costCenters = await widget.fetchCostCenters(projectCode);
      if (!mounted) return;
      setState(() {
        _costCenters = costCenters;
        _loadingCostCenters = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingCostCenters = false);
    }
  }

  Map<String, dynamic> _buildPayload() {
    final payload = <String, dynamic>{
      'project': _selectedProjectCode,
      'from_store': _selectedFromStoreId,
      'to_store': _selectedToStoreId,
      'priority': _selectedPriority,
    };
    if (_selectedCostCenterId != null) payload['cost_center'] = _selectedCostCenterId;
    if (_descriptionController.text.trim().isNotEmpty) payload['description'] = _descriptionController.text.trim();
    if (_remarksController.text.trim().isNotEmpty) payload['remarks'] = _remarksController.text.trim();
    if (_requiredByDate != null) payload['required_by_date'] = DateFormat('yyyy-MM-dd').format(_requiredByDate!);
    if (_expectedDeliveryDate != null) payload['expected_delivery_date'] = DateFormat('yyyy-MM-dd').format(_expectedDeliveryDate!);
    return payload;
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsetsGeometry.symmetric(horizontal: 16, vertical: 8),
        child: Form(
          key: _formKey,
          child: CustomScrollView(
            slivers: [
              ModalHeaderSliverAppBar(
                icon: Icons.add_circle_outline_rounded,
                title: 'Create Requisition',
                onClose: () => Navigator.pop(context),
              ),

              if (_loadingUtils) ...[
                const SliverPadding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  sliver: SliverToBoxAdapter(child: FiltersListSkeletonLoader(itemCount: 6)),
                ),
              ] else if (_utilsError != null) ...[
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 12,
                      children: [
                        Text(_utilsError!, textAlign: TextAlign.center),
                        ElevatedButton(
                          onPressed: _loadInitialData,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                ),
              ] else if (_utils != null) ...[
                _buildFormBody(context),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFormBody(BuildContext context) {
    final utils = _utils!;
    final projects = utils.projects;
    final warehouses = utils.warehouses;
    final priorityMap = utils.infoUtils.requisitionPriority;

    final projectValues = projects.map((p) => '${p.projectName} (${p.projectCode})').toList();
    final warehouseValues = warehouses.map((w) => '${w.name} (${w.code})').toList();
    final priorityValues = priorityMap.values.toList();
    final costCenterValues = _costCenters.map((c) => c.costCenterName).toList();

    final selectedProjectDisplay = projects
        .where((p) => p.projectCode == _selectedProjectCode)
        .map((p) => '${p.projectName} (${p.projectCode})')
        .firstOrNull;
    final selectedCostCenterName = _costCenters
        .where((c) => c.id == _selectedCostCenterId)
        .map((c) => c.costCenterName)
        .firstOrNull;
    final selectedFromStoreName = warehouses
        .where((w) => w.id == _selectedFromStoreId)
        .map((w) => '${w.name} (${w.code})')
        .firstOrNull;
    final selectedToStoreName = warehouses
        .where((w) => w.id == _selectedToStoreId)
        .map((w) => '${w.name} (${w.code})')
        .firstOrNull;
    final selectedPriorityDisplay = priorityMap.entries
        .where((e) => e.key == _selectedPriority)
        .map((e) => e.value)
        .firstOrNull;

    return SliverPadding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      sliver: SliverList.list(
        children: [
          SearchFilterDropdown(
            isDense: false,
            isRequired: true,
            label: 'Project',
            values: projectValues,
            defaultValue: 'Select Project',
            selectedValue: selectedProjectDisplay,
            searchController: _projectSearchController,
            onChanged: (val) {
              if (val == null) { _onProjectChanged(null); return; }
              final match = projects.where((p) => '${p.projectName} (${p.projectCode})' == val).firstOrNull;
              _onProjectChanged(match?.projectCode);
              _projectSearchController.clear();
            },
          ),
          const SizedBox(height: 16),

          SearchFilterDropdown(
            isDense: false,
            enabled: _selectedProjectCode != null && !_loadingCostCenters,
            isLoading: _loadingCostCenters,
            label: 'Cost Center',
            values: costCenterValues,
            defaultValue: _selectedProjectCode == null
                ? 'Select a project first'
                : _costCenters.isEmpty && !_loadingCostCenters
                    ? 'No cost centers available'
                    : 'Select Cost Center',
            selectedValue: selectedCostCenterName,
            searchController: _costCenterSearchController,
            onChanged: (val) {
              if (val == null) { setState(() => _selectedCostCenterId = null); return; }
              final match = _costCenters.where((c) => c.costCenterName == val).firstOrNull;
              setState(() => _selectedCostCenterId = match?.id);
              _costCenterSearchController.clear();
            },
          ),
          const SizedBox(height: 16),

          SearchFilterDropdown(
            isDense: false,
            isRequired: true,
            label: 'From Store',
            values: warehouseValues,
            defaultValue: 'Select From Store',
            selectedValue: selectedFromStoreName,
            searchController: _fromStoreSearchController,
            onChanged: (val) {
              if (val == null) { setState(() => _selectedFromStoreId = null); return; }
              final match = warehouses
                  .where((w) => ('${w.name} (${w.code})') == val)
                  .firstOrNull;
              setState(() => _selectedFromStoreId = match?.id);
              _fromStoreSearchController.clear();
            },
          ),
          const SizedBox(height: 16),

          SearchFilterDropdown(
            isDense: false,
            isRequired: true,
            label: 'To Store',
            values: warehouseValues,
            defaultValue: 'Select To Store',
            selectedValue: selectedToStoreName,
            searchController: _toStoreSearchController,
            onChanged: (val) {
              if (val == null) { setState(() => _selectedToStoreId = null); return; }
              final match = warehouses
                  .where((w) => ('${w.name} (${w.code})') == val)
                  .firstOrNull;
              setState(() => _selectedToStoreId = match?.id);
              _toStoreSearchController.clear();
            },
          ),
          const SizedBox(height: 16),

          SearchFilterDropdown(
            isDense: false,
            isRequired: true,
            label: 'Priority',
            values: priorityValues,
            defaultValue: 'Select Priority',
            selectedValue: selectedPriorityDisplay,
            onChanged: (val) {
              if (val == null) { setState(() => _selectedPriority = null); return; }
              final match = priorityMap.entries.where((e) => e.value == val).firstOrNull;
              setState(() => _selectedPriority = match?.key);
            },
          ),
          const SizedBox(height: 16),

          CustomTextFormField(
            controller: _requiredByDateController,
            label: 'Required By Date',
            hint: 'Select date',
            isReadOnly: true,
            suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: _requiredByDate ?? DateTime.now(),
                firstDate: DateTime(2000),
                lastDate: DateTime(2100),
              );
              if (picked != null) {
                setState(() {
                  _requiredByDate = picked;
                  _requiredByDateController.text = DateFormat('yyyy-MM-dd').format(picked);
                });
              }
            },
          ),
          const SizedBox(height: 16),

          CustomTextFormField(
            controller: _expectedDeliveryDateController,
            label: 'Expected Delivery Date',
            hint: 'Select date',
            isReadOnly: true,
            suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: _expectedDeliveryDate ?? DateTime.now(),
                firstDate: DateTime(2000),
                lastDate: DateTime(2100),
              );
              if (picked != null) {
                setState(() {
                  _expectedDeliveryDate = picked;
                  _expectedDeliveryDateController.text = DateFormat('yyyy-MM-dd').format(picked);
                });
              }
            },
          ),
          const SizedBox(height: 16),

          CustomTextFormField(
            controller: _descriptionController,
            label: 'Description',
            hint: 'Enter description',
            maxLines: 3,
          ),
          const SizedBox(height: 16),

          CustomTextFormField(
            controller: _remarksController,
            label: 'Remarks',
            hint: 'Enter remarks',
            maxLines: 2,
          ),
          const SizedBox(height: 24),

          ElevatedButton.icon(
            onPressed: () {
              if (_selectedProjectCode == null) {
                CustomToast.showToast('Please select a project', type: ToastType.warning);
                return;
              }
              if (_selectedFromStoreId == null) {
                CustomToast.showToast('Please select a from store', type: ToastType.warning);
                return;
              }
              if (_selectedToStoreId == null) {
                CustomToast.showToast('Please select a to store', type: ToastType.warning);
                return;
              }
              if (_selectedPriority == null) {
                CustomToast.showToast('Please select a priority', type: ToastType.warning);
                return;
              }
              Navigator.pop(context, _buildPayload());
            },
            icon: const Icon(Icons.save_rounded),
            label: const Text('Create Requisition'),
          ),
        ],
      ),
    );
  }
}
