import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:nexora/models/assetManagement/asset_fuel_log_models.dart';
import 'package:nexora/providers/assetManagementProviders/asset_fuel_log_provider.dart';
import 'package:nexora/screens/app_shell.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:nexora/widgets/filters/search_filter_dropdown.dart';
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
import '../../utils/color_utils.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/outlined_cards.dart';
import '../../widgets/dialogs/confirmation_dialogs.dart';
import '../../widgets/forms/custom_text_form_field.dart';

// ── Main Screen ───────────────────────────────────────────────────────────────

class AssetFuelLogScreen extends StatefulWidget {
  const AssetFuelLogScreen({super.key});

  @override
  State<AssetFuelLogScreen> createState() => _AssetFuelLogScreenState();
}

class _AssetFuelLogScreenState extends State<AssetFuelLogScreen> {
  final _jumpController = TextEditingController();
  final _searchController = TextEditingController();
  final _dateFromController = TextEditingController();
  final _dateToController = TextEditingController();
  final _filterAssetSearchController = TextEditingController();
  Timer? _searchDebounce;

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<AssetFuelLogProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<AssetFuelLogProvider>().clearSearch();
  }

  Future<void> _refresh() async {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    final provider = context.read<AssetFuelLogProvider>();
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
      builder: (context) => Consumer<AssetFuelLogProvider>(
        builder: (context, provider, _) => AuditHistoryModal(
          fetchHistory: () => provider.fetchModelHistory(),
          modelHistory: provider.modelHistory,
          status: provider.modelHistoryStatus,
          error: provider.modelHistoryError,
        ),
      ),
    );
  }

  void _openCreateModal(BuildContext context) {
    final provider = context.read<AssetFuelLogProvider>();
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (_) => AssetFuelLogModal(
        mode: AssetFuelLogModalMode.create,
        initialCompanyId: provider.selectedCompanyId,
        fetchUtils: provider.fetchUtilsForModal,
        onCreate: (data) async {
          await provider.createLog(data);
        },
      ),
    );
  }

  void _openViewModal(BuildContext context, int id) {
    final provider = context.read<AssetFuelLogProvider>();
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (_) => AssetFuelLogModal(
        mode: AssetFuelLogModalMode.view,
        itemId: id,
        fetchUtils: provider.fetchUtilsForModal,
        initialCompanyId: provider.selectedCompanyId,
        fetchById: (pk) => provider.fetchDetailById(pk.toString()),
        canEdit: provider.hasEditPermission,
        fuelTypeMap: provider.fuelTypes,
        fuelUnitMap: provider.fuelUnits,
        onUpdate: (pk, data) async {
          await provider.updateLog(pk.toString(), data);
        },
      ),
    );
  }

  void _openHistoryModal(BuildContext context, int id) {
    final provider = context.read<AssetFuelLogProvider>();
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) => Consumer<AssetFuelLogProvider>(
        builder: (context, p, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () => provider.fetchHistoryById(id: id.toString(), force: true),
          title: 'Fuel Log History',
          moduleHeaderWidget: _historyHeader(context, p.historyById?.moduleData),
          data: p.historyById,
          status: p.historyByIdStatus,
          error: p.historyByIdError,
        ),
      ),
    );
  }

  Widget _historyHeader(BuildContext context, AssetFuelLogHistoryData? data) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        if (data?.fuelType != null)
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              GenericChip(
                label: "Slip # ${data!.slipNo}",
                color: Colors.blueGrey,
              ),
              GenericChip(
                label: data.fuelType!,
                color: Theme.of(context).brightness == Brightness.dark
                    ? AppTheme.secondaryColor.toMaterialColor.shade700
                    : AppTheme.secondaryColor,
              ),
            ],
          ),
        Text(
          data?.assetName ?? 'N/A',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
      ],
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final provider = context.read<AssetFuelLogProvider>();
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
    _dateFromController.dispose();
    _dateToController.dispose();
    _filterAssetSearchController.dispose();
    _searchDebounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AssetFuelLogProvider>();

    return AppShell(
      currentRoute: AppRoutes.assetFuelLog,
      endDrawer: _buildFilters(),
      bottomNavBar: provider.items.isNotEmpty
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
          : provider.items.isNotEmpty && provider.listStatus == DataUiStatus.loaded
              ? provider.hasCreatePermission || provider.hasAuditViewModelPermission
                  ? ExpandableFab(
                      distance: 112,
                      children: [
                        if (provider.hasAuditViewModelPermission)
                          ActionButton(
                            onPressed: () => _openModelHistoryModal(context),
                            icon: Icons.history_rounded,
                            color: AppTheme.secondaryColor,
                            tooltip: 'View Fuel Log History',
                          ),
                        if (provider.hasCreatePermission)
                          ActionButton(
                            onPressed: () => _openCreateModal(context),
                            icon: Icons.add_rounded,
                            color: AppTheme.primaryColor,
                            tooltip: 'Create Fuel Log',
                          ),
                      ],
                    )
                  : null
              : provider.hasCreatePermission && provider.selectedCompanyId != null
                  ? FloatingActionButton(
                      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
                      onPressed: () => _openCreateModal(context),
                      tooltip: 'Create Fuel Log',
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
                title: 'Asset Fuel Logs',
                subtitle: provider.selectedCompany?.companyName,
                actions: [
                  IconButton(
                    tooltip: 'Filters',
                    onPressed: () => Scaffold.of(context).openEndDrawer(),
                    icon: const Icon(Icons.filter_alt_rounded),
                  ),
                ],
                appBarBottomWidget: PreferredSize(
                  preferredSize: const Size.fromHeight(kToolbarHeight + 6),
                  child: Padding(
                    padding: const EdgeInsets.only(left: 16, right: 16, bottom: 8, top: 6),
                    child: CustomTextFormField(
                      controller: _searchController,
                      hint: 'Search asset name, fuel type, slip no...',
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
              ),

              if (!provider.hasViewPermission) ...[
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: NoPermissionDialog(
                    requiredPermission: PermissionCheckRequest(
                      PermissionFeature.assetFuelLog,
                      PermissionAction.view,
                    ),
                  ),
                ),
              ] else if (provider.listStatus == DataUiStatus.loading ||
                  provider.utilsStatus == DataUiStatus.loading) ...[
                const SliverFillRemaining(child: GenericSkeletonLoader(itemCount: 7, itemHeight: 110)),
              ] else if (provider.listStatus == DataUiStatus.error) ...[
                SliverFillRemaining(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(provider.listError ?? 'Failed to load fuel logs'),
                    ),
                  ),
                ),
              ] else if (provider.selectedCompanyId == null) ...[
                _noCompanyView(),
              ] else if (provider.listStatus == DataUiStatus.empty) ...[
                _emptyView(provider),
              ] else if (provider.listStatus == DataUiStatus.initial) ...[
                const SliverToBoxAdapter(child: SizedBox.shrink()),
              ] else ...[
                SliverToBoxAdapter(
                  child: _buildKpiTiles(context, provider),
                ),
                SliverPadding(
                  padding: const EdgeInsets.only(bottom: 64),
                  sliver: SliverList.builder(
                    itemCount: provider.items.length,
                    itemBuilder: (context, index) {
                      final item = provider.items[index];
                      return AssetFuelLogListCard(
                        item: item,
                        fuelTypeMap: provider.fuelTypes,
                        fuelUnitMap: provider.fuelUnits,
                        hasDeletePermission: provider.hasDeletePermission,
                        hasAuditViewPermission: provider.hasAuditViewPermission,
                        onTap: () => _openViewModal(context, item.id),
                        onDelete: provider.hasDeletePermission && item.canDelete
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

  Widget _buildKpiTiles(BuildContext context, AssetFuelLogProvider provider) {
    final fmt = NumberFormat.currency(decimalDigits: 3, symbol: "");

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Row(
        children: [
          Expanded(
            child: _kpiTile(
              context,
              label: 'Grand Total Cost',
              value: fmt.format(provider.grandTotalCost),
              color: AppTheme.primaryColor,
              icon: Icons.account_balance_wallet_outlined,
            )
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _kpiTile(
              context,
              label: 'Filtered Total Cost',
              value: fmt.format(provider.filteredTotalCost),
              color: Colors.teal,
              icon: Icons.payments_outlined,
            )
          ),
        ],
      ),
    );
  }

  Widget _kpiTile(BuildContext context,
      {required String label, required String value, required IconData icon, required Color color}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: color.withAlpha(60)),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withAlpha(30),
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              color: color,
              size: 24,
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.grey.shade300 : Colors.grey.shade700,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _confirmDelete(BuildContext context, AssetFuelLogListItem item, AssetFuelLogProvider provider) {
    showDialog(
      context: context,
      builder: (context) => DeleteDialog(
        title: 'Delete Fuel Log',
        subtitle: 'Are you sure you want to delete this fuel log?',
        content: Text(
          'Fuel entry (Slip #${item.slipNo}) of value ${item.totalCost} for ${item.assetName} (${item.assetCode})',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        isIrreversible: true,
        onDelete: () {
          provider.deleteLog(item.id.toString());
          if (!context.mounted) return;
          Navigator.pop(context);
        },
      ),
    );
  }

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final filterWidth = constraints.maxWidth > 600 ? 300.0 : constraints.maxWidth;
        return Consumer<AssetFuelLogProvider>(
          builder: (context, provider, _) {
            final companyValues = provider.companies.map((c) => c.companyName).toList();
            final assetValues = provider.assets.map((a) => a.displayLabel).toList();
            final fuelTypeValues = provider.fuelTypes.values.toList();

            final selectedCompanyName = provider.selectedCompany?.companyName;
            final selectedAssetLabel = provider.assets
                .where((a) => a.id == provider.selectedAssetId)
                .map((a) => a.displayLabel)
                .firstOrNull;
            final selectedFuelTypeDisplay = provider.fuelTypes.entries
                .where((e) => e.key == provider.selectedFuelType)
                .map((e) => e.value)
                .firstOrNull;

            return ConstrainedBox(
              constraints: BoxConstraints(maxHeight: constraints.maxHeight, maxWidth: filterWidth),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DrawerHeader(
                    padding: const EdgeInsetsGeometry.only(top: 30),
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
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Column(
                        children: [
                          if (provider.utilsStatus == DataUiStatus.loading && provider.companies.isEmpty) ...[
                            const FiltersListSkeletonLoader(itemCount: 4),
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
                                if (value == null) {
                                  provider.selectCompany(null);
                                  return;
                                }
                                final match =
                                    provider.companies.where((c) => c.companyName == value).firstOrNull;
                                provider.selectCompany(match?.id);
                              },
                            ),

                            const SizedBox(height: 12),

                            SearchFilterDropdown(
                              isDense: false,
                              enabled: provider.selectedCompanyId != null,
                              isLoading: provider.utilsStatus == DataUiStatus.loading,
                              label: 'Asset',
                              icon: Icons.precision_manufacturing_outlined,
                              width: filterWidth,
                              searchController: _filterAssetSearchController,
                              defaultValue: 'All Assets',
                              selectedValue: selectedAssetLabel,
                              values: assetValues,
                              onChanged: (value) {
                                if (value == null) {
                                  provider.selectAsset(null);
                                  _filterAssetSearchController.clear();
                                  return;
                                }
                                final match =
                                    provider.assets.where((a) => a.displayLabel == value).firstOrNull;
                                provider.selectAsset(match?.id);
                                _filterAssetSearchController.clear();
                              },
                            ),

                            const SizedBox(height: 12),

                            SearchFilterDropdown(
                              isDense: false,
                              label: 'Fuel Type',
                              icon: Icons.local_gas_station_outlined,
                              width: filterWidth,
                              defaultValue: 'All Fuel Types',
                              selectedValue: selectedFuelTypeDisplay,
                              values: fuelTypeValues,
                              onChanged: (value) {
                                if (value == null) {
                                  provider.selectFuelType(null);
                                  return;
                                }
                                final match =
                                    provider.fuelTypes.entries.where((e) => e.value == value).firstOrNull;
                                provider.selectFuelType(match?.key);
                              },
                            ),

                            const SizedBox(height: 12),

                            CustomTextFormField(
                              controller: _dateFromController,
                              label: 'Date From',
                              hint: 'dd-MM-yyyy',
                              isReadOnly: true,
                              suffixIcon: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (provider.dateFrom != null)
                                    IconButton(
                                      icon: const Icon(Icons.close_rounded, size: 18),
                                      onPressed: () {
                                        _dateFromController.clear();
                                        provider.selectDateFrom(null);
                                      },
                                    ),
                                  const Icon(Icons.calendar_today_outlined, size: 18),
                                  const SizedBox(width: 8),
                                ],
                              ),
                              onTap: () async {
                                final picked = await showDatePicker(
                                  context: context,
                                  initialDate: provider.dateFrom ?? DateTime.now(),
                                  firstDate: DateTime(2000),
                                  lastDate: DateTime(2100),
                                );
                                if (picked != null && context.mounted) {
                                  _dateFromController.text = DateFormat('dd-MM-yyyy').format(picked);
                                  provider.selectDateFrom(picked);
                                }
                              },
                              maxLines: 1,
                            ),

                            const SizedBox(height: 12),

                            CustomTextFormField(
                              controller: _dateToController,
                              label: 'Date To',
                              hint: 'dd-MM-yyyy',
                              isReadOnly: true,
                              suffixIcon: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (provider.dateTo != null)
                                    IconButton(
                                      icon: const Icon(Icons.close_rounded, size: 18),
                                      onPressed: () {
                                        _dateToController.clear();
                                        provider.selectDateTo(null);
                                      },
                                    ),
                                  const Icon(Icons.calendar_today_outlined, size: 18),
                                  const SizedBox(width: 8),
                                ],
                              ),
                              onTap: () async {
                                final picked = await showDatePicker(
                                  context: context,
                                  initialDate: provider.dateTo ?? DateTime.now(),
                                  firstDate: DateTime(2000),
                                  lastDate: DateTime(2100),
                                );
                                if (picked != null && context.mounted) {
                                  _dateToController.text = DateFormat('dd-MM-yyyy').format(picked);
                                  provider.selectDateTo(picked);
                                }
                              },
                              maxLines: 1,
                            ),

                            const Divider(height: 40),

                            if (provider.selectedCompanyId != null)
                              Align(
                                alignment: AlignmentDirectional.centerEnd,
                                child: ElevatedButton(
                                  onPressed: () {
                                    provider.selectAsset(null);
                                    provider.selectFuelType(null);
                                    provider.selectDateFrom(null);
                                    provider.selectDateTo(null);
                                    provider.selectCompany(provider.companies.firstOrNull?.id);
                                    _dateFromController.clear();
                                    _dateToController.clear();
                                    _filterAssetSearchController.clear();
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
            'No Company Selected.\nSelect a company from filters to load fuel logs.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }

  Widget _emptyView(AssetFuelLogProvider provider) {
    final isFiltered = provider.selectedAssetId != null ||
        provider.selectedFuelType != null ||
        provider.dateFrom != null ||
        provider.dateTo != null ||
        _searchController.text.isNotEmpty;

    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(isFiltered ? Icons.search_off_rounded : Icons.local_gas_station_outlined, size: 60),
              const SizedBox(height: 12),
              Text(
                isFiltered ? 'No Results Found' : 'No Fuel Logs Found',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                isFiltered
                    ? 'Try adjusting your filters.'
                    : 'No fuel logs for the selected company.',
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              if (!isFiltered && provider.hasCreatePermission) ...[
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => _openCreateModal(context),
                  icon: const Icon(Icons.add),
                  label: const Text('Create Fuel Log'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ── Public Reusable: List Card ────────────────────────────────────────────────

class AssetFuelLogListCard extends StatelessWidget {
  final AssetFuelLogListItem item;
  final Map<String, String> fuelTypeMap;
  final Map<String, String> fuelUnitMap;
  final bool hasDeletePermission;
  final bool hasAuditViewPermission;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;
  final VoidCallback? onViewHistory;

  const AssetFuelLogListCard({
    super.key,
    required this.item,
    required this.fuelTypeMap,
    required this.fuelUnitMap,
    this.hasDeletePermission = false,
    this.hasAuditViewPermission = false,
    this.onTap,
    this.onDelete,
    this.onViewHistory,
  });

  @override
  Widget build(BuildContext context) {
    final canShowMenu = (hasDeletePermission && item.canDelete && onDelete != null) ||
        (hasAuditViewPermission && onViewHistory != null);
    final fmt = NumberFormat.currency(decimalDigits: 3, symbol: "");
    final isDark = Theme.of(context).brightness == Brightness.dark;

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
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          alignment: WrapAlignment.spaceBetween,
                          children: [
                            GenericChip(
                              label: "Slip # ${item.slipNo}",
                              color: Colors.blueGrey,
                            ),
                            GenericChip(
                              label: fuelTypeMap[item.fuelType] ?? item.fuelType,
                              color: Theme.of(context).brightness == Brightness.dark
                                  ? AppTheme.secondaryColor.toMaterialColor.shade700
                                  : AppTheme.secondaryColor,
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          "${item.assetName} (${item.assetCode})",
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ),
                if (canShowMenu)...[
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: PopupMenuButton(
                      itemBuilder: (context) => [
                        if (hasDeletePermission && item.canDelete && onDelete != null)
                          PopupMenuItem(
                            onTap: onDelete,
                            child: const Text('Delete'),
                          ),
                        if (hasAuditViewPermission && onViewHistory != null)
                          PopupMenuItem(
                            onTap: onViewHistory,
                            child: const Text('View History'),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),

            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(12, 4, 12, 12),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: ShapeDecoration(
                shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(8)),
                color: Theme.of(context).colorScheme.surfaceContainerHighest.withAlpha(120),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 24,
                    // runSpacing: 4,
                    children: [
                      TitleValueText(
                          title: 'Fuel Date',
                          value: DateFormat('dd MMM yyyy').format(item.fuelDate),
                          style: Theme.of(context).textTheme.labelLarge
                      ),

                      TitleValueText(
                        title: 'Quantity:',
                        value: fmt.format(item.quantity),
                        style: Theme.of(context).textTheme.labelLarge
                      ),

                      TitleValueText(
                        title: 'Rate/Unit:',
                        value: fmt.format(item.ratePerUnit),
                        style: Theme.of(context).textTheme.labelLarge
                      ),

                      TitleValueText(
                        title: 'Total Cost:',
                        value: fmt.format(item.totalCost),
                        style: Theme.of(context).textTheme.labelLarge
                      ),
                    ],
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

// ── Public Reusable: Modal ────────────────────────────────────────────────────

enum AssetFuelLogModalMode { create, view }

class AssetFuelLogModal extends StatefulWidget {
  final AssetFuelLogModalMode mode;
  final String? initialCompanyId;
  final int? initialAssetId;
  final int? itemId;
  final Future<AssetFuelLogDetail> Function(int id)? fetchById;
  final Map<String, String> fuelTypeMap;
  final Map<String, String> fuelUnitMap;
  final bool canEdit;
  final Future<AssetFuelLogUtils> Function(String? companyId) fetchUtils;
  final Future<void> Function(Map<String, dynamic> data)? onCreate;
  final Future<void> Function(int id, Map<String, dynamic> data)? onUpdate;

  const AssetFuelLogModal({
    super.key,
    required this.mode,
    this.initialCompanyId,
    this.initialAssetId,
    this.itemId,
    this.fetchById,
    this.fuelTypeMap = const {},
    this.fuelUnitMap = const {},
    this.canEdit = false,
    required this.fetchUtils,
    this.onCreate,
    this.onUpdate,
  });

  @override
  State<AssetFuelLogModal> createState() => _AssetFuelLogModalState();
}

class _AssetFuelLogModalState extends State<AssetFuelLogModal> {
  final _formKey = GlobalKey<FormState>();
  final _quantityController = TextEditingController();
  final _ratePerUnitController = TextEditingController();
  final _slipNoController = TextEditingController();
  final _notesController = TextEditingController();
  final _assetSearchController = TextEditingController();
  final _fuelDateController = TextEditingController();

  bool _isEditMode = false;
  bool _loadingUtils = false;
  bool _loadingDetail = false;
  bool _submitting = false;
  String? _loadError;

  AssetFuelLogUtils? _utils;
  AssetFuelLogDetail? _detail;

  String? _selectedCompanyId;
  int? _selectedAssetId;
  String? _selectedFuelType;
  String? _selectedUnit;
  String? _selectedSupplierId;
  DateTime? _selectedFuelDate;

  bool get _isCreate => widget.mode == AssetFuelLogModalMode.create;
  bool get _isViewOnly => widget.mode == AssetFuelLogModalMode.view && !_isEditMode;

  List<AssetFuelLogUtilsAsset> get _assets => _utils?.assets ?? [];
  List<AssetFuelLogUtilsSupplier> get _suppliers => _utils?.suppliers ?? [];
  Map<String, String> get _fuelTypes => _utils?.fuelTypes ?? widget.fuelTypeMap;
  Map<String, String> get _fuelUnits => _utils?.fuelUnits ?? widget.fuelUnitMap;

  @override
  void initState() {
    super.initState();
    _selectedCompanyId = widget.initialCompanyId;
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadInitialData());
  }

  @override
  void dispose() {
    _quantityController.dispose();
    _ratePerUnitController.dispose();
    _slipNoController.dispose();
    _notesController.dispose();
    _assetSearchController.dispose();
    _fuelDateController.dispose();
    super.dispose();
  }

  Future<void> _loadInitialData() async {
    if (!mounted) return;
    setState(() {
      _loadingUtils = true;
      _loadingDetail = widget.mode == AssetFuelLogModalMode.view;
      _loadError = null;
    });

    try {
      final utils = await widget.fetchUtils(_selectedCompanyId);
      if (!mounted) return;

      setState(() {
        _utils = utils;
        if (_selectedCompanyId == null && utils.companies.isNotEmpty) {
          _selectedCompanyId = utils.companies.first.id;
        }
        if (widget.initialAssetId != null) {
          _selectedAssetId = widget.initialAssetId;
        }
        _loadingUtils = false;
      });

      if (widget.mode == AssetFuelLogModalMode.view && widget.itemId != null && widget.fetchById != null) {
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
      _selectedFuelType = _detail!.fuelType;
      _selectedUnit = _detail!.unit;
      _selectedFuelDate = _detail!.fuelDate;
      _fuelDateController.text = DateFormat('dd-MM-yyyy').format(_detail!.fuelDate);
      _quantityController.text = _detail!.quantity.toStringAsFixed(3);
      _ratePerUnitController.text = _detail!.ratePerUnit.toStringAsFixed(3);
      _slipNoController.text = _detail!.slipNo ?? '';
      _notesController.text = _detail!.notes ?? '';
    });
  }

  Map<String, dynamic> _buildCreatePayload() {
    return {
      'asset': _selectedAssetId,
      'fuel_date': _formatDateParam(_selectedFuelDate!),
      'fuel_type': _selectedFuelType,
      'quantity': double.parse(_quantityController.text.trim()),
      'unit': _selectedUnit,
      'rate_per_unit': double.parse(_ratePerUnitController.text.trim()),
      if (_selectedSupplierId != null) 'supplier': _selectedSupplierId,
      if (_slipNoController.text.trim().isNotEmpty) 'slip_no': _slipNoController.text.trim(),
      if (_notesController.text.trim().isNotEmpty) 'notes': _notesController.text.trim(),
    };
  }

  Map<String, dynamic> _buildUpdatePayload() {
    return {
      'fuel_date': _formatDateParam(_selectedFuelDate!),
      'fuel_type': _selectedFuelType,
      'quantity': double.parse(_quantityController.text.trim()),
      'unit': _selectedUnit,
      'rate_per_unit': double.parse(_ratePerUnitController.text.trim()),
      'slip_no': _slipNoController.text.trim(),
      'notes': _notesController.text.trim(),
    };
  }

  static String _formatDateParam(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    if (_isCreate) {
      if (_selectedAssetId == null) {
        CustomToast.showToast('Please select an asset', type: ToastType.warning);
        return;
      }
      if (_selectedFuelType == null) {
        CustomToast.showToast('Please select a fuel type', type: ToastType.warning);
        return;
      }
      if (_selectedUnit == null) {
        CustomToast.showToast('Please select a unit', type: ToastType.warning);
        return;
      }
      if (_selectedFuelDate == null) {
        CustomToast.showToast('Please select a fuel date', type: ToastType.warning);
        return;
      }
    } else {
      if (_selectedFuelType == null) {
        CustomToast.showToast('Please select a fuel type', type: ToastType.warning);
        return;
      }
      if (_selectedUnit == null) {
        CustomToast.showToast('Please select a unit', type: ToastType.warning);
        return;
      }
      if (_selectedFuelDate == null) {
        CustomToast.showToast('Please select a fuel date', type: ToastType.warning);
        return;
      }
    }

    setState(() => _submitting = true);
    try {
      if (_isCreate) {
        await widget.onCreate?.call(_buildCreatePayload());
      } else if (_isEditMode && _detail != null) {
        await widget.onUpdate?.call(_detail!.id, _buildUpdatePayload());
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
      if (mounted) setState(() { _detail = detail; _loadingDetail = false; });
    } catch (_) {
      if (mounted) setState(() => _loadingDetail = false);
    }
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
                icon: _isCreate
                    ? Icons.add_circle_outline_rounded
                    : _isEditMode
                        ? Icons.edit_outlined
                        : Icons.local_gas_station_outlined,
                title: _isCreate
                    ? 'Create Fuel Log'
                    : _isEditMode
                        ? 'Edit Fuel Log'
                        : 'Fuel Log Details',
                onClose: () => Navigator.pop(context),
              ),

              if (_loadingUtils || _loadingDetail) ...[
                const SliverPadding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  sliver: SliverToBoxAdapter(
                    child: FiltersListSkeletonLoader(itemCount: 5),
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

  Widget _detailRow(BuildContext context, {required String label, required Widget value}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 16,
      children: [
        Expanded(
          flex: 1,
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
        ),
        Expanded(
          flex: 2,
          child: Align(alignment: Alignment.centerLeft, child: value),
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
    final fuelTypeDisplay = _fuelTypes[detail.fuelType] ?? detail.fuelType;
    final unitDisplay = _fuelUnits[detail.unit] ?? detail.unit;
    final supplierName = _suppliers
        .where((s) => s.id == detail.supplier)
        .map((s) => s.supplierName)
        .firstOrNull;
    final fmt = NumberFormat.currency(decimalDigits: 3, symbol: "");
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return SliverPadding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      sliver: SliverList.list(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                _detailRow(
                  context,
                  label: 'Asset',
                  value: Wrap(
                    spacing: 6,
                    children: [
                      GenericChip(
                        label: detail.assetCode,
                        color: isDark
                            ? AppTheme.secondaryColor.toMaterialColor.shade700
                            : AppTheme.secondaryColor,
                      ),
                    ],
                  ),
                ),
                _detailRow(
                  context,
                  label: 'Asset Name',
                  value: Text(detail.assetName, style: labelStyle?.copyWith(fontWeight: FontWeight.bold)),
                ),
                _detailRow(
                  context,
                  label: 'Fuel Date',
                  value: Text(DateFormat('dd MMM yyyy').format(detail.fuelDate), style: labelStyle),
                ),
                _detailRow(
                  context,
                  label: 'Fuel Type',
                  value: GenericChip(label: fuelTypeDisplay, color: Colors.amber.shade700),
                ),
                _detailRow(
                  context,
                  label: 'Quantity',
                  value: Text('${fmt.format(detail.quantity)} $unitDisplay', style: labelStyle),
                ),
                _detailRow(
                  context,
                  label: 'Rate / Unit',
                  value: Text(fmt.format(detail.ratePerUnit), style: labelStyle),
                ),
                _detailRow(
                  context,
                  label: 'Total Cost',
                  value: Text(
                    fmt.format(detail.totalCost),
                    style: labelStyle?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
                if (supplierName != null)
                  _detailRow(
                    context,
                    label: 'Supplier',
                    value: Text(supplierName, style: labelStyle),
                  ),
                if (detail.slipNo != null && detail.slipNo!.isNotEmpty)
                  _detailRow(
                    context,
                    label: 'Slip No.',
                    value: Text(detail.slipNo!, style: labelStyle),
                  ),
                _detailRow(
                  context,
                  label: 'Notes',
                  value: Text(
                    (detail.notes != null && detail.notes!.isNotEmpty) ? detail.notes! : 'N/A',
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
        ],
      ),
    );
  }

  Widget _buildFormBody(BuildContext context) {
    final fuelTypeValues = _fuelTypes.values.toList();
    final fuelUnitValues = _fuelUnits.values.toList();
    final selectedFuelTypeDisplay = _fuelTypes[_selectedFuelType];
    final selectedUnitDisplay = _fuelUnits[_selectedUnit];
    final assetValues = _assets.map((a) => a.displayLabel).toList();
    final selectedAssetLabel =
        _assets.where((a) => a.id == _selectedAssetId).map((a) => a.displayLabel).firstOrNull;
    final supplierValues = _suppliers.map((s) => s.supplierName).toList();
    final selectedSupplierName =
        _suppliers.where((s) => s.id == _selectedSupplierId).map((s) => s.supplierName).firstOrNull;

    return SliverPadding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      sliver: SliverList.list(
        children: [
          if (_isCreate) ...[
            SearchFilterDropdown(
              isDense: false,
              isRequired: true,
              enabled: !_loadingUtils,
              isLoading: _loadingUtils,
              label: 'Asset',
              icon: Icons.precision_manufacturing_outlined,
              values: assetValues,
              defaultValue: assetValues.isEmpty ? 'No assets available' : 'Select Asset',
              selectedValue: selectedAssetLabel,
              searchController: _assetSearchController,
              onChanged: (val) {
                if (val == null) {
                  setState(() => _selectedAssetId = null);
                  _assetSearchController.clear();
                  return;
                }
                final match = _assets.where((a) => a.displayLabel == val).firstOrNull;
                setState(() => _selectedAssetId = match?.id);
                _assetSearchController.clear();
              },
            ),
            const SizedBox(height: 16),
          ],

          // Fuel Date
          CustomTextFormField(
            controller: _fuelDateController,
            label: 'Fuel Date',
            hint: 'dd-MM-yyyy',
            isRequired: true,
            isReadOnly: true,
            suffixIcon: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_selectedFuelDate != null)
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 18),
                    onPressed: () {
                      _fuelDateController.clear();
                      setState(() => _selectedFuelDate = null);
                    },
                  ),
                const Icon(Icons.calendar_today_outlined, size: 18),
                const SizedBox(width: 8),
              ],
            ),
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: _selectedFuelDate ?? DateTime.now(),
                firstDate: DateTime(2000),
                lastDate: DateTime(2100),
              );
              if (picked != null && context.mounted) {
                _fuelDateController.text = DateFormat('dd-MM-yyyy').format(picked);
                setState(() => _selectedFuelDate = picked);
              }
            },
            validator: (v) => (v == null || v.isEmpty) ? 'Fuel date is required' : null,
            maxLines: 1,
          ),
          const SizedBox(height: 16),

          // Fuel Type
          SearchFilterDropdown(
            isDense: false,
            isRequired: true,
            label: 'Fuel Type',
            icon: Icons.local_gas_station_outlined,
            values: fuelTypeValues,
            defaultValue: 'Select Fuel Type',
            selectedValue: selectedFuelTypeDisplay,
            onChanged: (val) {
              if (val == null) {
                setState(() => _selectedFuelType = null);
                return;
              }
              final match = _fuelTypes.entries.where((e) => e.value == val).firstOrNull;
              setState(() => _selectedFuelType = match?.key);
            },
          ),
          const SizedBox(height: 16),

          // Unit
          SearchFilterDropdown(
            isDense: false,
            isRequired: true,
            label: 'Unit',
            icon: Icons.straighten_outlined,
            values: fuelUnitValues,
            defaultValue: 'Select Unit',
            selectedValue: selectedUnitDisplay,
            onChanged: (val) {
              if (val == null) {
                setState(() => _selectedUnit = null);
                return;
              }
              final match = _fuelUnits.entries.where((e) => e.value == val).firstOrNull;
              setState(() => _selectedUnit = match?.key);
            },
          ),
          const SizedBox(height: 16),

          // Quantity
          CustomTextFormField(
            controller: _quantityController,
            label: 'Quantity',
            hint: 'e.g: 100.00',
            isRequired: true,
            textInputType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*'))],
            validator: (v) {
              if (v == null || v.isEmpty) return 'Quantity is required';
              if (double.tryParse(v) == null) return 'Enter a valid number';
              return null;
            },
          ),
          const SizedBox(height: 16),

          // Rate Per Unit
          CustomTextFormField(
            controller: _ratePerUnitController,
            label: 'Rate Per Unit',
            hint: 'e.g: 122.00',
            isRequired: true,
            textInputType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*'))],
            validator: (v) {
              if (v == null || v.isEmpty) return 'Rate per unit is required';
              if (double.tryParse(v) == null) return 'Enter a valid number';
              return null;
            },
          ),
          const SizedBox(height: 16),

          if (_isCreate) ...[
            // Supplier (only in create)
            SearchFilterDropdown(
              isDense: false,
              label: 'Supplier',
              icon: Icons.store_outlined,
              values: supplierValues,
              defaultValue: supplierValues.isEmpty ? 'No suppliers available' : 'Select Supplier (optional)',
              selectedValue: selectedSupplierName,
              onChanged: (val) {
                if (val == null) {
                  setState(() => _selectedSupplierId = null);
                  return;
                }
                final match = _suppliers.where((s) => s.supplierName == val).firstOrNull;
                setState(() => _selectedSupplierId = match?.id);
              },
            ),
            const SizedBox(height: 16),
          ],

          // Slip No
          CustomTextFormField(
            controller: _slipNoController,
            label: 'Slip No.',
            hint: 'Optional slip number',
            maxLines: 1,
          ),
          const SizedBox(height: 16),

          // Notes
          CustomTextFormField(
            controller: _notesController,
            label: 'Notes',
            hint: 'Optional notes...',
            maxLines: 3,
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
                              _quantityController.clear();
                              _ratePerUnitController.clear();
                              _slipNoController.clear();
                              _notesController.clear();
                              _fuelDateController.clear();
                              _selectedFuelDate = null;
                              _selectedFuelType = null;
                              _selectedUnit = null;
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
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.save_rounded),
                  label: Text(_isCreate ? 'Create' : 'Save Changes'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
