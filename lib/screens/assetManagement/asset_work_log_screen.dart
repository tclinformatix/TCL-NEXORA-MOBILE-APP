import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:nexora/models/assetManagement/asset_fuel_log_models.dart';
import 'package:nexora/models/assetManagement/asset_meter_reading_models.dart';
import 'package:nexora/models/assetManagement/asset_models.dart';
import 'package:nexora/models/assetManagement/asset_work_log_models.dart';
import 'package:nexora/providers/assetManagementProviders/asset_work_log_provider.dart';
import 'package:nexora/screens/app_shell.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:nexora/widgets/filters/searchable_dropdown.dart';
import 'package:nexora/widgets/general/chips.dart';
import 'package:nexora/widgets/general/custom_sliver_app_bar.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:nexora/widgets/general/modal_header_sliver_app_bar.dart';
import 'package:nexora/widgets/general/custom_time_picker.dart';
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
import '../../widgets/general/kpi_tiles.dart';
import '../../utils/date_formats.dart';

// ── Main Screen ───────────────────────────────────────────────────────────────

class AssetWorkLogScreen extends StatefulWidget {
  const AssetWorkLogScreen({super.key});

  @override
  State<AssetWorkLogScreen> createState() => _AssetWorkLogScreenState();
}

class _AssetWorkLogScreenState extends State<AssetWorkLogScreen> {
  final _jumpController = TextEditingController();
  final _searchController = TextEditingController();
  final _dateFromController = TextEditingController();
  final _dateToController = TextEditingController();
  final _filterAssetSearchController = TextEditingController();
  final _filterProjectSearchController = TextEditingController();
  final _filterOperatorSearchController = TextEditingController();
  Timer? _searchDebounce;

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<AssetWorkLogProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<AssetWorkLogProvider>().clearSearch();
  }

  Future<void> _refresh() async {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    final provider = context.read<AssetWorkLogProvider>();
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
        baseEndpoint: ApiEndpoints.assetWorkLogModelHistory,
        fallbackModelName: 'Asset Work Log',
      ),
    );
  }

  void _openCreateModal(BuildContext context) {
    final provider = context.read<AssetWorkLogProvider>();
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => AssetWorkLogModal(
        mode: AssetWorkLogModalMode.create,
        initialCompanyId: provider.selectedCompanyId,
        fetchUtils: provider.fetchUtilsForModal,
        onCreate: (data) async {
          await provider.createLog(data);
        },
      ),
    );
  }

  void _openViewModal(BuildContext context, int id) {
    final provider = context.read<AssetWorkLogProvider>();
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => AssetWorkLogModal(
        mode: AssetWorkLogModalMode.view,
        itemId: id,
        fetchUtils: provider.fetchUtilsForModal,
        initialCompanyId: provider.selectedCompanyId,
        fetchById: (pk) => provider.fetchDetailById(pk),
        fetchMeterReadingById: (pk) => provider.fetchMeterReadingDetailById(pk.toString()),
        fetchFuelLogById: (pk) => provider.fetchFuelLogDetailById(pk.toString()),
        canEdit: provider.hasEditPermission,
        onUpdate: (pk, data) async {
          await provider.updateLog(pk.toString(), data);
        },
      ),
    );
  }

  void _openHistoryModal(BuildContext context, int id) {
    final provider = context.read<AssetWorkLogProvider>();
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<AssetWorkLogProvider>(
        builder: (context, p, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () => provider.fetchHistoryById(id: id.toString(), force: true),
          title: 'Work Log History',
          moduleHeaderWidget: _historyHeader(context, p.historyById?.moduleData),
          data: p.historyById,
          status: p.historyByIdStatus,
          error: p.historyByIdError,
        ),
      ),
    );
  }

  Widget _historyHeader(BuildContext context, AssetWorkLogHistoryData? data) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        if (data?.workDate != null)
          GenericChip(
            label: _date(data!.workDate!, 'dd MMM yyyy'),
            color: Theme.of(context).brightness == Brightness.dark
                ? AppTheme.secondaryColor.toMaterialColor.shade700
                : AppTheme.secondaryColor,
          ),
        Text(
          "${data?.assetName ?? 'N/A'} (${data?.assetCode ?? 'N/A'})",
          style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
        ),
      ],
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final provider = context.read<AssetWorkLogProvider>();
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
    _filterProjectSearchController.dispose();
    _filterOperatorSearchController.dispose();
    _searchDebounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AssetWorkLogProvider>();

    return AppShell(
      currentRoute: AppRoutes.assetWorkLog,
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
              ? provider.hasCreatePermission || provider.hasAuditViewModelPermission
                  ? ExpandableFab(
                      children: [
                        if (provider.hasAuditViewModelPermission)
                          ActionButton(
                            onPressed: () => _openModelHistoryModal(context),
                            icon: Icons.history_rounded,
                            color: AppTheme.secondaryColor,
                            tooltip: 'View Work Log History',
                          ),
                        if (provider.hasCreatePermission)
                          ActionButton(
                            onPressed: () => _openCreateModal(context),
                            icon: Icons.add_rounded,
                            color: AppTheme.primaryColor,
                            tooltip: 'Create Work Log',
                          ),
                      ],
                    )
                  : null
              : provider.hasCreatePermission && provider.selectedCompanyId != null
                  ? FloatingActionButton(
                      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
                      onPressed: () => _openCreateModal(context),
                      tooltip: 'Create Work Log',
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
                title: 'Asset Work Logs',
                subtitle: provider.selectedCompany?.companyName,
                appBarBottomWidget: PreferredSize(
                  preferredSize: const Size.fromHeight(kToolbarHeight + 6),
                  child: Padding(
                    padding: const EdgeInsets.only(left: 16, right: 16, bottom: 8, top: 6),
                    child: CustomTextFormField(
                      controller: _searchController,
                      hint: 'Search asset code, project, operator...',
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
                      PermissionFeature.assetWorkLog,
                      PermissionAction.view,
                    ),
                  ),
                ),
              ] else if (provider.listStatus == DataUiStatus.loading ||
                  provider.utilsStatus == DataUiStatus.loading) ...[
                const SliverFillRemaining(child: GenericSkeletonLoader(itemCount: 7, itemHeight: 100)),
              ] else if (provider.listStatus == DataUiStatus.error) ...[
                SliverFillRemaining(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(provider.listError ?? 'Failed to load work logs'),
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
                      return AssetWorkLogListCard(
                        item: item,
                        hasDeletePermission: provider.hasDeletePermission,
                        hasAuditViewPermission: provider.hasAuditViewPermission,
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

  Widget _buildKpiTiles(BuildContext context, AssetWorkLogProvider provider) {
    final fmt = NumberFormat.currency(decimalDigits: 3, symbol: '');

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Row(
        children: [
          Expanded(
            child: TotalsHeaderKpiTiles(
              label: 'Grand Total Run Hours',
              value: fmt.format(provider.grandTotalRunHours),
              color: AppTheme.primaryColor,
              icon: Icons.timer_outlined,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TotalsHeaderKpiTiles(
              label: 'Filtered Total Run Hours',
              value: fmt.format(provider.filteredTotalRunHours),
              color: Colors.teal,
              icon: Icons.hourglass_empty_rounded,
            ),
          ),
        ],
      ),
    );
  }

  void _confirmDelete(BuildContext context, AssetWorkLogListItem item, AssetWorkLogProvider provider) {
    showDialog(
      context: context,
      builder: (context) => DeleteDialog(
        title: 'Delete Work Log',
        subtitle: 'Are you sure you want to delete this work log?',
        content: Text(
          'Work log for asset ${item.assetCode} on ${DateFormat('dd MMM yyyy').format(item.workDate)}',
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
        return Consumer<AssetWorkLogProvider>(
          builder: (context, provider, _) {
            final companyValues = provider.companies.map((c) => c.companyName).toList();
            final assetValues = provider.assets.map((a) => a.displayLabel).toList();
            final projectValues = provider.projects.map((p) => p.displayLabel).toList();
            final operatorValues = provider.operators.map((o) => '${o.employeeFullName} (${o.employeeId})').toList();

            final selectedCompanyName = provider.selectedCompany?.companyName;
            final selectedAssetLabel = provider.assets
                .where((a) => a.id == provider.selectedAssetId)
                .map((a) => a.displayLabel)
                .firstOrNull;
            final selectedProjectLabel = provider.projects
                .where((p) => p.projectCode == provider.selectedProjectCode)
                .map((p) => p.displayLabel)
                .firstOrNull;
            final selectedOperatorName = provider.operators
                .where((o) => o.employeeId == provider.selectedOperatorId)
                .map((o) => '${o.employeeFullName} (${o.employeeId})')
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
                            const FiltersListSkeletonLoader(itemCount: 5),
                          ] else if (provider.utilsStatus == DataUiStatus.error) ...[
                            OutlinedErrorCard(
                              title: 'Filter Data Error',
                              message: provider.utilsError ?? 'Failed to load filter data',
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
                                final match = provider.companies.where((c) => c.companyName == value).firstOrNull;
                                provider.selectCompany(match?.id);
                              },
                            ),

                            const SizedBox(height: 12),

                            SearchableDropdown(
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
                                final match = provider.assets.where((a) => a.displayLabel == value).firstOrNull;
                                provider.selectAsset(match?.id);
                                _filterAssetSearchController.clear();
                              },
                            ),

                            const SizedBox(height: 12),

                            SearchableDropdown(
                              isDense: false,
                              enabled: provider.selectedCompanyId != null,
                              isLoading: provider.utilsStatus == DataUiStatus.loading,
                              label: 'Project',
                              icon: Icons.folder_outlined,
                              width: filterWidth,
                              defaultValue: 'All Projects',
                              selectedValue: selectedProjectLabel,
                              values: projectValues,
                              searchController: _filterProjectSearchController,
                              onChanged: (value) {
                                if (value == null) {
                                  provider.selectProject(null);
                                  _filterProjectSearchController.clear();
                                  return;
                                }
                                final match = provider.projects.where((p) => p.displayLabel == value).firstOrNull;
                                provider.selectProject(match?.projectCode);
                                _filterProjectSearchController.clear();
                              },
                            ),

                            const SizedBox(height: 12),

                            SearchableDropdown(
                              isDense: false,
                              enabled: provider.selectedCompanyId != null && provider.operators.isNotEmpty,
                              isLoading: provider.utilsStatus == DataUiStatus.loading,
                              label: 'Operator',
                              icon: Icons.person_outlined,
                              width: filterWidth,
                              defaultValue: 'All Operators',
                              selectedValue: selectedOperatorName,
                              values: operatorValues,
                              searchController: _filterOperatorSearchController,
                              onChanged: (value) {
                                if (value == null) {
                                  provider.selectOperator(null);
                                  _filterOperatorSearchController.clear();
                                  return;
                                }
                                final match = provider.operators.where((o) => '${o.employeeFullName} (${o.employeeId})' == value).firstOrNull;
                                provider.selectOperator(match?.employeeId);
                                _filterOperatorSearchController.clear();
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
                                  _dateFromController.text = dateFormat('dd-MM-yyyy').format(picked);
                                  unawaited(provider.selectDateFrom(picked));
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
                                  _dateToController.text = dateFormat('dd-MM-yyyy').format(picked);
                                  unawaited(provider.selectDateTo(picked));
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
                                    provider.selectProject(null);
                                    provider.selectOperator(null);
                                    provider.selectDateFrom(null);
                                    provider.selectDateTo(null);
                                    provider.selectCompany(provider.companies.firstOrNull?.id);
                                    _dateFromController.clear();
                                    _dateToController.clear();
                                    _filterAssetSearchController.clear();
                                    _filterProjectSearchController.clear();
                                    _filterOperatorSearchController.clear();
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
            'No Company Selected.\nSelect a company from filters to load work logs.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }

  Widget _emptyView(AssetWorkLogProvider provider) {
    final isFiltered = provider.selectedAssetId != null ||
        provider.selectedProjectCode != null ||
        provider.selectedOperatorId != null ||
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
              Icon(isFiltered ? Icons.search_off_rounded : Icons.work_history_outlined, size: 60),
              const SizedBox(height: 12),
              Text(
                isFiltered ? 'No Results Found' : 'No Work Logs Found',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                isFiltered
                    ? 'Try adjusting your filters.'
                    : 'No work logs for the selected company.',
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              if (!isFiltered && provider.hasCreatePermission) ...[
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => _openCreateModal(context),
                  icon: const Icon(Icons.add),
                  label: const Text('Create Work Log'),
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

class AssetWorkLogListCard extends StatelessWidget {
  final AssetWorkLogListItem item;
  final bool hasDeletePermission;
  final bool hasAuditViewPermission;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;
  final VoidCallback? onViewHistory;

  const AssetWorkLogListCard({
    super.key,
    required this.item,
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
    final fmt = NumberFormat.currency(decimalDigits: 3, symbol: '');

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
                        GenericChip(
                          label: dateFormat('dd MMM yyyy').format(item.workDate),
                          color: Theme.of(context).brightness == Brightness.dark
                              ? AppTheme.secondaryColor.toMaterialColor.shade700
                              : AppTheme.secondaryColor,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          "${item.assetName} (${item.assetCode})",
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(fontWeight: FontWeight.bold),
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
                        if (hasAuditViewPermission && onViewHistory != null)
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
              margin: const EdgeInsets.fromLTRB(12, 4, 12, 12),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: ShapeDecoration(
                shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(8)),
                color: Theme.of(context).colorScheme.surfaceContainerHighest.withAlpha(120),
              ),
              child: Wrap(
                spacing: 24,
                children: [
                  TitleValueText(
                    title: 'Start',
                    value: _clockTime(item.startTime),
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  TitleValueText(
                    title: 'End',
                    value: _clockTime(item.endTime),
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  TitleValueText(
                    title: 'Run Hours',
                    value: fmt.format(item.runHours),
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  if (item.projectName != null || item.operatorName != null || item.costCenterName != null)...[
                    const Divider(height: 16),

                    if (item.projectName != null)...[
                      TitleValueText(
                        title: 'Project',
                        value: item.projectName!,
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                    ],
                    if (item.operatorName != null)...[
                      TitleValueText(
                        title: 'Operator',
                        value: item.operatorName!,
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                    ],
                    if (item.costCenterName != null)...[
                      TitleValueText(
                        title: 'Cost Center',
                        value: item.costCenterName!,
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                    ],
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

enum AssetWorkLogModalMode { create, view }

class AssetWorkLogModal extends StatefulWidget {
  final AssetWorkLogModalMode mode;
  final String? initialCompanyId;
  final int? initialAssetId;
  final int? itemId;
  final Future<AssetWorkLogDetail> Function(int id)? fetchById;
  final Future<AssetMeterReadingDetail> Function(int id)? fetchMeterReadingById;
  final Future<AssetFuelLogDetail> Function(int id)? fetchFuelLogById;
  final bool canEdit;
  final Future<AssetWorkLogUtils> Function({String? companyId, int? assetId}) fetchUtils;
  final Future<void> Function(Map<String, dynamic> data)? onCreate;
  final Future<void> Function(int id, Map<String, dynamic> data)? onUpdate;

  const AssetWorkLogModal({
    super.key,
    required this.mode,
    this.initialCompanyId,
    this.initialAssetId,
    this.itemId,
    this.fetchById,
    this.fetchMeterReadingById,
    this.fetchFuelLogById,
    this.canEdit = false,
    required this.fetchUtils,
    this.onCreate,
    this.onUpdate,
  });

  @override
  State<AssetWorkLogModal> createState() => _AssetWorkLogModalState();
}

class _AssetWorkLogModalState extends State<AssetWorkLogModal> {
  final _formKey = GlobalKey<FormState>();
  final _workDateController = TextEditingController();
  final _startTimeController = TextEditingController();
  final _endTimeController = TextEditingController();
  final _startMeterController = TextEditingController();
  final _endMeterController = TextEditingController();
  final _workDescriptionController = TextEditingController();
  final _remarksController = TextEditingController();
  final _assetSearchController = TextEditingController();
  final _meterReadingSearchController = TextEditingController();
  final _fuelLogSearchController = TextEditingController();
  final _assetDisplayController = TextEditingController();
  final _projectSearchController = TextEditingController();
  final _costCenterSearchController = TextEditingController();
  final _operatorSearchController = TextEditingController();

  bool _isEditMode = false;
  bool _loadingUtils = false;
  bool _loadingDetail = false;
  bool _submitting = false;
  String? _loadError;

  AssetWorkLogUtils? _utils;
  AssetWorkLogDetail? _detail;
  AssetMeterReadingDetail? _linkedMeterReading;
  AssetFuelLogDetail? _linkedFuelLog;

  String? _selectedCompanyId;
  int? _selectedAssetId;
  int? _selectedMeterReadingId;
  int? _selectedFuelLogId;
  String? _selectedProjectCode;
  String? _selectedCostCenterId;
  String? _selectedOperatorId;
  DateTime? _selectedWorkDate;
  Duration? _selectedStartTime;
  Duration? _selectedEndTime;

  bool get _isCreate => widget.mode == AssetWorkLogModalMode.create;
  bool get _isViewOnly => widget.mode == AssetWorkLogModalMode.view && !_isEditMode;

  List<AssetWorkLogUtilsAsset> get _assets => _utils?.assets ?? [];
  List<AssetMeterReadingListItem> get _meterReadings => _utils?.meterReadings ?? [];
  List<AssetFuelLogListItem> get _fuelLogs => _utils?.fuelLogs ?? [];
  List<AssetWorkLogUtilsProject> get _projects => _utils?.projects ?? [];
  List<AssetWorkLogUtilsCostCenter> get _costCenters => _utils?.costCenters ?? [];
  List<UtilsEmployeeModel> get _operators => _utils?.operators ?? [];

  @override
  void initState() {
    super.initState();
    _selectedCompanyId = widget.initialCompanyId;
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadInitialData());
  }

  @override
  void dispose() {
    _workDateController.dispose();
    _startTimeController.dispose();
    _endTimeController.dispose();
    _startMeterController.dispose();
    _endMeterController.dispose();
    _workDescriptionController.dispose();
    _remarksController.dispose();
    _assetSearchController.dispose();
    _meterReadingSearchController.dispose();
    _fuelLogSearchController.dispose();
    _assetDisplayController.dispose();
    _projectSearchController.dispose();
    _costCenterSearchController.dispose();
    _operatorSearchController.dispose();
    super.dispose();
  }

  Future<void> _loadInitialData() async {
    if (!mounted) return;
    setState(() {
      _loadingUtils = true;
      _loadingDetail = widget.mode == AssetWorkLogModalMode.view;
      _loadError = null;
    });

    try {
      final utils = await widget.fetchUtils(companyId: _selectedCompanyId);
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

      if (widget.mode == AssetWorkLogModalMode.view && widget.itemId != null && widget.fetchById != null) {
        final detail = await widget.fetchById!(widget.itemId!);
        if (!mounted) return;
        setState(() {
          _detail = detail;
          _loadingDetail = false;
        });

        // Fetch linked meter reading and fuel log in parallel
        await _fetchLinkedData(detail);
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

  Future<void> _fetchMeterAndFuelReadings() async {
    if (!mounted) return;
    setState(() => _loadingUtils = true);

    try {
      final utils = await widget.fetchUtils(companyId: _selectedCompanyId, assetId: _selectedAssetId);
      if (!mounted) return;
      setState(() {
        _utils = utils;
        _loadingUtils = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingUtils = false;
        _loadError = 'Failed to load data. Please try again.';
      });
    }
  }

  Future<void> _fetchLinkedData(AssetWorkLogDetail detail) async {
    if (!mounted) return;

    AssetMeterReadingDetail? meterReading;
    AssetFuelLogDetail? fuelLog;

    Future<void> fetchMeter() async {
      if (detail.assetMeterReading != null && widget.fetchMeterReadingById != null) {
        try {
          meterReading = await widget.fetchMeterReadingById!(detail.assetMeterReading!);
        } catch (_) {}
      }
    }

    Future<void> fetchFuel() async {
      if (detail.assetFuelReading != null && widget.fetchFuelLogById != null) {
        try {
          fuelLog = await widget.fetchFuelLogById!(detail.assetFuelReading!);
        } catch (_) {}
      }
    }

    await Future.wait([fetchMeter(), fetchFuel()]);

    if (!mounted) return;
    setState(() {
      _linkedMeterReading = meterReading;
      _linkedFuelLog = fuelLog;
    });
  }

  void _enterEditMode() {
    if (_detail == null) return;
    setState(() {
      _isEditMode = true;
      _selectedWorkDate = _detail!.workDate;
      _workDateController.text = DateFormat('dd-MM-yyyy').format(_detail!.workDate);
      _selectedStartTime = _parseTimeToDuration(_detail!.startTime);
      _startTimeController.text = _formatDurationDisplay(_selectedStartTime);
      _selectedEndTime = _parseTimeToDuration(_detail!.endTime);
      _endTimeController.text = _formatDurationDisplay(_selectedEndTime);
      _startMeterController.text = _detail!.startMeter?.toStringAsFixed(3) ?? '';
      _endMeterController.text = _detail!.endMeter?.toStringAsFixed(3) ?? '';
      _selectedProjectCode = _detail!.project;
      _selectedCostCenterId = _detail!.costCenter;
      _selectedOperatorId = _detail!.operator;
      _assetDisplayController.text = '${_detail!.assetName} (${_detail!.assetCode})';
      _workDescriptionController.text = _detail!.workDescription ?? '';
      _remarksController.text = _detail!.remarks ?? '';
    });
  }

  Duration? _parseTimeToDuration(String? timeStr) {
    if (timeStr == null) return null;
    final parts = timeStr.split(':');
    if (parts.length < 2) return null;
    final h = int.tryParse(parts[0]) ?? 0;
    final m = int.tryParse(parts[1]) ?? 0;
    final s = parts.length > 2 ? (int.tryParse(parts[2]) ?? 0) : 0;
    return Duration(hours: h, minutes: m, seconds: s);
  }

  String _formatDurationDisplay(Duration? d) {
    if (d == null) return '';
    final period = d.inHours >= 12 ? 'PM' : 'AM';
    final h = d.inHours >= 12 ? d.inHours - 12 : d.inHours.toString().padLeft(2, '0');
    final m = (d.inMinutes % 60).toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s $period';
  }

  String _formatDurationParam(Duration d) {
    final h = d.inHours.toString().padLeft(2, '0');
    final m = (d.inMinutes % 60).toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  static String _formatDateParam(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  Map<String, dynamic> _buildCreatePayload() {
    return {
      'asset': _selectedAssetId,
      'asset_meter_reading': _selectedMeterReadingId,
      'asset_fuel_reading': _selectedFuelLogId,
      'work_date': _formatDateParam(_selectedWorkDate!),
      'start_time': _formatDurationParam(_selectedStartTime!),
      'end_time': _formatDurationParam(_selectedEndTime!),
      if (_startMeterController.text.trim().isNotEmpty)
        'start_meter': double.parse(_startMeterController.text.trim()),
      if (_endMeterController.text.trim().isNotEmpty)
        'end_meter': double.parse(_endMeterController.text.trim()),
      if (_selectedProjectCode != null) 'project': _selectedProjectCode,
      if (_selectedCostCenterId != null) 'cost_center': _selectedCostCenterId,
      if (_selectedOperatorId != null) 'operator': _selectedOperatorId,
      if (_workDescriptionController.text.trim().isNotEmpty)
        'work_description': _workDescriptionController.text.trim(),
      if (_remarksController.text.trim().isNotEmpty) 'remarks': _remarksController.text.trim(),
    };
  }

  Map<String, dynamic> _buildUpdatePayload() {
    return {
      'work_date': _formatDateParam(_selectedWorkDate!),
      'start_time': _formatDurationParam(_selectedStartTime!),
      'end_time': _formatDurationParam(_selectedEndTime!),
      'start_meter': _startMeterController.text.trim().isNotEmpty
          ? double.parse(_startMeterController.text.trim())
          : null,
      'end_meter': _endMeterController.text.trim().isNotEmpty
          ? double.parse(_endMeterController.text.trim())
          : null,
      if (_selectedProjectCode != null) 'project': _selectedProjectCode,
      if (_selectedCostCenterId != null) 'cost_center': _selectedCostCenterId,
      if (_selectedOperatorId != null) 'operator': _selectedOperatorId,
      'work_description': _workDescriptionController.text.trim(),
      'remarks': _remarksController.text.trim(),
    };
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    if (_isCreate && _selectedAssetId == null) {
      CustomToast.showToast('Please select an asset', type: ToastType.warning);
      return;
    }
    if (_isCreate && _selectedMeterReadingId == null) {
      CustomToast.showToast('Please select a meter reading', type: ToastType.warning);
      return;
    }
    if (_isCreate && _selectedFuelLogId == null) {
      CustomToast.showToast('Please select a fuel log', type: ToastType.warning);
      return;
    }
    if (_selectedWorkDate == null) {
      CustomToast.showToast('Please select a work date', type: ToastType.warning);
      return;
    }
    if (_selectedStartTime == null) {
      CustomToast.showToast('Please select a start time', type: ToastType.warning);
      return;
    }
    if (_selectedEndTime == null) {
      CustomToast.showToast('Please select an end time', type: ToastType.warning);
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
        await _fetchLinkedData(detail);
      }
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
                        : Icons.work_history_outlined,
                title: _isCreate
                    ? 'Create Work Log'
                    : _isEditMode
                        ? 'Edit Work Log'
                        : 'Work Log Details',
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

  Widget _detailRow(BuildContext context, {required String label, required Widget value}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 16,
      children: [
        Expanded(
          flex: 3,
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
        ),
        Expanded(
          flex: 4,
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final boldStyle = labelStyle?.copyWith(fontWeight: FontWeight.bold);
    final highlightStyle = labelStyle?.copyWith(
      fontWeight: FontWeight.bold,
      color: AppTheme.primaryColor,
    );
    final fmt = NumberFormat.currency(decimalDigits: 3, symbol: '');

    return SliverPadding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      sliver: SliverList.list(
        children: [
          // Identity & Meters
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                _detailRow(
                  context,
                  label: 'Asset',
                  value: GenericChip(
                    label: detail.assetCode,
                    color: isDark
                        ? AppTheme.secondaryColor.toMaterialColor.shade700
                        : AppTheme.secondaryColor,
                  ),
                ),

                _detailRow(
                  context,
                  label: 'Asset Name',
                  value: Text(detail.assetName, style: labelStyle?.copyWith(fontWeight: FontWeight.bold)),
                ),

                _detailRow(
                  context,
                  label: 'Work Date',
                  value: Text(dateFormat('dd MMM yyyy').format(detail.workDate), style: labelStyle),
                ),

                _detailRow(
                  context,
                  label: 'Start Time',
                  value: Text(_clockTime(detail.startTime), style: labelStyle),
                ),

                _detailRow(
                  context,
                  label: 'End Time',
                  value: Text(_clockTime(detail.endTime), style: labelStyle),
                ),

                _detailRow(
                  context,
                  label: 'Start Meter',
                  value: Text(
                    detail.startMeter != null ? fmt.format(detail.startMeter) : '—',
                    style: boldStyle,
                  ),
                ),

                _detailRow(
                  context,
                  label: 'End Meter',
                  value: Text(
                    detail.endMeter != null ? fmt.format(detail.endMeter) : '—',
                    style: boldStyle,
                  ),
                ),

                _detailRow(
                  context,
                  label: 'Run Hours',
                  value: Text(fmt.format(detail.runHours), style: highlightStyle),
                ),

                _detailRow(
                  context,
                  label: 'Project',
                  value: Text(detail.projectName ?? '—', style: labelStyle),
                ),

                _detailRow(
                  context,
                  label: 'Cost Center',
                  value: Text(detail.costCenterName ?? '—', style: labelStyle),
                ),

                _detailRow(
                  context,
                  label: 'Operator',
                  value: Text(detail.operatorName ?? '—', style: labelStyle),
                ),

                _detailRow(
                  context,
                  label: 'Work Description',
                  value: Text(
                    (detail.workDescription != null && detail.workDescription!.isNotEmpty)
                        ? detail.workDescription!
                        : '—',
                    style: labelStyle,
                  ),
                ),

                _detailRow(
                  context,
                  label: 'Remarks',
                  value: Text(
                    (detail.remarks != null && detail.remarks!.isNotEmpty) ? detail.remarks! : '—',
                    style: labelStyle,
                  ),
                ),
                if (detail.assetMeterReading != null) ...[
                  _detailRow(
                    context,
                    label: 'Meter Reading Ref ID',
                    value: Text('${detail.assetMeterReading}', style: labelStyle),
                  ),
                ],
                if (detail.assetFuelReading != null) ...[
                  _detailRow(
                    context,
                    label: 'Fuel Reading Ref ID',
                    value: Text('${detail.assetFuelReading}', style: labelStyle),
                  ),
                ],
              ],
            ),
          ),


          // Linked Meter Reading
          if (detail.assetMeterReading != null)
            _buildLinkedMeterReadingCard(context, detail.assetMeterReading!),

          // Linked Fuel Log
          if (detail.assetFuelReading != null)
            _buildLinkedFuelLogCard(context, detail.assetFuelReading!),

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

  Widget _buildLinkedMeterReadingCard(BuildContext context, int readingId) {
    final labelStyle = Theme.of(context).textTheme.bodyMedium;
    final fmt = NumberFormat.currency(decimalDigits: 3, symbol: '');

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      color: Colors.blueGrey.withAlpha(50),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.speed_rounded, size: 16, color: Colors.teal),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    'Linked Meter Reading',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: Colors.teal,
                        ),
                  ),
                ),
                Text(
                  'ID: $readingId',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: Colors.teal,
                        fontWeight: FontWeight.bold,
                      ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Divider(height: 1),
            const SizedBox(height: 8),
            if (_linkedMeterReading == null)
              const Center(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              )
            else ...[
              _detailRow(
                context,
                label: 'Meter Type',
                value: Text(_linkedMeterReading!.meterType, style: labelStyle),
              ),
              const SizedBox(height: 8),
              _detailRow(
                context,
                label: 'Reading Value',
                value: Text(
                  fmt.format(_linkedMeterReading!.readingValue),
                  style: labelStyle?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: Colors.green,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildLinkedFuelLogCard(BuildContext context, int fuelLogId) {
    final labelStyle = Theme.of(context).textTheme.bodyMedium;
    final fmt = NumberFormat.currency(decimalDigits: 3, symbol: '');

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      color: Colors.blueGrey.withAlpha(50),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.local_gas_station_outlined, size: 16, color: Colors.orange),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    'Linked Fuel Log',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: Colors.orange,
                        ),
                  ),
                ),
                Text(
                  'ID: $fuelLogId',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: Colors.orange,
                        fontWeight: FontWeight.bold,
                      ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Divider(height: 1),
            const SizedBox(height: 8),
            if (_linkedFuelLog == null)
              const Center(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              )
            else ...[
              _detailRow(
                context,
                label: 'Fuel Date',
                value: Text(
                  dateFormat('dd MMM yyyy').format(_linkedFuelLog!.fuelDate),
                  style: labelStyle,
                ),
              ),
              const SizedBox(height: 8),
              _detailRow(
                context,
                label: 'Fuel Type',
                value: Text(_linkedFuelLog!.fuelType, style: labelStyle),
              ),
              const SizedBox(height: 8),
              _detailRow(
                context,
                label: 'Quantity',
                value: Text(
                  '${fmt.format(_linkedFuelLog!.quantity)} ${_linkedFuelLog!.unit}',
                  style: labelStyle?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primaryColor,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              _detailRow(
                context,
                label: 'Rate per Unit',
                value: Text(fmt.format(_linkedFuelLog!.ratePerUnit), style: labelStyle),
              ),
              if (_linkedFuelLog!.supplier != null) ...[
                const SizedBox(height: 8),
                _detailRow(
                  context,
                  label: 'Supplier',
                  value: Text(_linkedFuelLog!.supplier!, style: labelStyle),
                ),
              ],
              if (_linkedFuelLog!.slipNo != null && _linkedFuelLog!.slipNo!.isNotEmpty) ...[
                const SizedBox(height: 8),
                _detailRow(
                  context,
                  label: 'Slip No',
                  value: Text(_linkedFuelLog!.slipNo!, style: labelStyle),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildFormBody(BuildContext context) {
    final assetValues = _assets.map((a) => a.displayLabel).toList();
    List<String> meterReadingValues = _meterReadings.map((r) {
      return '${r.readingValue.toStringAsFixed(3)} (${r.meterType}) - ${dateFormat('dd MMM yyyy').format(r.readingAt)}';
    }).toList();
    List<String> fuelLogValues = _fuelLogs.map((l) {
      return '${l.quantity.toStringAsFixed(3)} (${l.unit}) - ${dateFormat('dd MMM yyyy').format(l.fuelDate)}';
    }).toList();
    final selectedAssetLabel = _assets.where((a) => a.id == _selectedAssetId).map((a) => a.displayLabel).firstOrNull;
    final selectedAssetMeterReadingLabel = _meterReadings.where((r) => r.id == _selectedMeterReadingId).map((r) {
      return '${r.readingValue.toStringAsFixed(3)} (${r.meterType}) - ${dateFormat('dd MMM yyyy').format(r.readingAt)}';
    }).firstOrNull;
    final selectedAssetFuelLogLabel = _fuelLogs.where((l) => l.id == _selectedFuelLogId).map((l) {
      return '${l.quantity.toStringAsFixed(3)} (${l.unit}) - ${dateFormat('dd MMM yyyy').format(l.fuelDate)}';
    }).firstOrNull;
    final projectValues = _projects.map((p) => p.displayLabel).toList();
    final selectedProjectLabel =
        _projects.where((p) => p.projectCode == _selectedProjectCode).map((p) => p.displayLabel).firstOrNull;
    final costCenterValues = _costCenters.map((c) => c.costCenterName).toList();
    final selectedCostCenterName =
        _costCenters.where((c) => c.id == _selectedCostCenterId).map((c) => c.costCenterName).firstOrNull;
    final operatorValues = _operators.map((o) => '${o.employeeFullName} (${o.employeeId})').toList();
    final selectedOperatorName =
        _operators.where((o) => o.employeeId == _selectedOperatorId).map((o) => '${o.employeeFullName} (${o.employeeId})').firstOrNull;

    return SliverPadding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      sliver: SliverList.list(
        children: [
          // Asset
          if (_isCreate) ...[
            SearchableDropdown(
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
              onChanged: (val) async {
                if (val == null) {
                  setState(() {
                    _selectedAssetId = null;
                    _selectedMeterReadingId = null;
                    _selectedFuelLogId = null;

                    meterReadingValues = [];
                    fuelLogValues = [];
                  });
                  _assetSearchController.clear();
                  _meterReadingSearchController.clear();
                  _fuelLogSearchController.clear();
                  return;
                }
                final match = _assets.where((a) => a.displayLabel == val).firstOrNull;
                setState(() {
                  _selectedAssetId = match?.id;
                  _selectedMeterReadingId = null;
                  _selectedFuelLogId = null;
                });

                await _fetchMeterAndFuelReadings();

                _assetSearchController.clear();
              },
            ),

            const SizedBox(height: 16),

            SearchableDropdown(
              isDense: false,
              isRequired: true,
              enabled: !_loadingUtils,
              isLoading: _loadingUtils,
              label: 'Asset Meter Reading',
              icon: Icons.speed_rounded,
              values: meterReadingValues,
              defaultValue: 'Select Asset Meter Reading',
              selectedValue: selectedAssetMeterReadingLabel,
              searchController: _meterReadingSearchController,
              onChanged: (val) {
                if (val == null) {
                  setState(() => _selectedMeterReadingId = null);
                  _meterReadingSearchController.clear();
                  return;
                }
                final match = _meterReadings.where((r) {
                  return "${r.readingValue.toStringAsFixed(3)} (${r.meterType}) - ${dateFormat('dd MMM yyyy').format(r.readingAt)}" == val;
                }).firstOrNull;
                setState(() => _selectedMeterReadingId = match?.id);
                _meterReadingSearchController.clear();
              },
            ),

            const SizedBox(height: 16),

            SearchableDropdown(
              isDense: false,
              isRequired: true,
              enabled: !_loadingUtils,
              isLoading: _loadingUtils,
              label: 'Asset Fuel Reading',
              icon: Icons.local_gas_station_outlined,
              values: fuelLogValues,
              defaultValue: 'Select Asset Fuel Reading',
              selectedValue: selectedAssetFuelLogLabel,
              searchController: _fuelLogSearchController,
              onChanged: (val) {
                if (val == null) {
                  setState(() => _selectedFuelLogId = null);
                  _fuelLogSearchController.clear();
                  return;
                }
                final match = _fuelLogs.where((l) {
                  return "${l.quantity.toStringAsFixed(3)} (${l.unit}) - ${dateFormat('dd MMM yyyy').format(l.fuelDate)}" == val;
                }).firstOrNull;
                setState(() => _selectedFuelLogId = match?.id);
                _fuelLogSearchController.clear();
              },
            ),

            const SizedBox(height: 16),

          ] else if (_isEditMode) ...[
            CustomTextFormField(
              controller: _assetDisplayController,
              label: 'Asset',
              isReadOnly: true,
              maxLines: 1,
            ),
            const SizedBox(height: 16),
          ],

          // Work Date
          CustomTextFormField(
            controller: _workDateController,
            label: 'Work Date',
            hint: 'dd-MM-yyyy',
            isRequired: true,
            isReadOnly: true,
            suffix: _selectedWorkDate != null ?
              IconButton(
                icon: const Icon(Icons.close_rounded, size: 18),
                onPressed: () {
                  _workDateController.clear();
                  setState(() => _selectedWorkDate = null);
                },
              ) : null,
            suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: _selectedWorkDate ?? DateTime.now(),
                firstDate: DateTime(2000),
                lastDate: DateTime(2100),
              );
              if (picked != null && context.mounted) {
                _workDateController.text = dateFormat('dd-MM-yyyy').format(picked);
                setState(() => _selectedWorkDate = picked);
              }
            },
            validator: (v) => (v == null || v.isEmpty) ? 'Work date is required' : null,
            maxLines: 1,
          ),
          const SizedBox(height: 16),

          // Start Time
          CustomTextFormField(
            controller: _startTimeController,
            label: 'Start Time',
            hint: '--:--:-- --',
            isRequired: true,
            isReadOnly: true,
            suffix: _selectedStartTime != null ?
              IconButton(
                icon: const Icon(Icons.close_rounded, size: 18),
                onPressed: () {
                  _startTimeController.clear();
                  setState(() => _selectedStartTime = null);
                },
              ) : null,
            suffixIcon: const Icon(Icons.access_time_outlined, size: 18),
            onTap: () async {
              final picked = await showCustomTimePicker(
                context: context,
                initialTime: _selectedStartTime,
                wheelHeightFactor: 4,
                title: 'Select Start Time',
              );
              if (picked != null && context.mounted) {
                setState(() {
                  _selectedStartTime = picked;
                  _startTimeController.text = _formatDurationDisplay(picked);
                });
              }
            },
            validator: (v) => (v == null || v.isEmpty) ? 'Start time is required' : null,
            maxLines: 1,
          ),
          const SizedBox(height: 16),

          // End Time
          CustomTextFormField(
            controller: _endTimeController,
            label: 'End Time',
            hint: '--:--:-- --',
            isRequired: true,
            isReadOnly: true,
            suffix: _selectedEndTime != null ?
              IconButton(
                icon: const Icon(Icons.close_rounded, size: 18),
                onPressed: () {
                  _endTimeController.clear();
                  setState(() => _selectedEndTime = null);
                },
              ) : null,
            suffixIcon: const Icon(Icons.access_time_outlined, size: 18),
            onTap: () async {
              final picked = await showCustomTimePicker(
                context: context,
                initialTime: _selectedEndTime,
                wheelHeightFactor: 5,
                title: 'Select End Time',
              );
              if (picked != null && context.mounted) {
                setState(() {
                  _selectedEndTime = picked;
                  _endTimeController.text = _formatDurationDisplay(picked);
                });
              }
            },
            validator: (v) => (v == null || v.isEmpty) ? 'End time is required' : null,
            maxLines: 1,
          ),
          const SizedBox(height: 16),

          // Start Meter
          CustomTextFormField(
            controller: _startMeterController,
            label: 'Start Meter',
            hint: 'e.g: 12.000',
            isRequired: true,
            textInputType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [InputFormatting.toDecimalPlaces(decimalPlaces: 3)],
            validator: (v) {
              if (v != null && v.isNotEmpty && double.tryParse(v) == null) {
                return 'Enter a valid number';
              }
              return null;
            },
          ),
          const SizedBox(height: 16),

          // End Meter
          CustomTextFormField(
            controller: _endMeterController,
            label: 'End Meter',
            hint: 'e.g: 50.000',
            isRequired: true,
            textInputType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [InputFormatting.toDecimalPlaces(decimalPlaces: 3)],
            validator: (v) {
              if (v != null && v.isNotEmpty && double.tryParse(v) == null) {
                return 'Enter a valid number';
              }
              return null;
            },
          ),
          const SizedBox(height: 16),

          // Project
            SearchableDropdown(
              isDense: false,
              label: 'Project',
              icon: Icons.folder_outlined,
              values: projectValues,
              defaultValue: 'Select Project...',
              selectedValue: selectedProjectLabel,
              searchController: _projectSearchController,
              onChanged: (val) {
                if (val == null) {
                  setState(() => _selectedProjectCode = null);
                  _projectSearchController.clear();
                  return;
                }
                final match = _projects.where((p) => p.displayLabel == val).firstOrNull;
                setState(() => _selectedProjectCode = match?.projectCode);
                _projectSearchController.clear();
              },
            ),
            const SizedBox(height: 16),

          // Cost Center
            SearchableDropdown(
              isDense: false,
              label: 'Cost Center',
              icon: Icons.business_center_outlined,
              values: costCenterValues,
              defaultValue: 'Select Cost Center...',
              selectedValue: selectedCostCenterName,
              searchController: _costCenterSearchController,
              onChanged: (val) {
                if (val == null) {
                  setState(() => _selectedCostCenterId = null);
                  _costCenterSearchController.clear();
                  return;
                }
                final match = _costCenters.where((c) => c.costCenterName == val).firstOrNull;
                setState(() => _selectedCostCenterId = match?.id);
                _costCenterSearchController.clear();
              },
            ),
            const SizedBox(height: 16),

          // Operator

            SearchableDropdown(
              isDense: false,
              label: 'Operator',
              icon: Icons.person_outlined,
              values: operatorValues,
              defaultValue: 'Select Operator...',
              selectedValue: selectedOperatorName,
              searchController: _operatorSearchController,
              onChanged: (val) {
                if (val == null) {
                  setState(() => _selectedOperatorId = null);
                  _operatorSearchController.clear();
                  return;
                }
                final match = _operators.where((o) => '${o.employeeFullName} (${o.employeeId})' == val).firstOrNull;
                setState(() => _selectedOperatorId = match?.employeeId);
                _operatorSearchController.clear();
              },
            ),
            const SizedBox(height: 16),


          // Work Description
          CustomTextFormField(
            controller: _workDescriptionController,
            isRequired: true,
            label: 'Work Description',
            hint: 'Enter work description...',
            maxLines: 3,
            validator: (v) => (v == null || v.isEmpty) ? 'Work description is required' : null,
          ),
          const SizedBox(height: 16),

          // Remarks
          CustomTextFormField(
            controller: _remarksController,
            label: 'Remarks',
            hint: 'Enter remarks...',
            maxLines: 2,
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
                              _workDateController.clear();
                              _startTimeController.clear();
                              _endTimeController.clear();
                              _startMeterController.clear();
                              _endMeterController.clear();
                              _workDescriptionController.clear();
                              _remarksController.clear();
                              _selectedWorkDate = null;
                              _selectedStartTime = null;
                              _selectedEndTime = null;
                              _selectedProjectCode = null;
                              _selectedCostCenterId = null;
                              _selectedOperatorId = null;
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

/// A work log time (`HH:mm:ss`, or `HH:mm`) as "08:30:00 AM"; the ERP leaves
/// times empty for work still going on, which shows as a dash.
String _clockTime(String raw) {
  final value = raw.trim();
  if (value.isEmpty) return '—';
  final parsed = DateFormat('HH:mm:ss').tryParse(value) ?? DateFormat('HH:mm').tryParse(value);
  return parsed == null ? value : DateFormat('hh:mm:ss a').format(parsed);
}

/// [raw] in [format], or [raw] itself when it is not a date.
String _date(String raw, String format, {bool local = false}) {
  final parsed = DateTime.tryParse(raw);
  if (parsed == null) return raw.isEmpty ? '—' : raw;
  return dateFormat(format).format(local ? parsed.toLocal() : parsed);
}
