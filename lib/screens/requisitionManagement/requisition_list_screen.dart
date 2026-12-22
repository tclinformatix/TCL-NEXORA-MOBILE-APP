import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:nexora/models/permission_models.dart';
import 'package:nexora/models/requisitionManagement/requisition_list_models.dart';
import 'package:nexora/providers/requisitionManagementProviders/requisition_list_provider.dart';
import 'package:nexora/repositories/requisitionManagementRepositories/requisition_list_repository.dart';
import 'package:nexora/screens/app_shell.dart';
import 'package:nexora/screens/requisitionManagement/requisition_analytics_modal.dart';
import 'package:nexora/utils/color_resolver.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/widgets/filters/searchable_dropdown.dart';
import 'package:nexora/widgets/general/text_item_display_widgets.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import 'package:nexora/widgets/general/app_pickers.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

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
import '../../widgets/general/infinite_scroll.dart';
import '../../widgets/general/show_toast_message.dart';
import '../../widgets/loaders/skeleton/filters_list_skeleton_loader.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../../routes/app_navigation.dart';
import '../../utils/date_formats.dart';

String _formatDate(String? dateStr) {
  if (dateStr == null || dateStr.isEmpty) return 'N/A';
  final dt = DateTime.tryParse(dateStr);
  if (dt == null) return 'N/A';
  return dateFormat('MMM dd, yyyy').format(dt.toLocal());
}

class RequisitionListScreen extends StatefulWidget {
  const RequisitionListScreen({super.key});

  @override
  State<RequisitionListScreen> createState() => _RequisitionListScreenState();
}

class _RequisitionListScreenState extends State<RequisitionListScreen> {
  final TextEditingController _searchController = TextEditingController();

  final TextEditingController _filterProjectSearchController =
      TextEditingController();
  final TextEditingController _filterCreatedBySearchController =
      TextEditingController();
  final TextEditingController _filterDateFromController =
      TextEditingController();
  final TextEditingController _filterDateToController = TextEditingController();

