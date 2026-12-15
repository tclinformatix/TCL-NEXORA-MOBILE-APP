import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/assetManagement/asset_meter_reading_models.dart';
import 'package:nexora/providers/assetManagementProviders/asset_meter_reading_provider.dart';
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

class AssetMeterReadingScreen extends StatefulWidget {
  const AssetMeterReadingScreen({super.key});

  @override
  State<AssetMeterReadingScreen> createState() => _AssetMeterReadingScreenState();
}

class _AssetMeterReadingScreenState extends State<AssetMeterReadingScreen> {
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
      context.read<AssetMeterReadingProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<AssetMeterReadingProvider>().clearSearch();
  }

  Future<void> _refresh() async {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    final provider = context.read<AssetMeterReadingProvider>();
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
        baseEndpoint: ApiEndpoints.assetMeterReadingModelHistory,
        fallbackModelName: 'Asset Meter Reading',
      ),
    );
  }

  void _openCreateModal(BuildContext context) {
    final provider = context.read<AssetMeterReadingProvider>();
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => AssetMeterReadingModal(
        mode: AssetMeterReadingModalMode.create,
        initialCompanyId: provider.selectedCompanyId,
        fetchUtils: provider.fetchUtilsForModal,
        onCreate: (data) async {
          await provider.createReading(data);
        },
      ),
    );
  }

  void _openViewModal(BuildContext context, int id) {
    final provider = context.read<AssetMeterReadingProvider>();
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => AssetMeterReadingModal(
        mode: AssetMeterReadingModalMode.view,
        itemId: id,
        fetchUtils: provider.fetchUtilsForModal,
        fetchById: (pk) => provider.fetchDetailById(pk.toString()),
        canEdit: provider.hasEditPermission,
        onUpdate: (pk, data) async {
          await provider.updateReading(pk.toString(), data);
        },
        meterTypeMap: provider.meterTypes,
      ),
    );
  }

  void _openHistoryModal(BuildContext context, int id) {
    final provider = context.read<AssetMeterReadingProvider>();
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<AssetMeterReadingProvider>(
        builder: (context, p, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () => provider.fetchHistoryById(id: id.toString(), force: true),
          title: 'Meter Reading History',
          moduleHeaderWidget: _historyHeader(context, p.historyById?.moduleData),
          data: p.historyById,
          status: p.historyByIdStatus,
          error: p.historyByIdError,
        ),
      ),
    );
  }

  Widget _historyHeader(BuildContext context, AssetMeterReadingHistoryData? data) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            if (data?.meterType != null)...[
              GenericChip(
                label: data!.meterType!,
                color: Theme.of(context).brightness == Brightness.dark
                  ? AppTheme.secondaryColor.toMaterialColor.shade700
                  : AppTheme.secondaryColor,
              ),
            ],
            if (data?.readingValue != null)...[
              GenericChip(
                label: "Reading value: ${data!.readingValue?.toStringAsFixed(3)}",
                labelStyle: Theme.of(context).textTheme.bodySmall,
                color: Colors.blueGrey,
              ),
            ],
          ],
        ),

        Text(
          data?.assetName ?? 'N/A',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final provider = context.read<AssetMeterReadingProvider>();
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
    final provider = context.watch<AssetMeterReadingProvider>();

    return AppShell(
      currentRoute: AppRoutes.assetMeterReading,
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
                            tooltip: 'View Meter Reading History',
                          ),
                        if (provider.hasCreatePermission)
                          ActionButton(
                            onPressed: () => _openCreateModal(context),
                            icon: Icons.add_rounded,
                            color: AppTheme.primaryColor,
                            tooltip: 'Create Meter Reading',
                          ),
                      ],
                    )
                  : null
              : provider.hasCreatePermission && provider.selectedCompanyId != null
                  ? FloatingActionButton(
                      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
                      onPressed: () => _openCreateModal(context),
                      tooltip: 'Create Meter Reading',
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
                title: 'Asset Meter Readings',
                subtitle: provider.selectedCompany?.companyName,
                appBarBottomWidget: PreferredSize(
                  preferredSize: const Size.fromHeight(kToolbarHeight + 6),
                  child: Padding(
                    padding: const EdgeInsets.only(left: 16, right: 16, bottom: 8, top: 6),
                    child: CustomTextFormField(
                      controller: _searchController,
                      hint: 'Search asset code...',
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
                      PermissionFeature.assetMeterReading,
                      PermissionAction.view,
                    ),
                  ),
                ),
              ] else if (provider.listStatus == DataUiStatus.loading || provider.utilsStatus == DataUiStatus.loading) ...[
                const SliverFillRemaining(child: GenericSkeletonLoader(itemCount: 7, itemHeight: 100)),
              ] else if (provider.listStatus == DataUiStatus.error) ...[
                SliverFillRemaining(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(provider.listError ?? 'Failed to load meter readings'),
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
                SliverPadding(
                  padding: const EdgeInsets.only(bottom: 64),
                  sliver: SliverList.builder(
                    itemCount: provider.items.length,
                    itemBuilder: (context, index) {
                      final item = provider.items[index];
                      return AssetMeterReadingListCard(
                        item: item,
                        meterTypeMap: provider.meterTypes,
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

  void _confirmDelete(BuildContext context, AssetMeterReadingListItem item, AssetMeterReadingProvider provider) {

    showDialog(
      context: context,
      builder: (context) => DeleteDialog(
        title: 'Delete Meter Reading',
        subtitle: 'Are you sure you want to delete this meter reading?',
        content: Text(
          '${provider.meterTypes[item.meterType]} Reading: ${item.readingValue} for ${item.assetName} (${item.assetCode})',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        isIrreversible: true,
        onDelete: () {
          provider.deleteReading(item.id.toString());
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
        return Consumer<AssetMeterReadingProvider>(
          builder: (context, provider, _) {
            final companyValues = provider.companies.map((c) => c.companyName).toList();
            final assetValues = provider.assets.map((a) => a.displayLabel).toList();
            final meterTypeValues = provider.meterTypes.values.toList();

            final selectedCompanyName = provider.selectedCompany?.companyName;
            final selectedAssetLabel = provider.assets
                .where((a) => a.id == provider.selectedAssetId)
                .map((a) => a.displayLabel)
                .firstOrNull;
            final selectedMeterTypeDisplay = provider.meterTypes.entries
                .where((e) => e.key == provider.selectedMeterType)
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
                            const FiltersListSkeletonLoader(itemCount: 3),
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
                              label: 'Meter Type',
                              icon: Icons.speed_outlined,
                              width: filterWidth,
                              defaultValue: 'All Meter Types',
                              selectedValue: selectedMeterTypeDisplay,
                              values: meterTypeValues,
                              onChanged: (value) {
                                if (value == null) {
                                  provider.selectMeterType(null);
                                  return;
                                }
                                final match = provider.meterTypes.entries.where((e) => e.value == value).firstOrNull;
                                provider.selectMeterType(match?.key);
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
                                    provider.selectMeterType(null);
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
            'No Company Selected.\nSelect a company from filters to load meter readings.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }

  Widget _emptyView(AssetMeterReadingProvider provider) {
    final isFiltered = provider.selectedAssetId != null ||
        provider.selectedMeterType != null ||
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
              Icon(isFiltered ? Icons.search_off_rounded : Icons.speed_outlined, size: 60),
              const SizedBox(height: 12),
              Text(
                isFiltered ? 'No Results Found' : 'No Meter Readings Found',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                isFiltered
                    ? 'Try adjusting your filters.'
                    : 'No meter readings for the selected company.',
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              if (!isFiltered && provider.hasCreatePermission) ...[
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => _openCreateModal(context),
                  icon: const Icon(Icons.add),
                  label: const Text('Create Meter Reading'),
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

class AssetMeterReadingListCard extends StatelessWidget {
  final AssetMeterReadingListItem item;
  final Map<String, String> meterTypeMap;
  final bool hasDeletePermission;
  final bool hasAuditViewPermission;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;
  final VoidCallback? onViewHistory;

  const AssetMeterReadingListCard({
    super.key,
    required this.item,
    required this.meterTypeMap,
    this.hasDeletePermission = false,
    this.hasAuditViewPermission = false,
    this.onTap,
    this.onDelete,
    this.onViewHistory,
  });

  String get _meterTypeDisplay => meterTypeMap[item.meterType] ?? item.meterType;

  @override
  Widget build(BuildContext context) {
    final canShowMenu = (hasDeletePermission && item.canDelete && onDelete != null) ||
        (hasAuditViewPermission && onViewHistory != null);

    return InkWell(
      onTap: onTap,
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
                      child: GenericChip(
                        label: _meterTypeDisplay,
                        color: item.meterType == 'HOUR_METER'
                            ? Colors.blue
                            : Colors.orange,
                      ),
                    ),
                    Text(
                      "${item.assetName} (${item.assetCode})",
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              if (canShowMenu)
                PopupMenuButton(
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
            ],
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Container(
              margin: const EdgeInsets.only(top: 4, right: 12),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: ShapeDecoration(
                shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(8)),
                color: Theme.of(context).colorScheme.surfaceContainerHighest.withAlpha(120),
              ),
              child: Wrap(
                spacing: 24,
                runSpacing: 4,
                children: [
                  TitleValueText(
                    title: 'Reading value:',
                    value: item.readingValue.toStringAsFixed(3),
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  TitleValueText(
                    title: 'Recorded at:',
                    value: dateFormat('dd MMM yyyy, hh:mm a').format(item.readingAt),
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

// ── Public Reusable: Modal ────────────────────────────────────────────────────

enum AssetMeterReadingModalMode { create, view }

class AssetMeterReadingModal extends StatefulWidget {
  final AssetMeterReadingModalMode mode;
  // For create
  final String? initialCompanyId;
  final int? initialAssetId;
  // For view/edit
  final int? itemId;
  final Future<AssetMeterReadingDetail> Function(int id)? fetchById;
  final Map<String, String> meterTypeMap;
  // Permissions
  final bool canEdit;
  // Callbacks
  final Future<AssetMeterReadingUtils> Function(String? companyId) fetchUtils;
  final Future<void> Function(Map<String, dynamic> data)? onCreate;
  final Future<void> Function(int id, Map<String, dynamic> data)? onUpdate;

  const AssetMeterReadingModal({
    super.key,
    required this.mode,
    this.initialCompanyId,
    this.initialAssetId,
    this.itemId,
    this.fetchById,
    this.meterTypeMap = const {},
    this.canEdit = false,
    required this.fetchUtils,
    this.onCreate,
    this.onUpdate,
  });

  @override
  State<AssetMeterReadingModal> createState() => _AssetMeterReadingModalState();
}

class _AssetMeterReadingModalState extends State<AssetMeterReadingModal> {
  final _formKey = GlobalKey<FormState>();
  final _readingValueController = TextEditingController();
  final _sourceNoteController = TextEditingController();
  final _assetSearchController = TextEditingController();

  bool _isEditMode = false;
  bool _loadingUtils = false;
  bool _loadingDetail = false;
  bool _submitting = false;
  String? _loadError;

  AssetMeterReadingUtils? _utils;
  AssetMeterReadingDetail? _detail;

  String? _selectedCompanyId;
  int? _selectedAssetId;
  String? _selectedMeterType;

  bool get _isCreate => widget.mode == AssetMeterReadingModalMode.create;
  bool get _isViewOnly => widget.mode == AssetMeterReadingModalMode.view && !_isEditMode;

  List<AssetMeterReadingUtilsAsset> get _assets => _utils?.assets ?? [];
  Map<String, String> get _meterTypes => _utils?.meterTypes ?? widget.meterTypeMap;

  @override
  void initState() {
    super.initState();
    _selectedCompanyId = widget.initialCompanyId;
    _selectedMeterType = 'HOUR_METER';
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadInitialData());
  }

  @override
  void dispose() {
    _readingValueController.dispose();
    _sourceNoteController.dispose();
    _assetSearchController.dispose();
    super.dispose();
  }

  Future<void> _loadInitialData() async {
    if (!mounted) return;
    setState(() {
      _loadingUtils = true;
      _loadingDetail = widget.mode == AssetMeterReadingModalMode.view;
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

      if (widget.mode == AssetMeterReadingModalMode.view && widget.itemId != null && widget.fetchById != null) {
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
      _selectedMeterType = _detail!.meterType;
      _readingValueController.text = _detail!.readingValue.toStringAsFixed(3);
      _sourceNoteController.text = _detail!.sourceNote ?? '';
    });
  }

  Map<String, dynamic> _buildCreatePayload() {
    return {
      'asset': _selectedAssetId,
      'meter_type': _selectedMeterType ?? 'HOUR_METER',
      'reading_value': double.parse(_readingValueController.text.trim()),
      if (_sourceNoteController.text.trim().isNotEmpty)
        'source_note': _sourceNoteController.text.trim(),
    };
  }

  Map<String, dynamic> _buildUpdatePayload() {
    return {
      'meter_type': _selectedMeterType,
      'reading_value': double.parse(_readingValueController.text.trim()),
      'source_note': _sourceNoteController.text.trim(),
    };
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    if (_isCreate) {
      if (_selectedAssetId == null) {
        CustomToast.showToast('Please select an asset', type: ToastType.warning);
        return;
      }
      if (_selectedMeterType == null) {
        CustomToast.showToast('Please select a meter type', type: ToastType.warning);
        return;
      }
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
                        : Icons.speed_outlined,
                title: _isCreate
                    ? 'Create Meter Reading'
                    : _isEditMode
                        ? 'Edit Meter Reading'
                        : 'Meter Reading Details',
                onClose: () => Navigator.pop(context),
              ),

              if (_loadingUtils || _loadingDetail) ...[
                const SliverPadding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  sliver: SliverToBoxAdapter(
                    child: FiltersListSkeletonLoader(itemCount: 4),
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

  Widget _detailRow(
    BuildContext context, {
    required String label,
    required Widget value,
  }) {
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
          child: Align(alignment: Alignment.centerLeft, child: value)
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

    final meterTypeDisplay = _meterTypes[detail.meterType] ?? detail.meterType;
    final labelStyle = Theme.of(context).textTheme.bodyMedium;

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
                  label: 'Asset Code',
                  value: GenericChip(
                    label: detail.assetCode,
                    color: Theme.of(context).brightness == Brightness.dark
                        ? AppTheme.secondaryColor.toMaterialColor.shade700
                        : AppTheme.secondaryColor,
                  ),
                ),
                _detailRow(
                  context,
                  label: 'Meter Type',
                  value: GenericChip(
                    label: meterTypeDisplay,
                    color: detail.meterType == 'HOUR_METER' ? Colors.blue : Colors.orange,
                  ),
                ),
                _detailRow(
                  context,
                  label: 'Reading Value',
                  value: Text(
                    detail.readingValue.toStringAsFixed(3),
                    style: labelStyle?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
                _detailRow(
                  context,
                  label: 'Recorded At',
                  value: Text(
                    dateFormat('dd MMM yyyy, hh:mm a').format(detail.readingAt),
                    style: labelStyle,
                  ),
                ),
                if (detail.sourceNote != null)...[
                  _detailRow(
                    context,
                    label: 'Source Note',
                    value: Text(detail.sourceNote!.isNotEmpty ? detail.sourceNote! : 'N/A', style: labelStyle),
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 16),

          if (widget.canEdit)...[
            ElevatedButton.icon(
              onPressed: _enterEditMode,
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Edit'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildFormBody(BuildContext context) {
    final meterTypeValues = _meterTypes.values.toList();
    final selectedMeterTypeDisplay = _meterTypes[_selectedMeterType];

    final assetValues = _assets.map((a) => a.displayLabel).toList();
    final selectedAssetLabel = _assets.where((a) => a.id == _selectedAssetId).map((a) => a.displayLabel).firstOrNull;

    return SliverPadding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      sliver: SliverList.list(
        children: [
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

          // Meter Type
          SearchableDropdown(
            isDense: false,
            isRequired: true,
            label: 'Meter Type',
            icon: Icons.speed_outlined,
            values: meterTypeValues,
            defaultValue: 'Select Meter Type',
            selectedValue: selectedMeterTypeDisplay,
            onChanged: (val) {
              if (val == null) {
                setState(() => _selectedMeterType = null);
                return;
              }
              final match = _meterTypes.entries.where((e) => e.value == val).firstOrNull;
              setState(() => _selectedMeterType = match?.key);
            },
          ),
          const SizedBox(height: 16),

          // Reading Value
          CustomTextFormField(
            controller: _readingValueController,
            label: 'Reading Value',
            hint: 'e.g: 123.456',
            isRequired: true,
            textInputType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [InputFormatting.toDecimalPlaces(decimalPlaces: 3)],
            validator: (v) {
              if (v == null || v.isEmpty) return 'Reading value is required';
              if (double.tryParse(v) == null) return 'Enter a valid number';
              return null;
            },
          ),
          const SizedBox(height: 16),

          // Source Note
          CustomTextFormField(
            controller: _sourceNoteController,
            label: 'Source Note',
            hint: 'Optional note...',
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
                              _readingValueController.clear();
                              _sourceNoteController.clear();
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
