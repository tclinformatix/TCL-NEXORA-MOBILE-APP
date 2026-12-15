import 'dart:async';
import 'dart:developer';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:nexora/models/assetManagement/asset_category_models.dart';
import 'package:nexora/models/assetManagement/asset_models.dart';
import 'package:nexora/models/assetManagement/asset_subcategory_models.dart';
import 'package:nexora/providers/assetManagementProviders/asset_provider.dart';
import 'package:nexora/screens/app_shell.dart';
import 'package:nexora/utils/color_resolver.dart';
import 'package:nexora/widgets/filters/searchable_dropdown.dart';
import 'package:nexora/widgets/general/text_item_display_widgets.dart';
import 'package:provider/provider.dart';

import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../models/permission_models.dart';
import '../../routes/app_routes.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/color_utils.dart';
import '../../utils/input_formatting.dart';
import 'asset_details_screen.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/outlined_cards.dart';
import '../../widgets/dialogs/confirmation_dialogs.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/pagination_navigation_widget.dart';
import '../../widgets/general/show_toast_message.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/loaders/skeleton/filters_list_skeleton_loader.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../../utils/string_transformations.dart';
import '../../utils/date_formats.dart';

class AssetScreen extends StatefulWidget {
  const AssetScreen({super.key});

  @override
  State<AssetScreen> createState() => _AssetScreenState();
}

class _AssetScreenState extends State<AssetScreen> {
  final TextEditingController _jumpController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();

  final TextEditingController _filterCategorySearchController = TextEditingController();
  final TextEditingController _filterSubCategorySearchController = TextEditingController();
  final TextEditingController _filterLocationSearchController = TextEditingController();
  final TextEditingController _filterProjectSearchController = TextEditingController();
  final TextEditingController _filterCustodianSearchController = TextEditingController();

  Timer? _searchDebounce;