  DateTime? _filterDateFrom;
  DateTime? _filterDateTo;

  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final provider = context.read<RequisitionListProvider>();
      provider.resetDataAndState();
      // Back navigation returning here brings the user's filters back; any
      // other visit starts fresh.
      final restored = AppNavigation.bindRestorable(context, provider);
      if (restored != null) {
        provider.restoreNavigationState(restored);
        setState(() {});
      }
      await provider.checkActionPermissions(
        context: context,
        forceRefresh: true,
      );
      if (!mounted) return;
      if (!provider.hasViewPermission) return;
      await provider.fetchUtils();
      if (!mounted) return;
      await provider.fetchRequisitions();
    });
  }

  @override
  void dispose() {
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
    showAppSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => const AuditHistoryModal(
        baseEndpoint: ApiEndpoints.requisitionModelHistory,
        fallbackModelName: 'Requisition',
      ),
    );
  }

  Future<void> _openCreateModal(BuildContext context) async {
    final provider = context.read<RequisitionListProvider>();

    final result = await showAppSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => RequisitionFormModal(
        fetchUtils: ({String? projectCode}) => provider.fetchUtilsForModal(
          companyId: provider.selectedCompany?.id,
          projectCode: projectCode,
        ),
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
      floatingActionButton: provider.listStatus == DataUiStatus.loading
          ? null
          : provider.requisitions.isNotEmpty &&
                provider.listStatus == DataUiStatus.loaded
          ? provider.hasCreatePermission || provider.hasAuditViewModelPermission
                ? ExpandableFab(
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
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              onPressed: () => _openCreateModal(context),
              tooltip: 'Create Requisition',
              child: const Icon(Icons.add_rounded),
            )
          : null,
      child: Builder(
        builder: (context) {
          return RefreshIndicator(
            onRefresh: _refresh,
            child: InfiniteScroll(
              list: provider.list,
              child: CustomScrollView(
                slivers: [
                  CustomSliverAppBar(
                    floating: true,
                    pinned: true,
                    title: 'Requisition List',
                    subtitle: provider.selectedCompany?.companyName,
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
                          hint: 'Search requisitions...',
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffix: _searchController.text.isNotEmpty
                              ? IconButton(
                                  tooltip: 'Clear',
                                  onPressed: _clearSearch,
                                  icon: const Icon(Icons.close_rounded),
                                )
                              : null,
                          suffixIcon: IconButton(
                            tooltip: 'Requisition Filters',
                            onPressed: () =>
                                Scaffold.of(context).openEndDrawer(),
                            icon: Badge(
                              isLabelVisible: provider.activeFilterCount > 0,
                              label: Text('${provider.activeFilterCount}'),
                              child: const Icon(Icons.filter_alt_rounded),
                            ),
                          ),
                          onChanged: (v) => _onSearchChanged(v ?? ''),
                          maxLines: 1,
                        ),
                      ),
                    ),
                    actions: provider.statistics != null
                        ? [
                            IconButton(
                              tooltip: 'View Analytics',
                              onPressed: () {
                                showAppSheet(
                                  context: context,
                                  useSafeArea: true,
                                  requestFocus: false,
                                  enableDrag: false,
                                  scrollControlDisabledMaxHeightRatio: 0.6,
                                  builder: (context) =>
                                      const RequisitionAnalyticsModal(
                                        analyticsContext:
                                            RequisitionAnalyticsContext.list,
                                      ),
                                );
                              },
                              icon: const Icon(
                                Icons.insert_chart_outlined_rounded,
                              ),
                            ),
                          ]
                        : null,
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
                  ] else if (provider.utilsStatus == DataUiStatus.loading ||
                      provider.listStatus == DataUiStatus.loading) ...[
                    const SliverFillRemaining(
                      child: GenericSkeletonLoader(
                        itemCount: 7,
                        itemHeight: 130,
                      ),
                    ),
                  ] else if (provider.listStatus == DataUiStatus.error) ...[
                    SliverFillRemaining(
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            provider.listError ?? 'Failed to load requisitions',
                          ),
                        ),
                      ),
                    ),
                  ] else if (provider.listStatus == DataUiStatus.empty) ...[
                    _noItemsView(),
                  ] else if (provider.selectedCompany == null) ...[
                    _noCompanySelectedView(),
                  ] else if (provider.listStatus == DataUiStatus.initial) ...[
                    const SliverToBoxAdapter(child: SizedBox.shrink()),
                  ] else ...[
                    _buildListView(provider.requisitions, provider),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildListView(
    List<RequisitionListItemModel> items,
    RequisitionListProvider provider,
  ) {
    return SliverMainAxisGroup(
      slivers: [
        SliverList.builder(
          itemCount: items.length,
          itemBuilder: (context, index) => RequisitionListCard(
            item: items[index],
            hasAuditViewPermission: provider.hasAuditViewPermission,
            hasDeletePermission: provider.hasDeletePermission,
            hasRaiseForPoPermission:
                provider.hasRaiseRequisitionForPoPermission,
            openAuditHistoryModal: _openHistoryModal,
            deleteItem: () => provider.deleteRequisition(items[index].id),
            onPoRaised: () => provider.fetchRequisitions(),
          ),
        ),
        PagedListFooter(list: context.read<RequisitionListProvider>().list),
      ],
    );
  }

  void _openHistoryModal(BuildContext context, String id) {
    showAppSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<RequisitionListProvider>(
        builder: (context, provider, _) {
          return AuditHistoryByIdModal(
            fetchAuditHistory: () =>
                provider.fetchHistoryById(id: id, force: true),
            title: 'Requisition History',
            moduleHeaderWidget: _historyHeader(
              context,
              provider.historyById?.moduleData,
            ),
            data: provider.historyById,
            status: provider.historyByIdStatus,
            error: provider.historyByIdError,
          );
        },
      ),
    );
  }

  Widget _historyHeader(
    BuildContext context,
    RequisitionHistoryByIdData? data,
  ) {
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
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        double filterWidth = constraints.maxWidth > 600
            ? 300
            : constraints.maxWidth;
        return Consumer<RequisitionListProvider>(
          builder: (context, provider, _) {
            final companyValues = provider.filterCompanies
                .map((e) => e.companyName)
                .toList();
            final projectValues = provider.filterProjects
                .map((e) => '${e.projectName} (${e.projectCode})')
                .toList();
            final statusValues = provider.statusMap.values.toList();
            final priorityValues = provider.priorityMap.values.toList();
            final createdByValues = provider.filterEmployees
                .map((e) => '${e.employeeName} (${e.employeeId})')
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
                .map((e) => '${e.employeeName} (${e.employeeId})')
                .firstOrNull;

            return ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: constraints.maxHeight,
                maxWidth: filterWidth,
              ),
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
                                tooltip: 'Close',
                                onPressed: () =>
                                    Scaffold.of(context).closeEndDrawer(),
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
                          ] else if (provider.utilsStatus ==
                              DataUiStatus.error) ...[
                            OutlinedErrorCard(
                              title: 'Filter Data Error',
                              message:
                                  provider.utilsError ??
                                  'Failed to load filter data',
                              isExpanded: true,
                            ),
                          ] else ...[
                            SearchableDropdown(
                              isDense: true,
                              label: 'Company',
                              icon: Icons.apartment_rounded,
                              width: filterWidth,
                              defaultValue: 'Select Company',
                              selectedValue: selectedCompanyName,
                              values: companyValues,
                              onChanged: (value) {
                                if (value == null) {
                                  provider.selectCompany(null);
                                  return;
                                }
                                final match = provider.filterCompanies
                                    .where((c) => c.companyName == value)
                                    .firstOrNull;
                                provider.selectCompany(match?.id);
                              },
                            ),

                            const SizedBox(height: 12),
                            SearchableDropdown(
                              isDense: true,
                              label: 'Project',
                              icon: Icons.work_outline_rounded,
                              width: filterWidth,
                              searchController: _filterProjectSearchController,
                              defaultValue: 'All Projects',
                              selectedValue: selectedProjectDisplay,
                              values: projectValues,
                              onChanged: (value) {
                                if (value == null) {
                                  provider.selectProject(null);
                                  return;
                                }
                                final match = provider.filterProjects
                                    .where(
                                      (p) =>
                                          '${p.projectName} (${p.projectCode})' ==
                                          value,
                                    )
                                    .firstOrNull;
                                provider.selectProject(match?.projectCode);
                              },
                            ),

                            const SizedBox(height: 12),
                            SearchableDropdown(
                              isDense: true,
                              label: 'Status',
                              icon: Icons.flag_outlined,
                              width: filterWidth,
                              defaultValue: 'All Statuses',
                              selectedValue: selectedStatusDisplay,
                              values: statusValues,
                              onChanged: (value) {
                                if (value == null) {
                                  provider.selectStatus(null);
                                  return;
                                }
                                final match = provider.statusMap.entries
                                    .where((e) => e.value == value)
                                    .firstOrNull;
                                provider.selectStatus(match?.key);
                              },
                            ),

                            const SizedBox(height: 12),
                            SearchableDropdown(
                              isDense: true,
                              label: 'Priority',
                              icon: Icons.priority_high_rounded,
                              width: filterWidth,
                              defaultValue: 'All Priorities',
                              selectedValue: selectedPriorityDisplay,
                              values: priorityValues,
                              onChanged: (value) {
                                if (value == null) {
                                  provider.selectPriority(null);
                                  return;
                                }
                                final match = provider.priorityMap.entries
                                    .where((e) => e.value == value)
                                    .firstOrNull;
                                provider.selectPriority(match?.key);
                              },
                            ),

                            const SizedBox(height: 12),
                            SearchableDropdown(
                              isDense: true,
                              label: 'Created By',
                              icon: Icons.person_outline_rounded,
                              width: filterWidth,
                              searchController:
                                  _filterCreatedBySearchController,
                              defaultValue: 'All Creators',
                              selectedValue: selectedCreatedByDisplay,
                              values: createdByValues,
                              onChanged: (value) {
                                if (value == null) {
                                  provider.selectCreatedBy(null);
                                  return;
                                }
                                final match = provider.filterEmployees
                                    .where(
                                      (e) =>
                                          '${e.employeeName} (${e.employeeId})' ==
                                          value,
                                    )
                                    .firstOrNull;
                                provider.selectCreatedBy(match?.employeeId);
                              },
                            ),

                            const SizedBox(height: 12),
                            CustomTextFormField(
                              isDense: true,
                              controller: _filterDateFromController,
                              label: 'Date From',
                              hint: 'Select date',
                              isReadOnly: true,
                              suffixIcon:
                                  _filterDateFromController.text.isNotEmpty
                                  ? IconButton(
                                      tooltip: 'Clear',
                                      icon: const Icon(
                                        Icons.close_rounded,
                                        size: 18,
                                      ),
                                      onPressed: () {
                                        setState(() {
                                          _filterDateFrom = null;
                                          _filterDateFromController.clear();
                                        });
                                        provider.selectDateFrom(null);
                                      },
                                    )
                                  : const Icon(
                                      Icons.calendar_today_outlined,
                                      size: 18,
                                    ),
                              onTap: () async {
                                final picked = await showAppDatePicker(
                                  context: context,
                                  initialDate:
                                      _filterDateFrom ?? DateTime.now(),
                                  firstDate: DateTime(2000),
                                  lastDate: DateTime(2100),
                                );
                                if (picked != null) {
                                  final formatted = dateFormat(
                                    'yyyy-MM-dd',
                                  ).format(picked);
                                  setState(() {
                                    _filterDateFrom = picked;
                                    _filterDateFromController.text = formatted;
                                  });
                                  if (context.mounted) {
                                    unawaited(
                                      provider.selectDateFrom(formatted),
                                    );
                                  }
                                }
                              },
                            ),

                            const SizedBox(height: 12),
                            CustomTextFormField(
                              isDense: true,
                              controller: _filterDateToController,
                              label: 'Date To',
                              hint: 'Select date',
                              isReadOnly: true,
                              suffixIcon:
                                  _filterDateToController.text.isNotEmpty
                                  ? IconButton(
                                      tooltip: 'Clear',
                                      icon: const Icon(
                                        Icons.close_rounded,
                                        size: 18,
                                      ),
                                      onPressed: () {
                                        setState(() {
                                          _filterDateTo = null;
                                          _filterDateToController.clear();
                                        });
                                        provider.selectDateTo(null);
                                      },
                                    )
                                  : const Icon(
                                      Icons.calendar_today_outlined,
                                      size: 18,
                                    ),
                              onTap: () async {
                                final picked = await showAppDatePicker(
                                  context: context,
                                  initialDate: _filterDateTo ?? DateTime.now(),
                                  firstDate: DateTime(2000),
                                  lastDate: DateTime(2100),
                                );
                                if (picked != null) {
                                  final formatted = dateFormat(
                                    'yyyy-MM-dd',
                                  ).format(picked);
                                  setState(() {
                                    _filterDateTo = picked;
                                    _filterDateToController.text = formatted;
                                  });
                                  if (context.mounted) {
                                    unawaited(provider.selectDateTo(formatted));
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
    final isFiltered =
        _searchController.text.isNotEmpty ||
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
              Icon(
                isFiltered
                    ? Icons.search_off_rounded
                    : Icons.receipt_long_outlined,
                size: 60,
              ),
              const SizedBox(height: 12),
              Text(
                isFiltered ? 'No Results Found' : 'No Requisitions Found',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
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

  Widget _noCompanySelectedView() {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            'No Company Selected.\nSelect a company from filters to load Requisitions.',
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

// ── Requisition List Card ─────────────────────────────────────────────────────

class RequisitionListCard extends StatelessWidget {
  final RequisitionListItemModel item;
  final bool hasAuditViewPermission;
  final bool hasDeletePermission;
  final bool hasRaiseForPoPermission;
  final void Function(BuildContext, String)? openAuditHistoryModal;
  final VoidCallback? deleteItem;
  final VoidCallback? onPoRaised;

  const RequisitionListCard({
    super.key,
    required this.item,
    this.openAuditHistoryModal,
    this.deleteItem,
    required this.hasAuditViewPermission,
    required this.hasDeletePermission,
    required this.hasRaiseForPoPermission,
    this.onPoRaised,
  });

  @override
  Widget build(BuildContext context) {
    final isDraft = item.requisitionStatus.toUpperCase() == 'DRAFT';
    final canDelete = hasDeletePermission && isDraft && deleteItem != null;
    final canViewHistory =
        hasAuditViewPermission && openAuditHistoryModal != null;

    return InkWell(
      onTap: () {
        AppRoutes.navigatorKey.currentState?.pushNamed(
          AppRoutes.requisitionDetails,
          arguments: item.id,
        );
      },
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: ListTile(
          contentPadding: const EdgeInsets.fromLTRB(10, 0, 0, 0),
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
                            color:
                                Theme.of(context).brightness == Brightness.dark
                                ? AppTheme
                                      .secondaryColor
                                      .toMaterialColor
                                      .shade700
                                : AppTheme.secondaryColor,
                            fontSize: Theme.of(
                              context,
                            ).textTheme.labelMedium?.fontSize,
                          ),
                          SolidColorChip(
                            label: item.priorityDisplay,
                            color: ColorResolver.requisitionPriorityColor(
                              item.priority,
                            ),
                            fontSize: Theme.of(
                              context,
                            ).textTheme.labelMedium?.fontSize,
                          ),
                          SolidColorChip(
                            label: item.statusDisplay,
                            color: ColorResolver.requisitionStatusColor(
                              item.requisitionStatus,
                            ),
                            fontSize: Theme.of(
                              context,
                            ).textTheme.labelMedium?.fontSize,
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '${item.projectName} (${item.projectCode})',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),

              PopupMenuButton(
                itemBuilder: (context) => [
                  if (hasRaiseForPoPermission) ...[
                    PopupMenuItem(
                      onTap: () {
                        if (item.canRaiseForPo.canRaiseForPo) {
                          showAppSheet(
                            context: context,
                            useSafeArea: true,
                            isScrollControlled: true,
                            requestFocus: false,
                            builder: (context) => RaiseRequisitionForPoModal(
                              requisition: item,
                              onSuccess: onPoRaised,
                            ),
                          );
                        } else if (item.canRaiseForPo.reason != null) {
                          CustomToast.showToast(
                            item.canRaiseForPo.reason!,
                            type: ToastType.warning,
                          );
                        }
                      },
                      child: const Text('Raise for PO'),
                    ),
                  ],
                  if (canDelete) ...[
                    PopupMenuItem(
                      onTap: () {
                        showAppDialog(
                          context: context,
                          builder: (context) => DeleteDialog(
                            title: 'Delete Requisition',
                            subtitle:
                                'Are you sure you want to delete this requisition?',
                            content: Text(
                              item.requisitionNumber,
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(fontWeight: FontWeight.bold),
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
                  ],
                  if (canViewHistory)
                    PopupMenuItem(
                      onTap: () =>
                          openAuditHistoryModal?.call(context, item.id),
                      child: const Text('View History'),
                    ),
                ],
              ),
            ],
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Container(
              margin: const EdgeInsets.only(top: 4, right: 10),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: ShapeDecoration(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                color: Theme.of(
                  context,
                ).colorScheme.surfaceContainerHighest.withAlpha(120),
              ),
              child: Wrap(
                spacing: 24,
                // runSpacing: 2,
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
                    value: NumberFormat.decimalPatternDigits(
                      decimalDigits: 2,
                    ).format(double.tryParse(item.totalAmount) ?? 0),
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

class RaiseRequisitionForPoModal extends StatefulWidget {
  final RequisitionListItemModel requisition;
  final VoidCallback? onSuccess;
  const RaiseRequisitionForPoModal({
    super.key,
    required this.requisition,
    this.onSuccess,
  });

  @override
  State<RaiseRequisitionForPoModal> createState() =>
      _RaiseRequisitionForPoModalState();
}

class _RaiseRequisitionForPoModalState
    extends State<RaiseRequisitionForPoModal> {
  final TextEditingController _remarksController = TextEditingController();
  bool _isLoading = false;
  String? _error;

  RequisitionLinesByRequisitionResponse? _linesData;
  final Set<String> _selectedLineItemIds = {};
  bool _isSubmitLoading = false;

  @override
  void initState() {
    super.initState();
    _fetchLines();
  }

  @override
  void dispose() {
    _remarksController.dispose();
    super.dispose();
  }

  Future<void> _fetchLines() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final repository = context.read<RequisitionListRepository>();
      final data = await repository.fetchRequisitionLinesByRequisition(
        widget.requisition.id,
      );
      if (!mounted) return;
      setState(() {
        _linesData = data;
        _isLoading = false;
        // Initially select all items
        _selectedLineItemIds.addAll(data.lineItems.map((e) => e.id));
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = 'An unexpected error occurred while fetching line items.';
      });
    }
  }

  double get _selectedTotal {
    if (_linesData == null) return 0.0;
    double total = 0.0;
    for (var item in _linesData!.lineItems) {
      if (_selectedLineItemIds.contains(item.id)) {
        total += double.tryParse(item.lineTotal) ?? 0.0;
      }
    }
    return total;
  }

  void _toggleSelectAll(bool? selected) {
    if (_linesData == null) return;
    setState(() {
      if (selected != null) {
        _selectedLineItemIds.addAll(_linesData!.lineItems.map((e) => e.id));
      } else {
        _selectedLineItemIds.clear();
      }
    });
  }

  void _toggleItemSelection(String id) {
    setState(() {
      if (_selectedLineItemIds.contains(id)) {
        _selectedLineItemIds.remove(id);
      } else {
        _selectedLineItemIds.add(id);
      }
    });
  }

  Future<void> _submit() async {
    if (_linesData == null || _selectedLineItemIds.isEmpty) {
      CustomToast.showToast(
        'Please select at least one line item',
        type: ToastType.warning,
      );
      return;
    }

    setState(() {
      _isSubmitLoading = true;
      _error = null;
    });

    try {
      final repository = context.read<RequisitionListRepository>();
      final raiseEntire =
          _selectedLineItemIds.length == _linesData!.lineItems.length;
      final lineIds = raiseEntire ? <String>[] : _selectedLineItemIds.toList();

      await repository.raiseRequisitionForPo(
        requisitionId: widget.requisition.id,
        lineItemIds: lineIds,
        raiseEntire: raiseEntire,
        remarks: _remarksController.text.trim(),
      );

      if (!mounted) return;
      CustomToast.showToast(
        'Successfully raised for PO',
        type: ToastType.success,
      );
      Navigator.pop(context);
      widget.onSuccess?.call();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitLoading = false;
        _error = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitLoading = false;
        _error = 'An unexpected error occurred during submission.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currencyFormat = NumberFormat.simpleCurrency(
      name: '৳',
      decimalDigits: 2,
    );

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 8,
          bottom: MediaQuery.viewInsetsOf(context).bottom + 8,
        ),
        child: CustomScrollView(
          slivers: [
            ModalHeaderSliverAppBar(
              icon: Icons.shopping_cart_outlined,
              title: 'Raise Requisition for PO',
              onClose: () => Navigator.pop(context),
            ),
            SliverList.list(
              children: [
                if (_error != null)
                  OutlinedErrorCard(message: _error, isExpanded: true),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    'You are raising the requisition for a Purchase Order. This action will initiate the procurement workflow for the items.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                _buildDetailsCard(currencyFormat),
                const SizedBox(height: 12),
                Text(
                  'Requisition Line Items',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                _buildLineItemsSection(theme, currencyFormat),
                const SizedBox(height: 12),
                Text(
                  'Remarks',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                CustomTextFormField(
                  controller: _remarksController,
                  hint: 'Enter Remarks...',
                  minLines: 3,
                  maxLines: 5,
                ),
                const SizedBox(height: 16),
              ],
            ),
            SliverPadding(
              padding: const EdgeInsets.only(bottom: 16),
              sliver: SliverFillRemaining(
                hasScrollBody: false,
                child: Align(
                  alignment: AlignmentGeometry.bottomCenter,
                  child: ElevatedButton.icon(
                    onPressed: _isSubmitLoading ? null : _submit,
                    icon: _isSubmitLoading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.shopping_cart_checkout_rounded),
                    label: const Text('Raise for PO'),
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(double.infinity, 48),
                    ),
                  ),
                ),
              ),
            ),
            // SliverToBoxAdapter(
            //   child: Column(
            //     crossAxisAlignment: CrossAxisAlignment.start,
            //     children: [
            //
            //     ],
            //   ),
            // ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailsCard(NumberFormat currencyFormat) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.blueGrey.withAlpha(30),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        spacing: 2,
        children: [
          _detailRow('Requisition No:', widget.requisition.requisitionNumber),
          _detailRow('Project Name:', widget.requisition.projectName),
          _detailRow(
            'Total Amount (Requisition):',
            currencyFormat.format(
              double.tryParse(widget.requisition.totalAmount) ?? 0,
            ),
          ),
          _detailRow(
            'Total Amount (Selected Items):',
            currencyFormat.format(_selectedTotal),
            isBoldValue: true,
          ),
        ],
      ),
    );
  }

  Widget _detailRow(String label, String value, {bool isBoldValue = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: Theme.of(context).textTheme.labelLarge),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              fontWeight: isBoldValue ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLineItemsSection(ThemeData theme, NumberFormat currencyFormat) {
    if (_isLoading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: CircularProgressIndicator(),
        ),
      );
    }
    if (_linesData == null || _linesData!.lineItems.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(24),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.blueGrey.withAlpha(30),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          'No items found for this requisition.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall,
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: theme.dividerColor),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          _buildTableHeader(),
          const Divider(height: 1),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _linesData!.lineItems.length,
            separatorBuilder: (context, index) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final item = _linesData!.lineItems[index];
              final isSelected = _selectedLineItemIds.contains(item.id);
              return _buildTableRow(item, isSelected, currencyFormat);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildTableHeader() {
    bool? selectAllValue;
    if (_linesData != null) {
      if (_selectedLineItemIds.length == _linesData!.lineItems.length) {
        selectAllValue = true;
      } else if (_selectedLineItemIds.isEmpty) {
        selectAllValue = false;
      } else {
        selectAllValue = null; // Tristate
      }
    } else {
      selectAllValue = false;
    }

    return Container(
      color: Colors.blueGrey.withAlpha(50),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: Row(
        spacing: 8,
        children: [
          SizedBox(
            width: 32,
            height: 32,
            child: Checkbox(
              tristate: true,
              value: selectAllValue,
              onChanged: (val) {
                // If it was null (some selected) or false (none selected), clicking it should select all (true)
                // If it was true (all selected), clicking it should deselect all (false)
                _toggleSelectAll(val);
              },
              visualDensity: VisualDensity.compact,
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              '#  Item Name',
              style: Theme.of(
                context,
              ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              'Qty',
              textAlign: TextAlign.right,
              style: Theme.of(
                context,
              ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              'Total',
              textAlign: TextAlign.right,
              style: Theme.of(
                context,
              ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTableRow(
    RequisitionLineItemModel item,
    bool isSelected,
    NumberFormat currencyFormat,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: Row(
        spacing: 8,
        children: [
          SizedBox(
            width: 32,
            height: 32,
            child: Checkbox(
              value: isSelected,
              onChanged: (_) => _toggleItemSelection(item.id),
              visualDensity: VisualDensity.compact,
            ),
          ),
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${item.lineNo}. ${item.itemName}',
                  style: Theme.of(
                    context,
                  ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold),
                ),
                Text(
                  item.itemSku,
                  style: Theme.of(
                    context,
                  ).textTheme.labelMedium?.copyWith(color: Colors.grey),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              item.requisitionQuantity,
              textAlign: TextAlign.right,
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              currencyFormat.format(double.tryParse(item.lineTotal) ?? 0),
              textAlign: TextAlign.right,
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Requisition Form Modal ────────────────────────────────────────────────────

class RequisitionFormModal extends StatefulWidget {
  final Future<RequisitionInfoUtils> Function({String? projectCode}) fetchUtils;
  final bool isEdit;
  final RequisitionDetailModel? initialData;

  const RequisitionFormModal({
    super.key,
    required this.fetchUtils,
    this.isEdit = false,
    this.initialData,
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
  final _requestedBySearchController = TextEditingController();
  final _costCenterSearchController = TextEditingController();
  final _fromStoreSearchController = TextEditingController();
  final _toStoreSearchController = TextEditingController();

  RequisitionInfoUtils? _utils;
  bool _loadingUtils = false;
  String? _utilsError;

  bool _loadingProjectData = false;

  String? _selectedProjectCode;
  String? _selectedRequestedById;
  String? _selectedCostCenterId;
  String? _selectedFromStoreId;
  String? _selectedToStoreId;
  String? _selectedPriority;
  DateTime? _requiredByDate;
  DateTime? _expectedDeliveryDate;

  @override
  void initState() {
    super.initState();
    if (widget.isEdit && widget.initialData != null) {
      final d = widget.initialData!;
      _selectedProjectCode = d.projectCode;
      _selectedRequestedById = d.requestedById;
      _selectedCostCenterId = d.costCenterId;
      _selectedFromStoreId = d.fromStoreId;
      _selectedToStoreId = d.toStoreId;
      _selectedPriority = d.priority;
      _descriptionController.text = d.description ?? '';
      _remarksController.text = d.remarks ?? '';
      if (d.requiredByDate != null) {
        _requiredByDate = DateTime.tryParse(d.requiredByDate!);
        if (_requiredByDate != null) {
          _requiredByDateController.text = DateFormat(
            'yyyy-MM-dd',
          ).format(_requiredByDate!);
        }
      }
      if (d.expectedDeliveryDate != null) {
        _expectedDeliveryDate = DateTime.tryParse(d.expectedDeliveryDate!);
        if (_expectedDeliveryDate != null) {
          _expectedDeliveryDateController.text = DateFormat(
            'yyyy-MM-dd',
          ).format(_expectedDeliveryDate!);
        }
      }
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadInitialData());
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    _remarksController.dispose();
    _requiredByDateController.dispose();
    _expectedDeliveryDateController.dispose();
    _projectSearchController.dispose();
    _requestedBySearchController.dispose();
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
      final utils = await widget.fetchUtils(projectCode: _selectedProjectCode);
      if (!mounted) return;
      setState(() {
        _utils = utils;
        _loadingUtils = false;
      });
    } catch (e) {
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
      _selectedFromStoreId = null;
      _selectedToStoreId = null;
    });
    _costCenterSearchController.clear();
    _fromStoreSearchController.clear();
    _toStoreSearchController.clear();

    if (projectCode == null || _utils == null) return;

    setState(() => _loadingProjectData = true);
    try {
      final updatedUtils = await widget.fetchUtils(projectCode: projectCode);
      if (!mounted) return;
      setState(() {
        _utils = RequisitionInfoUtils(
          requisitionStatus: _utils!.requisitionStatus,
          requisitionPriority: _utils!.requisitionPriority,
          companies: _utils!.companies,
          units: updatedUtils.units,
          projects: _utils!.projects,
          employees: _utils!.employees,
          costCenters: updatedUtils.costCenters,
          warehouses: updatedUtils.warehouses,
        );
        _loadingProjectData = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingProjectData = false);
    }
  }

  Map<String, dynamic> _buildPayload() {
    final payload = <String, dynamic>{
      'project': _selectedProjectCode,
      'requested_by': _selectedRequestedById,
      'from_store': _selectedFromStoreId,
      'to_store': _selectedToStoreId,
      'priority': _selectedPriority,
    };
    if (_selectedCostCenterId != null)
      payload['cost_center'] = _selectedCostCenterId;
    if (_descriptionController.text.trim().isNotEmpty)
      payload['description'] = _descriptionController.text.trim();
    if (_remarksController.text.trim().isNotEmpty)
      payload['remarks'] = _remarksController.text.trim();
    if (_requiredByDate != null)
      payload['required_by_date'] = DateFormat(
        'yyyy-MM-dd',
      ).format(_requiredByDate!);
    if (_expectedDeliveryDate != null)
      payload['expected_delivery_date'] = DateFormat(
        'yyyy-MM-dd',
      ).format(_expectedDeliveryDate!);
    return payload;
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsetsGeometry.symmetric(
          horizontal: 16,
          vertical: 8,
        ),
        child: Form(
          key: _formKey,
          child: CustomScrollView(
            slivers: [
              ModalHeaderSliverAppBar(
                icon: widget.isEdit
                    ? Icons.edit_note_rounded
                    : Icons.add_circle_outline_rounded,
                title: widget.isEdit
                    ? 'Edit Requisition'
                    : 'Create Requisition',
                onClose: () => Navigator.pop(context),
              ),

              if (_loadingUtils) ...[
                const SliverPadding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  sliver: SliverToBoxAdapter(
                    child: FiltersListSkeletonLoader(itemCount: 6),
                  ),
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
    final employees = utils.employees;
    final priorityMap = utils.requisitionPriority;

    final projectValues = projects
        .map((p) => '${p.projectName} (${p.projectCode})')
        .toList();
    final employeeValues = employees
        .map((e) => '${e.employeeName} (${e.employeeId})')
        .toList();
    final warehouseValues = warehouses
        .map((w) => '${w.name} (${w.code})')
        .toList();
    final priorityValues = priorityMap.values.toList();
    final costCenterValues = utils.costCenters
        .map((c) => c.costCenterName)
        .toList();

    final selectedProjectDisplay = projects
        .where((p) => p.projectCode == _selectedProjectCode)
        .map((p) => '${p.projectName} (${p.projectCode})')
        .firstOrNull;
    final selectedRequestedByDisplay = employees
        .where((e) => e.employeeId == _selectedRequestedById)
        .map((e) => '${e.employeeName} (${e.employeeId})')
        .firstOrNull;
    final selectedCostCenterName = utils.costCenters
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
          SearchableDropdown(
            isDense: false,
            isRequired: true,
            enabled: !widget.isEdit,
            label: 'Project',
            values: projectValues,
            defaultValue: 'Select Project',
            selectedValue: selectedProjectDisplay,
            searchController: _projectSearchController,
            onChanged: (val) {
              if (val == null) {
                _onProjectChanged(null);
                return;
              }
              final match = projects
                  .where((p) => '${p.projectName} (${p.projectCode})' == val)
                  .firstOrNull;
              _onProjectChanged(match?.projectCode);
              _projectSearchController.clear();
            },
          ),
          const SizedBox(height: 16),

          SearchableDropdown(
            isDense: false,
            enabled: _selectedProjectCode != null && !_loadingProjectData,
            isLoading: _loadingProjectData,
            label: 'Cost Center',
            values: costCenterValues,
            defaultValue: _selectedProjectCode == null
                ? 'Select a project first'
                : utils.costCenters.isEmpty && !_loadingProjectData
                ? 'No cost centers available'
                : 'Select Cost Center',
            selectedValue: selectedCostCenterName,
            searchController: _costCenterSearchController,
            onChanged: (val) {
              if (val == null) {
                setState(() => _selectedCostCenterId = null);
                return;
              }
              final match = utils.costCenters
                  .where((c) => c.costCenterName == val)
                  .firstOrNull;
              setState(() => _selectedCostCenterId = match?.id);
              _costCenterSearchController.clear();
            },
          ),
          const SizedBox(height: 16),

          SearchableDropdown(
            isDense: false,
            isRequired: true,
            enabled: _selectedProjectCode != null && !_loadingProjectData,
            isLoading: _loadingProjectData,
            label: 'From Store',
            values: warehouseValues,
            defaultValue: _selectedProjectCode == null
                ? 'Select a project first'
                : warehouses.isEmpty && !_loadingProjectData
                ? 'No stores available'
                : 'Select From Store',
            selectedValue: selectedFromStoreName,
            searchController: _fromStoreSearchController,
            onChanged: (val) {
              if (val == null) {
                setState(() => _selectedFromStoreId = null);
                return;
              }
              final match = warehouses
                  .where((w) => ('${w.name} (${w.code})') == val)
                  .firstOrNull;
              setState(() => _selectedFromStoreId = match?.id);
              _fromStoreSearchController.clear();
            },
          ),
          const SizedBox(height: 16),

          SearchableDropdown(
            isDense: false,
            isRequired: true,
            enabled: _selectedProjectCode != null && !_loadingProjectData,
            isLoading: _loadingProjectData,
            label: 'To Store',
            values: warehouseValues,
            defaultValue: _selectedProjectCode == null
                ? 'Select a project first'
                : warehouses.isEmpty && !_loadingProjectData
                ? 'No stores available'
                : 'Select To Store',
            selectedValue: selectedToStoreName,
            searchController: _toStoreSearchController,
            onChanged: (val) {
              if (val == null) {
                setState(() => _selectedToStoreId = null);
                return;
              }
              final match = warehouses
                  .where((w) => ('${w.name} (${w.code})') == val)
                  .firstOrNull;
              setState(() => _selectedToStoreId = match?.id);
              _toStoreSearchController.clear();
            },
          ),
          const SizedBox(height: 16),

          SearchableDropdown(
            isDense: false,
            isRequired: true,
            label: 'Priority',
            values: priorityValues,
            defaultValue: 'Select Priority',
            selectedValue: selectedPriorityDisplay,
            onChanged: (val) {
              if (val == null) {
                setState(() => _selectedPriority = null);
                return;
              }
              final match = priorityMap.entries
                  .where((e) => e.value == val)
                  .firstOrNull;
              setState(() => _selectedPriority = match?.key);
            },
          ),
          const SizedBox(height: 16),

          SearchableDropdown(
            isDense: false,
            isRequired: true,
            label: 'Requested By',
            values: employeeValues,
            defaultValue: 'Select Employee',
            selectedValue: selectedRequestedByDisplay,
            searchController: _requestedBySearchController,
            onChanged: (val) {
              if (val == null) {
                setState(() => _selectedRequestedById = null);
                return;
              }
              final match = employees
                  .where((e) => '${e.employeeName} (${e.employeeId})' == val)
                  .firstOrNull;
              setState(() => _selectedRequestedById = match?.employeeId);
              _requestedBySearchController.clear();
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
              final picked = await showAppDatePicker(
                context: context,
                initialDate: _requiredByDate ?? DateTime.now(),
                firstDate: DateTime(2000),
                lastDate: DateTime(2100),
              );
              if (picked != null) {
                setState(() {
                  _requiredByDate = picked;
                  _requiredByDateController.text = dateFormat(
                    'yyyy-MM-dd',
                  ).format(picked);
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
              final picked = await showAppDatePicker(
                context: context,
                initialDate: _expectedDeliveryDate ?? DateTime.now(),
                firstDate: DateTime(2000),
                lastDate: DateTime(2100),
              );
              if (picked != null) {
                setState(() {
                  _expectedDeliveryDate = picked;
                  _expectedDeliveryDateController.text = dateFormat(
                    'yyyy-MM-dd',
                  ).format(picked);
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
                CustomToast.showToast(
                  'Please select a project',
                  type: ToastType.warning,
                );
                return;
              }
              if (_selectedRequestedById == null) {
                CustomToast.showToast(
                  'Please select who requested this',
                  type: ToastType.warning,
                );
                return;
              }
              if (_selectedFromStoreId == null) {
                CustomToast.showToast(
                  'Please select a from store',
                  type: ToastType.warning,
                );
                return;
              }
              if (_selectedToStoreId == null) {
                CustomToast.showToast(
                  'Please select a to store',
                  type: ToastType.warning,
                );
                return;
              }
              if (_selectedPriority == null) {
                CustomToast.showToast(
                  'Please select a priority',
                  type: ToastType.warning,
                );
                return;
              }
              Navigator.pop(context, _buildPayload());
            },
            icon: Icon(
              widget.isEdit
                  ? Icons.check_circle_outline_rounded
                  : Icons.save_rounded,
            ),
            label: Text(
              widget.isEdit ? 'Update Requisition' : 'Create Requisition',
            ),
          ),
        ],
      ),
    );
  }
}
