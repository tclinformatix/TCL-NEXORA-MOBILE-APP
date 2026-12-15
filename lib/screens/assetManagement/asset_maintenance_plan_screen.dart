import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:nexora/models/assetManagement/asset_maintenance_plan_models.dart';
import 'package:nexora/providers/assetManagementProviders/asset_maintenance_plan_provider.dart';
import 'package:nexora/screens/app_shell.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:nexora/widgets/filters/searchable_dropdown.dart';
import 'package:nexora/widgets/general/chips.dart';
import 'package:nexora/widgets/general/custom_sliver_app_bar.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:nexora/widgets/general/modal_header_sliver_app_bar.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:nexora/widgets/general/pagination_navigation_widget.dart';
import 'package:nexora/widgets/general/show_toast_message.dart';
import 'package:nexora/widgets/general/text_item_display_widgets.dart';
import 'package:nexora/widgets/loaders/skeleton/filters_list_skeleton_loader.dart';
import 'package:nexora/widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import 'package:provider/provider.dart';

import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../models/permission_models.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/color_utils.dart';
import '../../utils/input_formatting.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/outlined_cards.dart';
import '../../widgets/dialogs/confirmation_dialogs.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../utils/date_formats.dart';

// ── Main Screen ───────────────────────────────────────────────────────────────

class AssetMaintenancePlanScreen extends StatefulWidget {
  const AssetMaintenancePlanScreen({super.key});

  @override
  State<AssetMaintenancePlanScreen> createState() =>
      _AssetMaintenancePlanScreenState();
}