  Future<void> _refresh() async {
    final provider = context.read<AssetProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted) return;
    if (!provider.hasViewPermission) return;
    await provider.fetchUtils();
    if (!mounted) return;
    if (provider.selectedCompanyId == null) return;
    await provider.fetchAssets();
  }

  void _openModelHistoryModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => const AuditHistoryModal(
        baseEndpoint: ApiEndpoints.assetHistory,
        fallbackModelName: 'Asset',
      ),
    );
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<AssetProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<AssetProvider>().clearSearch();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final provider = context.read<AssetProvider>();
      await provider.checkActionPermissions(context: context, forceRefresh: true);
      if (!mounted) return;
      if (!provider.hasViewPermission) return;
      await provider.fetchUtils();
      if (!mounted) return;
      final args = ModalRoute.of(context)?.settings.arguments;
      if (args is Map<String, dynamic>) {
        if (args['categoryId'] != null) {
          unawaited(provider.selectCategory(args['categoryId']));
        }
        if (args['subCategoryId'] != null) {
          unawaited(provider.selectSubCategory(args['subCategoryId']));
        }
      }
      else {
        if (provider.selectedCompanyId == null) return;
        await provider.fetchAssets();
      }
    });
  }

  @override
  void dispose() {
    _jumpController.dispose();
    _searchController.dispose();
    _filterCategorySearchController.dispose();
    _filterSubCategorySearchController.dispose();
    _filterLocationSearchController.dispose();
    _filterProjectSearchController.dispose();
    _filterCustodianSearchController.dispose();
    _searchDebounce?.cancel();
    super.dispose();
  }

  Future<void> _openCreateModal(BuildContext context) async {
    final provider = context.read<AssetProvider>();

    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => AssetFormModal(
        mode: AssetFormMode.create,
        companyId: provider.selectedCompanyId ?? '',
        fetchUtils: provider.fetchUtilsForModal,
      ),
    );

    if (result == null || !context.mounted) return;
    await provider.createAsset(result);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AssetProvider>();

    return AppShell(
      currentRoute: AppRoutes.asset,
      endDrawer: _buildFilters(),
      bottomNavBar: provider.assets.isNotEmpty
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
              isLoading: provider.assetListStatus == DataUiStatus.loading,
              jumpController: _jumpController,
            )
          : null,
      floatingActionButton: provider.assetListStatus == DataUiStatus.loading
          ? null
          : provider.assets.isNotEmpty && provider.assetListStatus == DataUiStatus.loaded
              ? provider.hasCreatePermission || provider.hasAuditViewModelPermission
                  ? ExpandableFab(
                      children: [
                        if (provider.hasAuditViewModelPermission)
                          ActionButton(
                            onPressed: () => _openModelHistoryModal(context),
                            icon: Icons.history_rounded,
                            color: AppTheme.secondaryColor,
                            tooltip: 'View Asset History',
                          ),
                        if (provider.hasCreatePermission)
                          ActionButton(
                            onPressed: () => _openCreateModal(context),
                            icon: Icons.add_rounded,
                            color: AppTheme.primaryColor,
                            tooltip: 'Create Asset',
                          ),
                      ],
                    )
                  : null
              : provider.hasCreatePermission && provider.selectedCompanyId != null
                  ? FloatingActionButton(
                      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
                      onPressed: () => _openCreateModal(context),
                      tooltip: 'Create Asset',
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
                  title: 'Assets',
                  subtitle: provider.selectedCompany?.companyName,
                  appBarBottomWidget: PreferredSize(
                    preferredSize: const Size.fromHeight(kToolbarHeight + 6),
                    child: Padding(
                      padding: const EdgeInsets.only(left: 16, right: 16, bottom: 8, top: 6),
                      child: CustomTextFormField(
                        controller: _searchController,
                        hint: 'Name, Code, Category...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffix: _searchController.text.isNotEmpty
                            ? IconButton(
                                onPressed: _clearSearch,
                                icon: const Icon(Icons.close_rounded),
                              )
                            : null,
                        suffixIcon: IconButton(
                          tooltip: 'Asset Filters',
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
                        PermissionFeature.asset,
                        PermissionAction.view,
                      ),
                    ),
                  ),
                ] else if (provider.assetListStatus == DataUiStatus.loading || provider.utilsStatus == DataUiStatus.loading) ...[
                  const SliverFillRemaining(child: GenericSkeletonLoader(itemCount: 7, itemHeight: 110)),
                ] else if (provider.assetListStatus == DataUiStatus.error) ...[
                  SliverFillRemaining(
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(provider.assetListError ?? 'Failed to load assets'),
                      ),
                    ),
                  ),
                ] else if (provider.selectedCompanyId == null) ...[
                  _noCompanySelectedView(),
                ] else if (provider.assetListStatus == DataUiStatus.empty) ...[
                  _noItemsView(),
                ] else if (provider.assetListStatus == DataUiStatus.initial) ...[
                  const SliverToBoxAdapter(child: SizedBox.shrink()),
                ] else ...[
                  _buildListView(provider.assets, provider),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildListView(List<AssetListItem> items, AssetProvider provider) {
    return SliverPadding(
      padding: const EdgeInsets.only(bottom: 64),
      sliver: SliverList.builder(
        itemCount: items.length,
        itemBuilder: (context, index) => _AssetListCard(
          asset: items[index],
          fetchHistory: () => provider.fetchHistoryById(id: items[index].id.toString(), force: true),
          deleteAsset: () => provider.deleteAsset(items[index].id.toString()),
        ),
      ),
    );
  }

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        double filterWidth = constraints.maxWidth > 600 ? 300 : constraints.maxWidth;
        return Consumer<AssetProvider>(
          builder: (context, provider, _) {
            final companyValues = provider.filterCompanies
                .map((e) => e.companyName)
                .where((e) => e.isNotEmpty)
                .toList()
              ..sort();

            final categoryValues = provider.filterCategories
                .map((e) => e.name)
                .where((e) => e.isNotEmpty)
                .toList();

            final subCategoryValues = provider.filterSubCategories
                .map((e) => e.name)
                .where((e) => e.isNotEmpty)
                .toList();

            final locationValues = provider.filterLocations
                .map((e) => e.locationName)
                .where((e) => e.isNotEmpty)
                .toList();

            final projectValues = provider.filterProjects
                .map((e) => e.name)
                .where((e) => e.isNotEmpty)
                .toList();

            final custodianValues = provider.filterEmployees
                .map((e) => "${e.employeeFullName} (${e.employeeId})")
                .toList();

            final statusValues = provider.assetStatusMap.values
                .map((e) => e.toString())
                .toList();

            final selectedCategoryName = provider.selectedCategory?.name;
            final selectedSubCategoryName = provider.filterSubCategories
                .where((s) => s.id.toString() == provider.selectedSubCategoryId)
                .map((s) => s.name)
                .firstOrNull;
            final selectedLocationName = provider.filterLocations
                .where((l) => l.id == provider.selectedLocationId)
                .map((l) => l.locationName)
                .firstOrNull;
            final selectedProjectName = provider.filterProjects
                .where((p) => p.code == provider.selectedProjectCode)
                .map((p) => p.name)
                .firstOrNull;
            final selectedCustodianName = provider.filterEmployees
                .where((e) => e.employeeId == provider.selectedCustodianId)
                .map((e) => "${e.employeeFullName} (${e.employeeId})")
                .firstOrNull;
            final selectedStatusDisplay = provider.assetStatusMap.entries
                .where((e) => e.key == provider.selectedStatus)
                .map((e) => e.value.toString())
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
                          if (provider.utilsStatus == DataUiStatus.empty) ...[
                            const SizedBox.shrink(),
                          ]
                          else...[
                            if (provider.utilsStatus == DataUiStatus.initial) ...[
                              const FiltersListSkeletonLoader(itemCount: 3),
                            ]
                            else if (provider.utilsStatus == DataUiStatus.error) ...[
                              OutlinedErrorCard(
                                title: 'Filter Data Error',
                                message: provider.utilsError ?? 'Failed to load filter data',
                                isExpanded: true,
                              ),
                            ]
                            else...[
                                SearchableDropdown(
                                  isDense: false,
                                  label: 'Company',
                                  icon: Icons.apartment_rounded,
                                  width: filterWidth,
                                  defaultValue: 'Select Company',
                                  selectedValue: provider.selectedCompany?.companyName,
                                  values: companyValues,
                                  onChanged: (value) {
                                    if (value == null) { provider.selectCompany(null); return; }
                                    final matches = provider.filterCompanies.where((c) => c.companyName == value).toList();
                                    provider.selectCompany(matches.isEmpty ? null : matches.first.id);
                                  },
                                ),

                                const SizedBox(height: 12),

                                SearchableDropdown(
                                  isDense: false,
                                  isLoading: provider.utilsStatus == DataUiStatus.loading && provider.filterCategories.isEmpty,
                                  enabled: provider.selectedCompanyId != null,
                                  label: 'Category',
                                  icon: Icons.category_outlined,
                                  width: filterWidth,
                                  searchController: _filterCategorySearchController,
                                  defaultValue: 'All Categories',
                                  selectedValue: selectedCategoryName,
                                  values: categoryValues,
                                  onChanged: (value) {
                                    if (value == null) { provider.selectCategory(null); return; }
                                    final matches = provider.filterCategories.where((c) => c.name == value).toList();
                                    provider.selectCategory(matches.isEmpty ? null : matches.first.id.toString());
                                  },
                                ),

                                const SizedBox(height: 12),
                                SearchableDropdown(
                                  isDense: false,
                                  isLoading: provider.utilsStatus == DataUiStatus.loading && provider.filterSubCategories.isEmpty,
                                  enabled: provider.selectedCompanyId != null && provider.selectedCategoryId != null,
                                  label: 'Sub-Category',
                                  icon: Icons.subdirectory_arrow_right_rounded,
                                  width: filterWidth,
                                  searchController: _filterSubCategorySearchController,
                                  defaultValue: 'All Sub-Categories',
                                  selectedValue: selectedSubCategoryName,
                                  values: subCategoryValues,
                                  onChanged: (value) {
                                    if (value == null) { provider.selectSubCategory(null); return; }
                                    final matches = provider.filterSubCategories.where((s) => s.name == value).toList();
                                    provider.selectSubCategory(matches.isEmpty ? null : matches.first.id.toString());
                                  },
                                ),

                                const SizedBox(height: 12),
                                SearchableDropdown(
                                  isDense: false,
                                  isLoading: provider.utilsStatus == DataUiStatus.loading && provider.filterLocations.isEmpty,
                                  enabled: provider.selectedCompanyId != null,
                                  label: 'Current Location',
                                  icon: Icons.location_on_outlined,
                                  width: filterWidth,
                                  searchController: _filterLocationSearchController,
                                  defaultValue: 'All Locations',
                                  selectedValue: selectedLocationName,
                                  values: locationValues,
                                  onChanged: (value) {
                                    if (value == null) { provider.selectLocation(null); return; }
                                    final matches = provider.filterLocations.where((l) => l.locationName == value).toList();
                                    provider.selectLocation(matches.isEmpty ? null : matches.first.id);
                                  },
                                ),

                                const SizedBox(height: 12),
                                SearchableDropdown(
                                  isDense: false,
                                  isLoading: provider.utilsStatus == DataUiStatus.loading && provider.filterProjects.isEmpty,
                                  enabled: provider.selectedCompanyId != null,
                                  label: 'Project',
                                  icon: Icons.work_outline_rounded,
                                  width: filterWidth,
                                  defaultValue: 'All Projects',
                                  selectedValue: selectedProjectName,
                                  values: projectValues,
                                  onChanged: (value) {
                                    if (value == null) { provider.selectProject(null); return; }
                                    final matches = provider.filterProjects.where((p) => p.name == value).toList();
                                    provider.selectProject(matches.isEmpty ? null : matches.first.code);
                                  },
                                ),


                                const SizedBox(height: 12),
                                SearchableDropdown(
                                  isDense: false,
                                  isLoading: provider.utilsStatus == DataUiStatus.loading && provider.filterEmployees.isEmpty,
                                  enabled: provider.selectedCompanyId != null,
                                  label: 'Custodian',
                                  icon: Icons.person_outline_rounded,
                                  width: filterWidth,
                                  searchController: _filterCustodianSearchController,
                                  defaultValue: 'All Custodians',
                                  selectedValue: selectedCustodianName,
                                  values: custodianValues,
                                  onChanged: (value) {
                                    if (value == null) { provider.selectCustodian(null); return; }
                                    final matches = provider.filterEmployees.where((e) => "${e.employeeFullName} (${e.employeeId})" == value).toList();
                                    log(matches.toString(), name: 'Custodian Matches');
                                    provider.selectCustodian(matches.isEmpty ? null : matches.first.employeeId);
                                  },
                                ),

                                const SizedBox(height: 12),

                                SearchableDropdown(
                                  isDense: false,
                                  isLoading: provider.utilsStatus == DataUiStatus.loading && provider.assetStatusMap.isEmpty,
                                  enabled: provider.selectedCompanyId != null,
                                  label: 'Status',
                                  icon: Icons.flag_outlined,
                                  width: filterWidth,
                                  defaultValue: 'All Statuses',
                                  selectedValue: selectedStatusDisplay,
                                  values: statusValues,
                                  onChanged: (value) {
                                    if (value == null) { provider.selectStatus(null); return; }
                                    final matches = provider.assetStatusMap.entries.where((e) => e.value.toString() == value).toList();
                                    provider.selectStatus(matches.isEmpty ? null : matches.first.key);
                                  },
                                ),
                              ],

                            const Divider(height: 40),

                            if (provider.selectedCompanyId != null)
                              Align(
                                alignment: AlignmentDirectional.centerEnd,
                                child: ElevatedButton(
                                  onPressed: () {
                                    provider.selectStatus(null);
                                    provider.selectCategory(null);
                                    provider.selectSubCategory(null);
                                    provider.selectLocation(null);
                                    provider.selectProject(null);
                                    provider.selectCustodian(null);
                                    provider.selectCompany(provider.filterCompanies.firstOrNull?.id);
                                    _searchController.clear();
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

  Widget _noCompanySelectedView() {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            'No Company Selected.\nSelect a company from filters to load Assets.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }

  Widget _noItemsView() {
    final provider = context.read<AssetProvider>();
    final isFiltered = _searchController.text.isNotEmpty ||
        provider.selectedCategoryId != null ||
        provider.selectedSubCategoryId != null ||
        provider.selectedLocationId != null ||
        provider.selectedProjectCode != null ||
        provider.selectedCustodianId != null ||
        provider.selectedStatus != null;

    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(isFiltered ? Icons.search_off_rounded : Icons.inventory_2_outlined, size: 60),
              const SizedBox(height: 12),
              Text(
                isFiltered ? 'No Results Found' : 'No Assets Found',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                isFiltered
                    ? 'Try adjusting your search or filters.'
                    : 'No assets for the selected company. Create the first one.',
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              if (!isFiltered && provider.hasCreatePermission) ...[
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => _openCreateModal(context),
                  icon: const Icon(Icons.add),
                  label: const Text('Create Asset'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ── Asset List Card ───────────────────────────────────────────────────────────

class _AssetListCard extends StatelessWidget {
  final AssetListItem asset;
  final VoidCallback? fetchHistory;
  final VoidCallback? deleteAsset;
  const _AssetListCard({required this.asset, this.fetchHistory, this.deleteAsset});

  void _openHistoryModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<AssetProvider>(
        builder: (context, provider, _) {
          return AuditHistoryByIdModal(
            fetchAuditHistory: fetchHistory!,
            title: 'Asset History',
            moduleHeaderWidget: _historyHeader(context, provider.historyById?.moduleData),
            data: provider.historyById,
            status: provider.historyByIdStatus,
            error: provider.historyByIdError,
          );
        },
      ),
    );
  }

  Widget _historyHeader(BuildContext context, AssetHistoryByIdData? data) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        if (data?.assetCode != null)
          GenericChip(
            label: data!.assetCode,
            color: Theme.of(context).brightness == Brightness.dark
                ? AppTheme.secondaryColor.toMaterialColor.shade700
                : AppTheme.secondaryColor,
          ),
        Text(
          data?.name ?? 'N/A',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.read<AssetProvider>();
    return InkWell(
      onTap: () {
        final companyId = context.read<AssetProvider>().selectedCompanyId ?? '';
        Navigator.push(context, MaterialPageRoute(
          builder: (context) => AssetDetailsScreen(
            assetId: asset.id.toString(),
            companyId: companyId,
          ),
        ));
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
                            label: asset.assetCode,
                            color: Theme.of(context).brightness == Brightness.dark
                                ? AppTheme.secondaryColor.toMaterialColor.shade700
                                : AppTheme.secondaryColor,
                          ),
                          SolidColorChip(
                            label: asset.status.split('_').map((e) => e.capitalize()).join(' '),
                            color: ColorResolver.assetStatusColor(asset.status),
                            fontSize: Theme.of(context).textTheme.labelLarge?.fontSize,
                          ),
                        ],
                      ),
                    ),
                    Text(
                      asset.name,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),

              if (provider.hasDeletePermission && deleteAsset != null && provider.hasAuditViewModelPermission && fetchHistory != null)...[
                const SizedBox(width: 8),
                PopupMenuButton(
                  itemBuilder: (context) => [
                    if (provider.hasDeletePermission && deleteAsset != null)...[
                      PopupMenuItem(
                        onTap: () {
                          showDialog(
                            context: context,
                            builder: (context) => DeleteDialog(
                              title: 'Delete Asset',
                              subtitle: 'Are you sure you want to delete this asset?',
                              content: Text(
                                asset.name,
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                              ),
                              isIrreversible: true,
                              onDelete: () {
                                deleteAsset!();
                                if (!context.mounted) return;
                                Navigator.pop(context);
                              },
                            ),
                          );
                        },
                        child: const Text('Delete'),
                      ),
                    ],

                    if (provider.hasAuditViewPermission && fetchHistory != null)...[
                      PopupMenuItem(
                        onTap: () => _openHistoryModal(context),
                        child: const Text('View History'),
                      ),
                    ],
                  ],
                ),
              ],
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
                    title: 'Category:',
                    value: asset.categoryName,
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  TitleValueText(
                    title: 'Sub-Category:',
                    value: asset.subCategoryName,
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  TitleValueText(
                    title: 'Cost:',
                    value: asset.purchaseCost.toStringAsFixed(2),
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  if (asset.custodian != null)
                    TitleValueText(
                      title: 'Custodian:',
                      value: asset.custodian!,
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

// ── Asset Form Modal ──────────────────────────────────────────────────────────

enum AssetFormMode { create, edit }

class AssetFormModal extends StatefulWidget {
  final AssetFormMode mode;
  final String companyId;
  final Future<AssetUtilsResponse> Function(String companyId, {String? categoryId}) fetchUtils;
  final AssetDetailModel? existingItem;

  const AssetFormModal({
    super.key,
    required this.mode,
    required this.companyId,
    required this.fetchUtils,
    this.existingItem,
  });

  @override
  State<AssetFormModal> createState() => _AssetFormModalState();
}

class _AssetFormModalState extends State<AssetFormModal> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _categorySearchController = TextEditingController();
  final _subCategorySearchController = TextEditingController();
  final _locationSearchController = TextEditingController();
  final _projectSearchController = TextEditingController();
  final _custodianSearchController = TextEditingController();

  AssetUtilsResponse? _utils;
  bool _loadingUtils = false;
  bool _loadingSubCats = false;
  String? _utilsError;

  List<AssetSubCategoryDetailModel> _subCategories = [];

  String? _selectedCategoryId;
  String? _selectedSubCategoryId;
  String? _selectedLocationId;
  String? _selectedProjectCode;
  String? _selectedCustodianId;

  Map<String, String> _effectiveRequirements = {};

  final Map<String, TextEditingController> _textControllers = {};
  final Map<String, TextEditingController> _dateControllers = {};
  final Map<String, String?> _dropdownValues = {};
  final Map<String, DateTime?> _dateValues = {};

  static const _dateFieldKeys = ['purchase_date', 'warranty_end_date', 'registration_expiry', 'insurance_expiry'];
  static const _boolFieldKeys = ['requires_fuel_log', 'requires_meter_log', 'requires_work_log'];
  static const _numberFieldKeys = ['year_of_manufacture'];

  static bool _isDateField(String key) => _dateFieldKeys.contains(key);
  static bool _isBoolField(String key) => _boolFieldKeys.contains(key);
  static bool _isLandAreaUnitField(String key) => key == 'land_area_unit';
  static bool _isNumberField(String key) => _numberFieldKeys.contains(key);

  bool get _isCreate => widget.mode == AssetFormMode.create;

  List<AssetCategoryListItem> get _categories => _utils?.assetCategories ?? [];
  List<UtilsCompanyLocationModel> get _locations => _utils?.locations ?? [];
  List<UtilsProjectModel> get _projects => _utils?.projects ?? [];
  List<UtilsEmployeeModel> get _employees => _utils?.employees ?? [];
  Map<String, dynamic> get _landAreaUnitsMap => _utils?.landAreaUnitsMap ?? {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadInitialData());
  }

  Future<void> _loadInitialData() async {
    if (!mounted) return;
    setState(() {
      _loadingUtils = true;
      _utilsError = null;
    });
    try {
      final categoryId = widget.mode == AssetFormMode.edit
          ? widget.existingItem?.categoryId.toString()
          : null;
      final utils = await widget.fetchUtils(widget.companyId, categoryId: categoryId);
      if (!mounted) return;
      setState(() {
        _utils = utils;
        _subCategories = utils.assetSubCategories ?? [];
        _loadingUtils = false;
      });
      if (widget.mode == AssetFormMode.edit && widget.existingItem != null) {
        _prefillEditMode(widget.existingItem!);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingUtils = false;
        _utilsError = 'Failed to load form data. Please try again.';
      });
    }
  }

  void _prefillEditMode(AssetDetailModel item) {
    _nameController.text = item.name;
    _selectedCategoryId = item.categoryId.toString();
    _selectedSubCategoryId = item.subCategoryId.toString();
    _selectedLocationId = item.currentLocationId;
    _selectedProjectCode = item.projectId;
    _selectedCustodianId = item.custodianId;

    final match = _subCategories.where((s) => s.id.toString() == _selectedSubCategoryId).firstOrNull;
    if (match != null) {
      _effectiveRequirements = _buildEffectiveRequirements(match);
      _initDynamicFields();
      _populateFromExisting(item);
    }
    setState(() {});
  }

  @override
  void dispose() {
    _nameController.dispose();
    _categorySearchController.dispose();
    _subCategorySearchController.dispose();
    _locationSearchController.dispose();
    _projectSearchController.dispose();
    _custodianSearchController.dispose();
    for (var c in _textControllers.values) { c.dispose(); }
    for (var c in _dateControllers.values) { c.dispose(); }
    super.dispose();
  }

  Future<void> _onCategoryChanged(String? categoryId) async {
    if (categoryId == _selectedCategoryId) return;
    _subCategorySearchController.clear();
    setState(() {
      _selectedCategoryId = categoryId;
      _selectedSubCategoryId = null;
      _subCategories = [];
      _selectedLocationId = null;
      _selectedProjectCode = null;
      _selectedCustodianId = null;
      _effectiveRequirements = {};
      _clearDynamicFields();
    });

    if (categoryId == null) return;

    setState(() => _loadingSubCats = true);
    try {
      final utils = await widget.fetchUtils(widget.companyId, categoryId: categoryId);
      if (!mounted) return;
      setState(() {
        _utils = utils;
        _subCategories = utils.assetSubCategories ?? [];
        _loadingSubCats = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingSubCats = false);
    }
  }

  void _onSubCategoryChanged(String? subCategoryId) {
    if (subCategoryId == _selectedSubCategoryId) return;
    final match = _subCategories.where((s) => s.id.toString() == subCategoryId).firstOrNull;
    setState(() {
      _selectedSubCategoryId = subCategoryId;
      _clearDynamicFields();
      if (match != null) {
        _effectiveRequirements = _buildEffectiveRequirements(match);
        _initDynamicFields();
      } else {
        _effectiveRequirements = {};
      }
    });
  }

  Map<String, String> _buildEffectiveRequirements(AssetSubCategoryDetailModel subCat) {
    final map = <String, String>{};
    for (var f in subCat.inheritedFieldRequirements) {
      map[f.fieldName] = f.requirement;
    }
    for (var f in subCat.fieldRequirements) {
      map[f.fieldName] = f.requirement;
    }
    return map;
  }

  void _initDynamicFields() {
    for (var entry in _effectiveRequirements.entries) {
      if (entry.value.toLowerCase() == 'hidden') continue;
      final key = fieldKeyAliases[entry.key.toLowerCase()];
      if (key == null) continue;
      if (_isDateField(key)) {
        _dateControllers.putIfAbsent(key, () => TextEditingController());
      } else if (!_isBoolField(key) && !_isLandAreaUnitField(key)) {
        _textControllers.putIfAbsent(key, () => TextEditingController());
      }
    }
  }

  void _populateFromExisting(AssetDetailModel item) {
    final textValues = <String, String?>{
      'brand': item.brand,
      'model': item.model,
      'serial_no': item.serialNumber,
      'year_of_manufacture': item.yearOfManufacture?.toString() ?? "",
      'chassis_no': item.chassisNumber,
      'engine_no': item.engineNumber,
      'registration_no': item.registrationNumber,
      'address': item.address,
      'land_area': item.landArea,
      'gps_coordinates': item.gpsCoordinates,
      'ip_address': item.ipAddress,
      'mac_address': item.macAddress,
      'hostname': item.hostName,
      'os_version': item.osVersion,
      'capacity': item.capacity,
      'capacity_unit': item.capacityUnit,
      'insurance_policy_no': item.insurancePolicyNumber,
      'insured_value': item.insuredValue,
      'purchase_cost': item.purchaseCost?.toStringAsFixed(2),
    };
    for (var entry in textValues.entries) {
      if (_textControllers.containsKey(entry.key) && entry.value != null && entry.value!.isNotEmpty) {
        _textControllers[entry.key]!.text = entry.value!;
      }
    }

    final dateValues = <String, DateTime?>{
      'purchase_date': item.purchaseDate,
      'warranty_end_date': item.warrantyEndDate,
      'registration_expiry': item.registrationExpiryDate != null ? _tryParseDate(item.registrationExpiryDate!) : null,
      'insurance_expiry': item.insuranceExpiryDate != null ? _tryParseDate(item.insuranceExpiryDate!) : null,
    };
    for (var entry in dateValues.entries) {
      if (_dateControllers.containsKey(entry.key) && entry.value != null) {
        _dateValues[entry.key] = entry.value;
        _dateControllers[entry.key]!.text = DateFormat('yyyy-MM-dd').format(entry.value!);
      }
    }

    for (var entry in _effectiveRequirements.entries) {
      if (entry.value.toLowerCase() == 'hidden') continue;
      final key = fieldKeyAliases[entry.key.toLowerCase()];
      if (key == null || !_isBoolField(key)) continue;
      final boolVal = switch (key) {
        'requires_fuel_log' => item.requiresFuelLog,
        'requires_meter_log' => item.requiresMeterLog,
        'requires_work_log' => item.requiresWorkLog,
        _ => null,
      };
      if (boolVal != null) _dropdownValues[key] = boolVal ? 'Yes' : 'No';
    }

    if (item.landAreaUnitDisplay != null && item.landAreaUnitDisplay!.isNotEmpty) {
      _dropdownValues['land_area_unit'] = item.landAreaUnitDisplay;
    }
  }

  DateTime? _tryParseDate(String dateStr) {
    try { return DateTime.parse(dateStr).toLocal(); } catch (_) { return null; }
  }

  void _clearDynamicFields() {
    for (var c in _textControllers.values) { c.dispose(); }
    _textControllers.clear();
    for (var c in _dateControllers.values) { c.dispose(); }
    _dateControllers.clear();
    _dropdownValues.clear();
    _dateValues.clear();
  }

  Map<String, dynamic> _buildPayload() {
    final payload = <String, dynamic>{
      'company': widget.companyId,
      'category': _selectedCategoryId,
      'sub_category': _selectedSubCategoryId,
      'name': _nameController.text.trim(),
      if (_selectedLocationId != null) 'current_location': _selectedLocationId,
      if (_selectedProjectCode != null) 'project': _selectedProjectCode,
      if (_selectedCustodianId != null) 'custodian': _selectedCustodianId,
    };

    for (var entry in _effectiveRequirements.entries) {
      if (entry.value.toLowerCase() == 'hidden') continue;
      final key = fieldKeyAliases[entry.key.toLowerCase()];
      if (key == null) continue;

      if (_isDateField(key)) {
        final date = _dateValues[key];
        if (date != null) payload[key] = DateFormat('yyyy-MM-dd').format(date);
      } else if (_isBoolField(key)) {
        final val = _dropdownValues[key];
        if (val != null) payload[key] = val == 'Yes';
      } else if (_isLandAreaUnitField(key)) {
        final displayVal = _dropdownValues[key];
        if (displayVal != null) {
          final unitKey = _landAreaUnitsMap.entries
              .where((e) => e.value.toString() == displayVal)
              .map((e) => e.key)
              .firstOrNull;
          if (unitKey != null) payload[key] = unitKey;
        }
      } else {
        final val = _textControllers[key]?.text.trim();
        if (val != null && val.isNotEmpty) payload[key] = val;
      }
    }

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
                icon: _isCreate ? Icons.add_circle_outline_rounded : Icons.edit_outlined,
                title: _isCreate ? 'Create Asset' : 'Edit Asset',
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
              ] else ...[
                _buildFormBody(context),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFormBody(BuildContext context) {
    final categoryValues = _categories.map((e) => e.name).toList();
    final locationValues = _locations.map((e) => e.locationName).toList();
    final projectValues = _projects.map((e) => "${e.name} (${e.code})").toList();
    final custodianValues = _employees.map((e) => "${e.employeeFullName} (${e.employeeId})").toList();

    final selectedCategoryName = _categories
        .where((c) => c.id.toString() == _selectedCategoryId)
        .map((c) => c.name)
        .firstOrNull;
    final selectedLocationName = _locations
        .where((l) => l.id == _selectedLocationId)
        .map((l) => l.locationName)
        .firstOrNull;
    final selectedProject = _projects
        .where((p) => p.code == _selectedProjectCode)
        .map((p) => "${p.name} (${p.code})")
        .firstOrNull;
    final selectedCustodianName = _employees
        .where((e) => e.employeeId == _selectedCustodianId)
        .map((e) => "${e.employeeFullName} (${e.employeeId})")
        .firstOrNull;

    final bool categorySelected = _selectedCategoryId != null;

    return SliverPadding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      sliver: SliverList.list(
        children: [
          // Category and Sub-Category — locked after creation
          if (_isCreate) ...[
            SearchableDropdown(
              isDense: false,
              isRequired: true,
              label: 'Category',
              values: categoryValues,
              defaultValue: 'Select Category',
              selectedValue: selectedCategoryName,
              searchController: _categorySearchController,
              onChanged: (val) {
                if (val == null) {
                  _onCategoryChanged(null);
                  _categorySearchController.clear();
                  return;
                }
                final matches = _categories.where((c) => c.name == val).toList();
                _onCategoryChanged(matches.isEmpty ? null : matches.first.id.toString());
                _categorySearchController.clear();
              },
            ),
            const SizedBox(height: 16),

            _buildSubCategoryDropdown(),
            const SizedBox(height: 16),
          ],

          // Name
          CustomTextFormField(
            controller: _nameController,
            label: 'Name',
            hint: 'e.g: Dell Laptop XPS 13',
            isRequired: true,
            validator: (v) {
              if (v == null || v.isEmpty) return 'Name is required';
              return null;
            },
          ),
          const SizedBox(height: 16),

          // Current Location
          if (locationValues.isNotEmpty) ...[
            SearchableDropdown(
              isDense: false,
              enabled: categorySelected,
              label: 'Current Location',
              values: locationValues,
              defaultValue: 'Select Location',
              selectedValue: selectedLocationName,
              searchController: _locationSearchController,
              onChanged: (val) {
                if (val == null) {
                  setState(() => _selectedLocationId = null);
                  _locationSearchController.clear();
                  return;
                }
                final matches = _locations.where((l) => l.locationName == val).toList();
                setState(() => _selectedLocationId = matches.isEmpty ? null : matches.first.id);
                _locationSearchController.clear();
              },
            ),
            const SizedBox(height: 16),
          ],

          // Project
          if (projectValues.isNotEmpty) ...[
            SearchableDropdown(
              isDense: false,
              enabled: categorySelected,
              label: 'Project',
              values: projectValues,
              defaultValue: 'Select Project',
              selectedValue: selectedProject,
              searchController: _projectSearchController,
              onChanged: (val) {
                if (val == null) {
                  setState(() => _selectedProjectCode = null);
                  _projectSearchController.clear();
                  return;
                }
                final matches = _projects.where((p) => "${p.name} (${p.code})" == val).toList();
                setState(() => _selectedProjectCode = matches.isEmpty ? null : matches.first.code);
                _projectSearchController.clear();
              },
            ),
            const SizedBox(height: 16),
          ],

          // Custodian
          if (custodianValues.isNotEmpty) ...[
            SearchableDropdown(
              isDense: false,
              enabled: categorySelected,
              label: 'Custodian',
              values: custodianValues,
              defaultValue: 'Select Custodian',
              selectedValue: selectedCustodianName,
              searchController: _custodianSearchController,
              onChanged: (val) {
                if (val == null) {
                  setState(() => _selectedCustodianId = null);
                  _custodianSearchController.clear();
                  return;
                }
                final matches = _employees.where((e) => "${e.employeeFullName} (${e.employeeId})" == val).toList();
                setState(() => _selectedCustodianId = matches.isEmpty ? null : matches.first.employeeId);
                _custodianSearchController.clear();
              },
            ),
            const SizedBox(height: 16),
          ],

          // Dynamic fields
          if (_effectiveRequirements.isNotEmpty) ...[
            const Divider(height: 24),
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                'Additional Details',
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ),
            ..._buildDynamicFields(context),
            const SizedBox(height: 8),
          ],

          const SizedBox(height: 16),

          ElevatedButton.icon(
            onPressed: () {
              if (!_formKey.currentState!.validate()) return;
              if (_isCreate && _selectedCategoryId == null) {
                CustomToast.showToast('Please select a category', type: ToastType.warning);
                return;
              }
              if (_isCreate && _selectedSubCategoryId == null) {
                CustomToast.showToast('Please select a sub-category', type: ToastType.warning);
                return;
              }
              Navigator.pop(context, _buildPayload());
            },
            icon: const Icon(Icons.save_rounded),
            label: Text(_isCreate ? 'Create Asset' : 'Save Changes'),
          ),
        ],
      ),
    );
  }

  Widget _buildSubCategoryDropdown() {
    final subCatValues = _subCategories.map((e) => e.name).toList();
    final selectedSubCatName = _subCategories
        .where((s) => s.id.toString() == _selectedSubCategoryId)
        .map((s) => s.name)
        .firstOrNull;

    final bool noSubCats = !_loadingSubCats && _selectedCategoryId != null && _subCategories.isEmpty;

    return SearchableDropdown(
      isDense: false,
      isRequired: true,
      enabled: _selectedCategoryId != null && !_loadingSubCats && _subCategories.isNotEmpty,
      isLoading: _loadingSubCats,
      label: 'Sub-Category',
      values: subCatValues,
      defaultValue: noSubCats ? 'No sub-categories available' : 'Select Sub-Category',
      selectedValue: selectedSubCatName,
      searchController: _subCategorySearchController,
      onChanged: (val) {
        if (val == null) { _onSubCategoryChanged(null); return; }
        final matches = _subCategories.where((s) => s.name == val).toList();
        _onSubCategoryChanged(matches.isEmpty ? null : matches.first.id.toString());
      },
    );
  }

  List<Widget> _buildDynamicFields(BuildContext context) {
    final widgets = <Widget>[];

    for (var entry in _effectiveRequirements.entries) {
      final fieldName = entry.key;
      final requirement = entry.value;

      if (requirement.toLowerCase() == 'hidden') continue;

      final key = fieldKeyAliases[fieldName.toLowerCase()];
      if (key == null) continue;

      final isRequired = requirement.toLowerCase() == 'required';

      Widget field;
      if (_isDateField(key)) {
        field = _buildDateField(context, fieldName, key, isRequired);
      } else if (_isBoolField(key)) {
        field = _buildBoolField(context, fieldName, key, isRequired);
      } else if (_isLandAreaUnitField(key)) {
        field = _buildLandAreaUnitField(context, fieldName, key, isRequired);
      }
      else if (_isNumberField(key)) {
        field = _buildNumberField(context, fieldName, key, isRequired);
      }
      else {
        field = _buildTextField(context, fieldName, key, isRequired);
      }

      widgets.add(field);
      widgets.add(const SizedBox(height: 16));
    }

    if (widgets.isNotEmpty && widgets.last is SizedBox) widgets.removeLast();
    return widgets;
  }

  Widget _buildTextField(BuildContext context, String fieldName, String fieldKey, bool isRequired) {
    final controller = _textControllers.putIfAbsent(fieldKey, () => TextEditingController());
    return CustomTextFormField(
      controller: controller,
      label: fieldName,
      hint: fieldName,
      isRequired: isRequired,
      validator: isRequired
          ? (v) {
              if (v == null || v.isEmpty) return '$fieldName is required';
              return null;
            }
          : null,
    );
  }

  Widget _buildDateField(BuildContext context, String fieldName, String fieldKey, bool isRequired) {
    final controller = _dateControllers.putIfAbsent(fieldKey, () => TextEditingController());

    return CustomTextFormField(
      controller: controller,
      label: fieldName,
      hint: 'Select date',
      isReadOnly: true,
      isRequired: isRequired,
      suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: _dateValues[fieldKey] ?? DateTime.now(),
          firstDate: DateTime(1900),
          lastDate: DateTime(2100),
        );
        if (picked != null) {
          setState(() {
            _dateValues[fieldKey] = picked;
            controller.text = dateFormat('yyyy-MM-dd').format(picked);
          });
        }
      },
      validator: isRequired && _dateValues[fieldKey] == null
          ? (v) => '$fieldName is required'
          : null,
    );
  }

  Widget _buildBoolField(BuildContext context, String fieldName, String fieldKey, bool isRequired) {
    return SearchableDropdown(
      isDense: false,
      isRequired: isRequired,
      label: fieldName,
      values: const ['Yes', 'No'],
      defaultValue: 'Select',
      selectedValue: _dropdownValues[fieldKey],
      onChanged: (val) => setState(() => _dropdownValues[fieldKey] = val),
    );
  }

  Widget _buildNumberField(BuildContext context, String fieldName, String fieldKey, bool isRequired) {
    final controller = _textControllers.putIfAbsent(fieldKey, () => TextEditingController());
    return CustomTextFormField(
      controller: controller,
      label: fieldName,
      hint: fieldName,
      isRequired: isRequired,
      validator: isRequired ? (v) {
        if (v == null || v.isEmpty) return '$fieldName is required';
        return null;
      } : null,
      textInputType: TextInputType.number,
      inputFormatters: [InputFormatting.digitsOnly],
    );
  }

  Widget _buildLandAreaUnitField(BuildContext context, String fieldName, String fieldKey, bool isRequired) {
    final unitDisplayValues = _landAreaUnitsMap.values.map((v) => v.toString()).toList();
    return SearchableDropdown(
      isDense: false,
      isRequired: isRequired,
      label: fieldName,
      values: unitDisplayValues,
      defaultValue: 'Select Unit',
      selectedValue: _dropdownValues[fieldKey],
      onChanged: (val) => setState(() => _dropdownValues[fieldKey] = val),
    );
  }
}