class _AssetMaintenancePlanScreenState
    extends State<AssetMaintenancePlanScreen> {
  final _jumpController = TextEditingController();
  final _searchController = TextEditingController();
  final _filterAssetSearchController = TextEditingController();
  Timer? _searchDebounce;

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<AssetMaintenancePlanProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<AssetMaintenancePlanProvider>().clearSearch();
  }

  Future<void> _refresh() async {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    final provider = context.read<AssetMaintenancePlanProvider>();
    provider.clearSearch();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted) return;
    if (!provider.hasViewPermission) return;
    await provider.fetchUtils();
    if (!mounted) return;
    if (provider.selectedCompanyId == null) return;
    await provider.fetchList();
  }

  void _openModelHistoryModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => const AuditHistoryModal(
        baseEndpoint: ApiEndpoints.assetMaintenancePlanModelHistory,
        fallbackModelName: 'Asset Maintenance Plan',
      ),
    );
  }

  void _openCreateModal(BuildContext context) {
    final provider = context.read<AssetMaintenancePlanProvider>();
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => AssetMaintenancePlanModal(
        mode: AssetMaintenancePlanModalMode.create,
        initialCompanyId: provider.selectedCompanyId,
        fetchUtils: provider.fetchUtilsForModal,
        onCreate: (data) async {
          await provider.createPlan(data);
        },
      ),
    );
  }

  void _openViewModal(BuildContext context, int id) {
    final provider = context.read<AssetMaintenancePlanProvider>();
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => AssetMaintenancePlanModal(
        mode: AssetMaintenancePlanModalMode.view,
        itemId: id,
        initialCompanyId: provider.selectedCompanyId,
        fetchUtils: provider.fetchUtilsForModal,
        fetchById: (pk) => provider.fetchDetailById(pk),
        canEdit: provider.hasEditPermission,
        onUpdate: (pk, data) async {
          await provider.updatePlan(pk.toString(), data);
        },
      ),
    );
  }

  void _openHistoryModal(BuildContext context, int id) {
    final provider = context.read<AssetMaintenancePlanProvider>();
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<AssetMaintenancePlanProvider>(
        builder: (context, p, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () =>
              provider.fetchHistoryById(id: id.toString(), force: true),
          title: 'Maintenance Plan History',
          moduleHeaderWidget: _historyHeader(context, p.historyById?.moduleData),
          data: p.historyById,
          status: p.historyByIdStatus,
          error: p.historyByIdError,
        ),
      ),
    );
  }

  Widget _historyHeader(
      BuildContext context, AssetMaintenancePlanHistoryData? data) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [

        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.start,
          children: [
            Text(
              data?.planName ?? 'N/A',
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            if (data?.active != null)...[
              GenericChip(
                label: data?.active == true ? 'Active' : 'Inactive',
                color: data?.active == true ? Colors.green : Colors.grey,
              ),
            ],
          ],
        ),
        Text(
          '${data?.assetName ?? 'N/A'} (${data?.assetCode ?? 'N/A'})',
          style: Theme.of(context).textTheme.labelLarge,
        ),
      ],
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final provider = context.read<AssetMaintenancePlanProvider>();
      await provider.checkActionPermissions(context: context, forceRefresh: true);
      if (!mounted) return;
      if (!provider.hasViewPermission) return;
      await provider.fetchUtils();
      if (!mounted) return;
      if (provider.selectedCompanyId == null) return;
      await provider.fetchList();
    });
  }

  @override
  void dispose() {
    _jumpController.dispose();
    _searchController.dispose();
    _filterAssetSearchController.dispose();
    _searchDebounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AssetMaintenancePlanProvider>();

    return AppShell(
      currentRoute: AppRoutes.assetMaintenancePlan,
      endDrawer: _buildFilters(),
      bottomNavBar: provider.items.isNotEmpty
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
      floatingActionButton: provider.listStatus == DataUiStatus.loading
          ? null
          : provider.items.isNotEmpty && provider.listStatus == DataUiStatus.loaded
              ? provider.hasCreatePermission ||
                      provider.hasAuditViewModelPermission
                  ? ExpandableFab(
                      children: [
                        if (provider.hasAuditViewModelPermission)
                          ActionButton(
                            onPressed: () =>
                                _openModelHistoryModal(context),
                            icon: Icons.history_rounded,
                            color: AppTheme.secondaryColor,
                            tooltip: 'View Maintenance Plan History',
                          ),
                        if (provider.hasCreatePermission)
                          ActionButton(
                            onPressed: () => _openCreateModal(context),
                            icon: Icons.add_rounded,
                            color: AppTheme.primaryColor,
                            tooltip: 'Create Maintenance Plan',
                          ),
                      ],
                    )
                  : null
              : provider.hasCreatePermission &&
                      provider.selectedCompanyId != null
                  ? FloatingActionButton(
                      shape: RoundedSuperellipseBorder(
                          borderRadius: BorderRadius.circular(16)),
                      onPressed: () => _openCreateModal(context),
                      tooltip: 'Create Maintenance Plan',
                      child: const Icon(Icons.add_rounded),
                    )
                  : null,
      child: Builder(
        builder: (context) => RefreshIndicator(
          onRefresh: _refresh,
          child: CustomScrollView(
            slivers: [
              CustomSliverAppBar(
                floating: true,
                pinned: true,
                title: 'Asset Maintenance Plans',
                subtitle: provider.selectedCompany?.companyName,
                appBarBottomWidget: PreferredSize(
                  preferredSize:
                      const Size.fromHeight(kToolbarHeight + 6),
                  child: Padding(
                    padding: const EdgeInsets.only(
                        left: 16, right: 16, bottom: 8, top: 6),
                    child: CustomTextFormField(
                      controller: _searchController,
                      hint: 'Search plan name, asset code...',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffix: _searchController.text.isNotEmpty
                          ? IconButton(
                              onPressed: _clearSearch,
                              icon: const Icon(Icons.close_rounded),
                            )
                          : null,
                      suffixIcon: IconButton(
                        tooltip: 'Filters',
                        onPressed: () => Scaffold.of(context).openEndDrawer(),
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
              ),

              if (!provider.hasViewPermission) ...[
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: NoPermissionDialog(
                    requiredPermission: PermissionCheckRequest(
                      PermissionFeature.assetMaintenancePlan,
                      PermissionAction.view,
                    ),
                  ),
                ),
              ] else if (provider.listStatus == DataUiStatus.loading ||
                  provider.utilsStatus == DataUiStatus.loading) ...[
                const SliverFillRemaining(
                    child: GenericSkeletonLoader(
                        itemCount: 7, itemHeight: 110)),
              ] else if (provider.listStatus == DataUiStatus.error) ...[
                SliverFillRemaining(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(provider.listError ??
                          'Failed to load maintenance plans'),
                    ),
                  ),
                ),
              ] else if (provider.selectedCompanyId == null) ...[
                _noCompanyView(),
              ] else if (provider.listStatus == DataUiStatus.empty) ...[
                _emptyView(provider),
              ] else if (provider.listStatus ==
                  DataUiStatus.initial) ...[
                const SliverToBoxAdapter(child: SizedBox.shrink()),
              ] else ...[
                SliverPadding(
                  padding: const EdgeInsets.only(bottom: 64),
                  sliver: SliverList.builder(
                    itemCount: provider.items.length,
                    itemBuilder: (context, index) {
                      final item = provider.items[index];
                      return AssetMaintenancePlanListCard(
                        item: item,
                        statusLabels: provider.statuses,
                        hasDeletePermission: provider.hasDeletePermission,
                        hasAuditViewPermission:
                            provider.hasAuditViewPermission,
                        onTap: () => _openViewModal(context, item.id),
                        onDelete: provider.hasDeletePermission
                            ? () => _confirmDelete(context, item, provider)
                            : null,
                        onViewHistory: provider.hasAuditViewPermission
                            ? () => _openHistoryModal(context, item.id)
                            : null,
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _confirmDelete(
      BuildContext context,
      AssetMaintenancePlanListItem item,
      AssetMaintenancePlanProvider provider) {
    showDialog(
      context: context,
      requestFocus: false,
      builder: (context) => DeleteDialog(
        title: 'Delete Maintenance Plan',
        subtitle: 'Are you sure you want to delete this maintenance plan?',
        content: Text(
          '${item.name} for asset ${item.assetCode}',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        isIrreversible: true,
        onDelete: () {
          provider.deletePlan(item.id.toString());
          if (!context.mounted) return;
          Navigator.pop(context);
        },
      ),
    );
  }

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final filterWidth =
            constraints.maxWidth > 600 ? 300.0 : constraints.maxWidth;
        return Consumer<AssetMaintenancePlanProvider>(
          builder: (context, provider, _) {
            final companyValues =
                provider.companies.map((c) => c.companyName).toList();
            final assetValues =
                provider.assets.map((a) => a.displayLabel).toList();
            final statusValues = provider.statuses.values.toList();

            final selectedCompanyName =
                provider.selectedCompany?.companyName;
            final selectedAssetLabel = provider.assets
                .where((a) => a.id == provider.selectedAssetId)
                .map((a) => a.displayLabel)
                .firstOrNull;
            final selectedStatusLabel = provider.selectedStatus != null
                ? provider.statuses[provider.selectedStatus]
                : null;

            const activeOptions = [
              'All Plans',
              'Active Only',
              'Inactive Only',
            ];
            final selectedActiveLabel = provider.selectedActive == null
                ? 'All Plans'
                : provider.selectedActive!
                    ? 'Active Only'
                    : 'Inactive Only';

            return ConstrainedBox(
              constraints: BoxConstraints(
                  maxHeight: constraints.maxHeight,
                  maxWidth: filterWidth),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DrawerHeader(
                    padding:
                        const EdgeInsetsGeometry.only(top: 30),
                    child: Row(
                      children: [
                        const Expanded(child: Text('Filters')),
                        IconButton(
                          onPressed: () =>
                              Scaffold.of(context).closeEndDrawer(),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 8),
                      child: Column(
                        children: [
                          if (provider.utilsStatus ==
                                  DataUiStatus.loading &&
                              provider.companies.isEmpty) ...[
                            const FiltersListSkeletonLoader(itemCount: 4),
                          ] else if (provider.utilsStatus ==
                              DataUiStatus.error) ...[
                            OutlinedErrorCard(
                              title: 'Filter Data Error',
                              message: provider.utilsError ??
                                  'Failed to load filter data',
                              isExpanded: true,
                            ),
                          ] else ...[
                            SearchableDropdown(
                              isDense: false,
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
                                final match = provider.companies
                                    .where(
                                        (c) => c.companyName == value)
                                    .firstOrNull;
                                provider.selectCompany(match?.id);
                              },
                            ),

                            const SizedBox(height: 12),

                            SearchableDropdown(
                              isDense: false,
                              enabled:
                                  provider.selectedCompanyId != null,
                              isLoading: provider.utilsStatus ==
                                  DataUiStatus.loading,
                              label: 'Asset',
                              icon:
                                  Icons.precision_manufacturing_outlined,
                              width: filterWidth,
                              searchController:
                                  _filterAssetSearchController,
                              defaultValue: 'All Assets',
                              selectedValue: selectedAssetLabel,
                              values: assetValues,
                              onChanged: (value) {
                                if (value == null) {
                                  provider.selectAsset(null);
                                  _filterAssetSearchController
                                      .clear();
                                  return;
                                }
                                final match = provider.assets
                                    .where((a) =>
                                        a.displayLabel == value)
                                    .firstOrNull;
                                provider.selectAsset(match?.id);
                                _filterAssetSearchController.clear();
                              },
                            ),

                            const SizedBox(height: 12),

                            SearchableDropdown(
                              isDense: false,
                              enabled:
                                  provider.selectedCompanyId != null,
                              label: 'Status',
                              icon: Icons.flag_outlined,
                              width: filterWidth,
                              defaultValue: 'All Statuses',
                              selectedValue: selectedStatusLabel,
                              values: statusValues,
                              onChanged: (value) {
                                if (value == null) {
                                  provider.selectStatus(null);
                                  return;
                                }
                                final entry = provider.statuses.entries
                                    .where((e) => e.value == value)
                                    .firstOrNull;
                                provider.selectStatus(entry?.key);
                              },
                            ),

                            const SizedBox(height: 12),

                            SearchableDropdown(
                              isDense: false,
                              enabled:
                                  provider.selectedCompanyId != null,
                              label: 'Active State',
                              icon: Icons.toggle_on_outlined,
                              width: filterWidth,
                              defaultValue: 'All Plans',
                              selectedValue: selectedActiveLabel,
                              values: activeOptions,
                              onChanged: (value) {
                                if (value == null ||
                                    value == 'All Plans') {
                                  provider.selectActive(null);
                                } else if (value == 'Active Only') {
                                  provider.selectActive(true);
                                } else {
                                  provider.selectActive(false);
                                }
                              },
                            ),

                            const Divider(height: 40),

                            if (provider.selectedCompanyId != null)
                              Align(
                                alignment:
                                    AlignmentDirectional.centerEnd,
                                child: ElevatedButton(
                                  onPressed: () {
                                    provider.selectAsset(null);
                                    provider.selectStatus(null);
                                    provider.selectActive(null);
                                    provider.selectCompany(provider
                                        .companies.firstOrNull?.id);
                                    _filterAssetSearchController
                                        .clear();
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

  Widget _noCompanyView() {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            'No Company Selected.\nSelect a company from filters to load maintenance plans.',
            style: Theme.of(context)
                .textTheme
                .bodyMedium
                ?.copyWith(fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }

  Widget _emptyView(AssetMaintenancePlanProvider provider) {
    final isFiltered = provider.selectedAssetId != null ||
        provider.selectedStatus != null ||
        provider.selectedActive != null ||
        _searchController.text.isNotEmpty;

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
                      : Icons.engineering_outlined,
                  size: 60),
              const SizedBox(height: 12),
              Text(
                isFiltered
                    ? 'No Results Found'
                    : 'No Maintenance Plans Found',
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                isFiltered
                    ? 'Try adjusting your filters.'
                    : 'No maintenance plans for the selected company.',
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              if (!isFiltered && provider.hasCreatePermission) ...[
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => _openCreateModal(context),
                  icon: const Icon(Icons.add),
                  label: const Text('Create Maintenance Plan'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ── Status Helpers ────────────────────────────────────────────────────────────

Color _statusColor(String statusKey) {
  switch (statusKey) {
    case 'ON_TRACK':
      return Colors.green;
    case 'DUE':
      return Colors.orange;
    case 'OVERDUE':
      return AppTheme.dangerColor;
    case 'INACTIVE':
      return Colors.grey;
    default:
      return Colors.grey;
  }
}

String _statusLabel(String statusKey, Map<String, String> labels) {
  return labels[statusKey] ?? statusKey;
}

// ── Public Reusable: List Card ────────────────────────────────────────────────

class AssetMaintenancePlanListCard extends StatelessWidget {
  final AssetMaintenancePlanListItem item;
  final Map<String, String> statusLabels;
  final bool hasDeletePermission;
  final bool hasAuditViewPermission;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;
  final VoidCallback? onViewHistory;

  const AssetMaintenancePlanListCard({
    super.key,
    required this.item,
    this.statusLabels = const {},
    this.hasDeletePermission = false,
    this.hasAuditViewPermission = false,
    this.onTap,
    this.onDelete,
    this.onViewHistory,
  });

  @override
  Widget build(BuildContext context) {
    final canShowMenu = (hasDeletePermission && onDelete != null) ||
        (hasAuditViewPermission && onViewHistory != null);

    return InkWell(
      onTap: onTap,
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Padding(
                    padding:
                        const EdgeInsets.fromLTRB(12, 12, 12, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.start,
                          children: [
                            Text(
                              item.name,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                      fontWeight: FontWeight.bold),
                            ),
                            GenericChip(
                              label: item.active ? 'Active' : 'Inactive',
                              color: item.active ? Colors.green : Colors.grey,
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${item.assetName} (${item.assetCode})',
                          style:
                              Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ),
                if (canShowMenu)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: PopupMenuButton(
                      itemBuilder: (context) => [
                        if (hasDeletePermission && onDelete != null)
                          PopupMenuItem(
                            onTap: onDelete,
                            child: const Text('Delete'),
                          ),
                        if (hasAuditViewPermission &&
                            onViewHistory != null)
                          PopupMenuItem(
                            onTap: onViewHistory,
                            child: const Text('View History'),
                          ),
                      ],
                    ),
                  ),
              ],
            ),

            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: ShapeDecoration(
                shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(8)),
                color: Theme.of(context)
                    .colorScheme
                    .surfaceContainerHighest
                    .withAlpha(120),
              ),
              child: Wrap(
                spacing: 24,
                children: [
                  TitleValueText(
                    title: 'Interval:',
                    value: item.intervalDays != null ? '${item.intervalDays} days'
                        : item.intervalHours != null ? '${item.intervalHours!.toStringAsFixed(3)} hours'
                        : 'N/A',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  if (item.nextDueDate != null)...[
                    TitleValueText(
                      title: 'Next Due:',
                      value: dateFormat('dd MMM yyyy')
                          .format(item.nextDueDate!),
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                  ],
                  if (item.nextDueHours != null)...[
                    TitleValueText(
                      title: 'Next Due Hours:',
                      value: item.nextDueHours!.toStringAsFixed(3),
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                  ],
                  if (item.lastServiceDate != null)...[
                    TitleValueText(
                      title: 'Last Service:',
                      value: dateFormat('dd MMM yyyy')
                          .format(item.lastServiceDate!),
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                  ],
                  if (item.lastServiceHourMeter != null)...[
                    TitleValueText(
                      title: 'Last Service Hour Meter:',
                      value: item.lastServiceHourMeter!.toStringAsFixed(3),
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Public Reusable: Modal ────────────────────────────────────────────────────

enum AssetMaintenancePlanModalMode { create, view }

class AssetMaintenancePlanModal extends StatefulWidget {
  final AssetMaintenancePlanModalMode mode;
  final String? initialCompanyId;
  final int? itemId;
  final Future<AssetMaintenancePlanDetail> Function(int id)? fetchById;
  final bool canEdit;
  final Future<AssetMaintenancePlanUtils> Function({String? companyId}) fetchUtils;
  final Future<void> Function(Map<String, dynamic> data)? onCreate;
  final Future<void> Function(int id, Map<String, dynamic> data)? onUpdate;

  const AssetMaintenancePlanModal({
    super.key,
    required this.mode,
    this.initialCompanyId,
    this.itemId,
    this.fetchById,
    this.canEdit = false,
    required this.fetchUtils,
    this.onCreate,
    this.onUpdate,
  });

  @override
  State<AssetMaintenancePlanModal> createState() =>
      _AssetMaintenancePlanModalState();
}

class _AssetMaintenancePlanModalState
    extends State<AssetMaintenancePlanModal> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _intervalDaysController = TextEditingController();
  final _intervalHoursController = TextEditingController();
  final _lastServiceDateController = TextEditingController();
  final _lastServiceHourMeterController = TextEditingController();
  final _assetDisplayController = TextEditingController();
  final _assetSearchController = TextEditingController();

  bool _isEditMode = false;
  bool _loadingUtils = false;
  bool _loadingDetail = false;
  bool _submitting = false;
  String? _loadError;

  AssetMaintenancePlanUtils? _utils;
  AssetMaintenancePlanDetail? _detail;

  String? _selectedCompanyId;
  int? _selectedAssetId;
  DateTime? _selectedLastServiceDate;
  bool _activeValue = true;

  bool get _isCreate =>
      widget.mode == AssetMaintenancePlanModalMode.create;
  bool get _isViewOnly =>
      widget.mode == AssetMaintenancePlanModalMode.view && !_isEditMode;

  List<AssetMaintenancePlanUtilsAsset> get _assets =>
      _utils?.assets ?? [];

  @override
  void initState() {
    super.initState();
    _selectedCompanyId = widget.initialCompanyId;
    WidgetsBinding.instance
        .addPostFrameCallback((_) => _loadInitialData());
  }

  @override
  void dispose() {
    _nameController.dispose();
    _intervalDaysController.dispose();
    _intervalHoursController.dispose();
    _lastServiceDateController.dispose();
    _lastServiceHourMeterController.dispose();
    _assetDisplayController.dispose();
    _assetSearchController.dispose();
    super.dispose();
  }

  Future<void> _loadInitialData() async {
    if (!mounted) return;
    setState(() {
      _loadingUtils = true;
      _loadingDetail =
          widget.mode == AssetMaintenancePlanModalMode.view;
      _loadError = null;
    });

    try {
      final utils =
          await widget.fetchUtils(companyId: _selectedCompanyId);
      if (!mounted) return;

      setState(() {
        _utils = utils;
        if (_selectedCompanyId == null && utils.companies.isNotEmpty) {
          _selectedCompanyId = utils.companies.first.id;
        }
        _loadingUtils = false;
      });

      if (widget.mode == AssetMaintenancePlanModalMode.view &&
          widget.itemId != null &&
          widget.fetchById != null) {
        final detail = await widget.fetchById!(widget.itemId!);
        if (!mounted) return;
        setState(() {
          _detail = detail;
          _loadingDetail = false;
        });
      } else {
        if (!mounted) return;
        setState(() => _loadingDetail = false);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingUtils = false;
        _loadingDetail = false;
        _loadError = 'Failed to load data. Please try again.';
      });
    }
  }

  void _enterEditMode() {
    if (_detail == null) return;
    setState(() {
      _isEditMode = true;
      _nameController.text = _detail!.name;
      _intervalDaysController.text =
          _detail!.intervalDays?.toString() ?? '';
      _intervalHoursController.text =
          _detail!.intervalHours?.toStringAsFixed(3) ?? '';
      _selectedLastServiceDate = _detail!.lastServiceDate;
      _lastServiceDateController.text = _detail!.lastServiceDate != null
          ? DateFormat('dd-MM-yyyy').format(_detail!.lastServiceDate!)
          : '';
      _lastServiceHourMeterController.text =
          _detail!.lastServiceHourMeter != null
              ? _detail!.lastServiceHourMeter!.toStringAsFixed(3)
              : '';
      _activeValue = _detail!.active;
      _assetDisplayController.text = "${_detail?.assetName ?? 'N/A'} (${_detail?.assetCode ?? 'N/A'})";
    });
  }

  static String _formatDateParam(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  Map<String, dynamic> _buildCreatePayload() {
    return {
      'asset': _selectedAssetId,
      'name': _nameController.text.trim(),
      if (_intervalDaysController.text.trim().isNotEmpty)
        'interval_days': int.parse(_intervalDaysController.text.trim()),
      if (_intervalHoursController.text.trim().isNotEmpty)
        'interval_hours': double.parse(_intervalHoursController.text.trim()),
      if (_selectedLastServiceDate != null)
        'last_service_date': _formatDateParam(_selectedLastServiceDate!),
      if (_lastServiceHourMeterController.text.trim().isNotEmpty)
        'last_service_hour_meter':
            double.parse(_lastServiceHourMeterController.text.trim()),
      'active': _activeValue,
    };
  }

  Map<String, dynamic> _buildUpdatePayload() {
    return {
      'name': _nameController.text.trim(),
      if (_intervalDaysController.text.trim().isNotEmpty)
        'interval_days': int.parse(_intervalDaysController.text.trim()),
      'last_service_date': _selectedLastServiceDate != null
          ? _formatDateParam(_selectedLastServiceDate!)
          : null,
      'last_service_hour_meter':
          _lastServiceHourMeterController.text.trim().isNotEmpty
              ? double.parse(
                  _lastServiceHourMeterController.text.trim())
              : null,
      'active': _activeValue,
    };
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    if (_isCreate && _selectedAssetId == null) {
      CustomToast.showToast('Please select an asset',
          type: ToastType.warning);
      return;
    }

    if ((_intervalDaysController.text.isNotEmpty && _intervalHoursController.text.isNotEmpty)
      || (_intervalDaysController.text.isEmpty && _intervalHoursController.text.isEmpty)) {
      CustomToast.showToast('Please enter either interval days or interval hours, but not both',
          type: ToastType.warning);
      return;
    }

    setState(() => _submitting = true);
    try {
      if (_isCreate) {
        await widget.onCreate?.call(_buildCreatePayload());
      } else if (_isEditMode && _detail != null) {
        await widget.onUpdate?.call(_detail!.id, _buildUpdatePayload());
        if (!mounted) return;
        setState(() => _isEditMode = false);
        await _reloadDetail();
      }
      if (mounted && _isCreate) Navigator.pop(context);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _reloadDetail() async {
    if (widget.itemId == null || widget.fetchById == null) return;
    setState(() => _loadingDetail = true);
    try {
      final detail = await widget.fetchById!(widget.itemId!);
      if (mounted) {
        setState(() {
          _detail = detail;
          _loadingDetail = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingDetail = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsetsGeometry.symmetric(
            horizontal: 16, vertical: 8),
        child: Form(
          key: _formKey,
          child: CustomScrollView(
            slivers: [
              ModalHeaderSliverAppBar(
                icon: _isCreate
                    ? Icons.add_circle_outline_rounded
                    : _isEditMode
                        ? Icons.edit_outlined
                        : Icons.engineering_outlined,
                title: _isCreate
                    ? 'Create Maintenance Plan'
                    : _isEditMode
                        ? 'Edit Maintenance Plan'
                        : 'Maintenance Plan Details',
                onClose: () => Navigator.pop(context),
              ),

              if (_loadingUtils || _loadingDetail) ...[
                const SliverPadding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  sliver: SliverToBoxAdapter(
                    child: FiltersListSkeletonLoader(itemCount: 6),
                  ),
                ),
              ] else if (_loadError != null) ...[
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 12,
                      children: [
                        Text(_loadError!, textAlign: TextAlign.center),
                        ElevatedButton(
                          onPressed: _loadInitialData,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                ),
              ] else if (_isViewOnly) ...[
                _buildDetailView(context),
              ] else ...[
                _buildFormBody(context),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _detailRow(BuildContext context,
      {required String label, required Widget value}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 16,
      children: [
        Expanded(
          flex: 3,
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color:
                      Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
        ),
        Expanded(
          flex: 4,
          child:
              Align(alignment: Alignment.centerLeft, child: value),
        ),
      ],
    );
  }

  Widget _buildDetailView(BuildContext context) {
    final detail = _detail;
    if (detail == null) {
      return const SliverFillRemaining(
        hasScrollBody: false,
        child: Center(child: Text('No data available')),
      );
    }

    final labelStyle = Theme.of(context).textTheme.bodyMedium;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final boldStyle =
        labelStyle?.copyWith(fontWeight: FontWeight.bold);
    // The detail may carry the status's label or its key.
    final statusKey =
        _utils?.statuses.entries.where((e) => e.value == detail.status).firstOrNull?.key ?? detail.status;
    final statusColor = _statusColor(statusKey);

    return SliverPadding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      sliver: SliverList.list(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(
                vertical: 16, horizontal: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                _detailRow(
                  context,
                  label: 'Asset Code',
                  value: GenericChip(
                    label: detail.assetCode,
                    color: isDark
                        ? AppTheme.secondaryColor
                            .toMaterialColor
                            .shade700
                        : AppTheme.secondaryColor,
                  ),
                ),

                _detailRow(
                  context,
                  label: 'Asset Name',
                  value: Text(detail.assetName, style: labelStyle),
                ),

                _detailRow(
                  context,
                  label: 'Plan Name',
                  value: Text(detail.name, style: boldStyle),
                ),

                _detailRow(
                  context,
                  label: 'Status',
                  value: GenericChip(
                    label: _statusLabel(
                        statusKey,
                        _utils?.statuses ?? {
                          'ON_TRACK': 'On Track',
                          'DUE': 'Due',
                          'OVERDUE': 'Overdue',
                          'INACTIVE': 'Inactive',
                        }),
                    color: isDark
                        ? statusColor.withAlpha(160)
                        : statusColor,
                  ),
                ),

                _detailRow(
                  context,
                  label: 'Active',
                  value: Text(
                    detail.active ? 'Yes' : 'No',
                    style: labelStyle?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: detail.active
                          ? Colors.green
                          : Colors.red,
                    ),
                  ),
                ),

                _detailRow(
                  context,
                  label: 'Interval Days',
                  value: Text(
                    detail.intervalDays != null
                        ? '${detail.intervalDays} days'
                        : 'N/A',
                    style: labelStyle,
                  ),
                ),

                _detailRow(
                  context,
                  label: 'Interval Hours',
                  value: Text(
                    detail.intervalHours != null
                        ? '${detail.intervalHours!.toStringAsFixed(3)} hrs'
                        : 'N/A',
                    style: labelStyle,
                  ),
                ),

                _detailRow(
                  context,
                  label: 'Last Service Date',
                  value: Text(
                    detail.lastServiceDate != null
                        ? dateFormat('dd MMM yyyy')
                            .format(detail.lastServiceDate!)
                        : 'N/A',
                    style: labelStyle,
                  ),
                ),

                _detailRow(
                  context,
                  label: 'Last Service Hours',
                  value: Text(
                    detail.lastServiceHourMeter != null
                        ? detail.lastServiceHourMeter!
                            .toStringAsFixed(3)
                        : 'N/A',
                    style: labelStyle,
                  ),
                ),

                _detailRow(
                  context,
                  label: 'Next Due Date',
                  value: Text(
                    detail.nextDueDate != null
                        ? dateFormat('dd MMM yyyy')
                            .format(detail.nextDueDate!)
                        : 'N/A',
                    style: labelStyle,
                  ),
                ),

                _detailRow(
                  context,
                  label: 'Next Due Hours',
                  value: Text(
                    detail.nextDueHours != null
                        ? '${detail.nextDueHours!.toStringAsFixed(3)} hrs'
                        : 'N/A',
                    style: labelStyle,
                  ),
                ),

                _detailRow(
                  context,
                  label: 'Created At',
                  value: Text(
                    dateFormat('dd MMM yyyy, hh:mm a')
                        .format(detail.createdAt.toLocal()),
                    style: labelStyle,
                  ),
                ),

                _detailRow(
                  context,
                  label: 'Updated At',
                  value: Text(
                    dateFormat('dd MMM yyyy, hh:mm a')
                        .format(detail.updatedAt.toLocal()),
                    style: labelStyle,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          if (widget.canEdit)
            ElevatedButton.icon(
              onPressed: _enterEditMode,
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Edit'),
            ),

          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _buildFormBody(BuildContext context) {
    final assetValues = _assets.map((a) => a.displayLabel).toList();
    final selectedAssetLabel = _assets
        .where((a) => a.id == _selectedAssetId)
        .map((a) => a.displayLabel)
        .firstOrNull;

    return SliverPadding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      sliver: SliverList.list(
        children: [
          // Asset (create only)
          if (_isCreate) ...[
            SearchableDropdown(
              isDense: false,
              isRequired: true,
              enabled: !_loadingUtils,
              isLoading: _loadingUtils,
              label: 'Asset',
              icon: Icons.precision_manufacturing_outlined,
              values: assetValues,
              defaultValue: assetValues.isEmpty
                  ? 'No assets available'
                  : 'Select Asset',
              selectedValue: selectedAssetLabel,
              searchController: _assetSearchController,
              onChanged: (val) {
                if (val == null) {
                  setState(() => _selectedAssetId = null);
                  _assetSearchController.clear();
                  return;
                }
                final match =
                    _assets.where((a) => a.displayLabel == val).firstOrNull;
                setState(() => _selectedAssetId = match?.id);
                _assetSearchController.clear();
              },
            ),
            const SizedBox(height: 16),
          ] else if (_isEditMode) ...[
            CustomTextFormField(
              controller: _assetDisplayController,
              label: 'Asset',
              isReadOnly: true,
              enabled: false,
              maxLines: 1,
            ),
            const SizedBox(height: 16),
          ],

          // Plan Name
          CustomTextFormField(
            controller: _nameController,
            label: 'Maintenance Plan Name',
            hint: 'e.g: Komatsu Excavator Service A',
            isRequired: true,
            validator: (v) =>
                (v == null || v.trim().isEmpty)
                    ? 'Plan name is required'
                    : null,
            maxLines: 1,
          ),
          const SizedBox(height: 16),

          // Interval Days
          CustomTextFormField(
            controller: _intervalDaysController,
            label: 'Interval (Days)',
            hint: 'e.g: 30',
            enabled: _intervalHoursController.text.trim().isEmpty,
            textInputType: TextInputType.number,
            inputFormatters: [InputFormatting.digitsOnly],
            onChanged: (v) {
              setState(() => _intervalHoursController.text = '');
            },
            validator: (v) {
              if (v != null && v.trim().isEmpty) {
                return null;
              }
              else if (v != null && int.tryParse(v) == null) {
                return 'Enter a valid number';
              }
              return null;
            },
            maxLines: 1,
          ),
          const SizedBox(height: 16),

          // Interval Hours (create only — immutable after creation)
          // if (_isCreate) ...[
            CustomTextFormField(
              controller: _intervalHoursController,
              label: 'Interval (Hours)',
              hint: 'e.g: 250.0',
              isReadOnly: !_isCreate,
              enabled: _isCreate && _intervalDaysController.text.trim().isEmpty,
              textInputType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [InputFormatting.toDecimalPlaces(decimalPlaces: 3)],
              onChanged: (v) {
                setState(() => _intervalDaysController.text = '');
              },
              validator: (v) {
                if (v != null && v.trim().isEmpty) {
                  return null;
                }
                else if (v != null && double.tryParse(v) == null) {
                  return 'Enter a valid number';
                }
                return null;
              },
              maxLines: 1,
            ),
            const SizedBox(height: 16),
          // ],

          // Last Service Date
          CustomTextFormField(
            controller: _lastServiceDateController,
            label: 'Last Service Date',
            hint: 'dd-MM-yyyy',
            isReadOnly: true,
            suffix: _selectedLastServiceDate != null
                ? IconButton(
                    icon: const Icon(Icons.close_rounded, size: 18),
                    onPressed: () {
                      _lastServiceDateController.clear();
                      setState(
                          () => _selectedLastServiceDate = null);
                    },
                  )
                : null,
            suffixIcon:
                const Icon(Icons.calendar_today_outlined, size: 18),
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate:
                    _selectedLastServiceDate ?? DateTime.now(),
                firstDate: DateTime(2000),
                lastDate: DateTime(2100),
              );
              if (picked != null && context.mounted) {
                _lastServiceDateController.text =
                    dateFormat('dd-MM-yyyy').format(picked);
                setState(() => _selectedLastServiceDate = picked);
              }
            },
            maxLines: 1,
          ),
          const SizedBox(height: 16),

          // Last Service Hour Meter
          CustomTextFormField(
            controller: _lastServiceHourMeterController,
            label: 'Last Service Hour Meter (hrs)',
            hint: 'e.g: 123.400',
            textInputType:
                const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [InputFormatting.toDecimalPlaces(decimalPlaces: 3)],
            validator: (v) {
              if (v != null &&
                  v.isNotEmpty &&
                  double.tryParse(v) == null) {
                return 'Enter a valid number';
              }
              return null;
            },
            maxLines: 1,
          ),
          const SizedBox(height: 16),

          // Active toggle
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Active Plan'),
            // dense: true,
            subtitle: Text(
              _activeValue
                  ? 'This plan is active'
                  : 'This plan is inactive',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            value: _activeValue,
            onChanged: (val) => setState(() => _activeValue = val),
          ),

          const SizedBox(height: 24),

          Row(
            children: [
              if (_isEditMode) ...[
                Expanded(
                  child: OutlinedButton(
                    onPressed: _submitting
                        ? null
                        : () => setState(() {
                              _isEditMode = false;
                              _nameController.clear();
                              _intervalDaysController.clear();
                              _lastServiceDateController.clear();
                              _lastServiceHourMeterController
                                  .clear();
                              _selectedLastServiceDate = null;
                              _activeValue = _detail?.active ?? true;
                            }),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _submitting ? null : _submit,
                  icon: _submitting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2),
                        )
                      : const Icon(Icons.save_rounded),
                  label:
                      Text(_isCreate ? 'Create' : 'Save Changes'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}
