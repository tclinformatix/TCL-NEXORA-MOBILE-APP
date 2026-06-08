import 'dart:async';
import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nexora/models/assetManagement/asset_category_models.dart';
import 'package:nexora/providers/assetManagementProviders/asset_category_provider.dart';
import 'package:nexora/screens/app_shell.dart';
import 'package:nexora/screens/assetManagement/asset_screen.dart';
import 'package:nexora/screens/assetManagement/asset_subcategory_screen.dart';
import 'package:nexora/widgets/filters/search_filter_dropdown.dart';
import 'package:nexora/widgets/general/text_item_display_widgets.dart';
import 'package:provider/provider.dart';

import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../models/permission_models.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/color_utils.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/info_cards.dart';
import '../../widgets/cards/outlined_cards.dart';
import '../../widgets/dialogs/confirmation_dialogs.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/pagination_navigation_widget.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../../widgets/loaders/skeleton/filters_list_skeleton_loader.dart';
import 'asset_category_details.dart';

class AssetCategoryScreen extends StatefulWidget {
  const AssetCategoryScreen({super.key});

  @override
  State<AssetCategoryScreen> createState() => _AssetCategoryScreenState();
}

class _AssetCategoryScreenState extends State<AssetCategoryScreen> {
  final TextEditingController _jumpController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;


  Future<void> _refresh() async {
    final provider = context.read<AssetCategoryProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted) return;
    if (!provider.hasViewPermission) return;
    await provider.fetchUtils();
    if (!mounted) return;
    if (provider.selectedCompanyId == null) return;
    await provider.fetchAssetCategories();
  }

  void _openModelHistoryModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<AssetCategoryProvider>(
          builder: (context, provider, _) {
            return AuditHistoryModal(
              fetchHistory: () => provider.fetchModelHistory(),
              modelHistory: provider.modelHistory,
              status: provider.modelHistoryStatus,
              error: provider.modelHistoryError,
            );
          }
      ),
    );
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<AssetCategoryProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<AssetCategoryProvider>().clearSearch();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refresh();
    });
  }

  @override
  void dispose() {
    super.dispose();
    _jumpController.dispose();
    _searchController.dispose();
    _searchDebounce?.cancel();
  }

  Future<void> _openCreateModal(BuildContext context) async {
    final provider = context.read<AssetCategoryProvider>();

    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => AssetCategoryFormModal(
        companyId: provider.selectedCompanyId.toString(),
        type: AssetCategoryFormModalType.create,
        depreciationMethods: provider.utils?.assetDepreciationMethod ?? {},
        depreciationConventions: provider.utils?.assetDepreciationConvention ?? {},
      ),
    );

    if (result == null || !context.mounted) return;

    await provider.createAssetCategory(result);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AssetCategoryProvider>();

    return AppShell(
      currentRoute: AppRoutes.assetCategory,
      endDrawer: _buildFilters(),
      bottomNavBar: provider.assetCategories.isNotEmpty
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
              isLoading: provider.assetCategoryListStatus == DataUiStatus.loading,
              jumpController: _jumpController,
            ) : null,
      floatingActionButton: provider.assetCategoryListStatus == DataUiStatus.loading
          ? null
          : provider.assetCategories.isNotEmpty && provider.assetCategoryListStatus == DataUiStatus.loaded
          ? provider.hasCreatePermission || provider.hasAuditViewModelPermission
          ? ExpandableFab(
        distance: 112,
        children: [
          if (provider.hasAuditViewModelPermission)
            ActionButton(
              onPressed: () => _openModelHistoryModal(context),
              icon: Icons.history_rounded,
              color: AppTheme.secondaryColor,
              tooltip: 'View Asset Category History',
            ),
          if (provider.hasCreatePermission)
            ActionButton(
              onPressed: () => _openCreateModal(context),
              icon: Icons.add_rounded,
              color: AppTheme.primaryColor,
              tooltip: 'Create Asset Category',
            ),
        ],
      )
          : null
          : provider.hasCreatePermission && provider.selectedCompanyId != null
          ? FloatingActionButton(
        shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
        onPressed: () => _openCreateModal(context),
        tooltip: 'Create Asset Category',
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
                  title: 'Asset Categories',
                  subtitle: provider.selectedCompany?.companyName,
                  appBarBottomWidget: PreferredSize(
                      preferredSize: const Size.fromHeight(kToolbarHeight + 6),
                      child: Padding(
                        padding: const EdgeInsets.only(left: 16, right: 16, bottom: 8, top: 6),
                        child: CustomTextFormField(
                          controller: _searchController,
                          hint: 'Name, Code...',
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
                      )
                  ),
                  actions: [
                    IconButton(
                      tooltip: 'Asset Category Filters',
                      onPressed: () => Scaffold.of(context).openEndDrawer(),
                      icon: const Icon(Icons.filter_alt_rounded),
                    ),
                  ],
                ),

                if (!provider.hasViewPermission)...[
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: NoPermissionDialog(
                      requiredPermission: PermissionCheckRequest(
                        PermissionFeature.assetCategory,
                        PermissionAction.view,
                      ),
                    ),
                  ),
                ] else if (provider.assetCategoryListStatus == DataUiStatus.loading || provider.utilsStatus == DataUiStatus.loading)...[
                  const SliverFillRemaining(child: GenericSkeletonLoader(itemCount: 7, itemHeight: 100)),
                ] else if (provider.assetCategoryListStatus == DataUiStatus.error)...[
                  SliverFillRemaining(
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(provider.assetCategoryListError ?? 'Failed to load Budget headers'),
                      ),
                    ),
                  ),
                ] else if (provider.selectedCompanyId == null)...[
                  _noCompanySelectedView(),
                ] else if (provider.assetCategoryListStatus == DataUiStatus.empty)...[
                  _noItemsView(),
                ] else if (provider.assetCategoryListStatus == DataUiStatus.initial)...[
                  const SliverToBoxAdapter(child: SizedBox.shrink()),
                ] else...[
                  _buildListView(provider.assetCategories),
                ],
              ],
            ),
          );
        }
      )
    );
  }

  Widget _buildListView(List<AssetCategoryListItem> items) {
    return SliverPadding(
      padding: const EdgeInsets.only(bottom: 64),
      sliver: SliverList.builder(
        itemCount: items.length,
        itemBuilder: (context, index) {
          final item = items[index];

          return _AssetCategoryCard(assetCategory: item);
        }
      ),
    );
  }

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        double filterWidth = constraints.maxWidth > 600 ? 300 : constraints.maxWidth;
        return Consumer<AssetCategoryProvider>(
          builder: (context, provider, _) {
            final companyValues = provider.filterCompanies
                .map((e) => e.companyName)
                .where((e) => e.isNotEmpty)
                .toList()
              ..sort();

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
                              const Expanded(child: Text("Filters")),
                              IconButton(
                                onPressed: () {
                                  Scaffold.of(context).closeEndDrawer();
                                },
                                icon: const Icon(Icons.close),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  if (provider.utilsStatus == DataUiStatus.loading) ...[
                    const FiltersListSkeletonLoader(itemCount: 1),
                  ] else if (provider.utilsStatus == DataUiStatus.error) ...[
                    OutlinedErrorCard(
                      title: 'Filter Data Error',
                      message: provider.utilsError ?? 'Failed to load company filter data',
                      isExpanded: true,
                    ),
                  ] else if (provider.utilsStatus == DataUiStatus.loaded) ...[
                    SearchFilterDropdown(
                      isDense: false,
                      label: 'Company',
                      icon: Icons.apartment_rounded,
                      width: filterWidth,
                      defaultValue: 'Select Company',
                      selectedValue: provider.selectedCompany?.companyName,
                      values: companyValues,
                      onChanged: (value) {
                        if (value == null) {
                          provider.selectCompany(null);
                          return;
                        }

                        final matches = provider.filterCompanies.where((c) => c.companyName == value).toList();
                        provider.selectCompany(matches.isEmpty ? null : matches.first.id);
                      },
                    ),
                  ],

                  const Divider(height: 40),

                  if (provider.selectedCompanyId != null) ...[
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: ElevatedButton(
                        onPressed: () {
                          provider.selectCompany(provider.filterCompanies.firstOrNull?.id);
                          _searchController.clear();
                        },
                        child: const Text('Reset Filters'),
                      ),
                    ),
                  ],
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
            'No Company Selected.\nSelect a company from filters to load Asset Categories.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }

  Widget _noItemsView() {
    final provider = context.read<AssetCategoryProvider>();
    final isFiltered = _searchController.text.isNotEmpty;

    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(isFiltered ? Icons.search_off_rounded : Icons.description_outlined, size: 60),
              const SizedBox(height: 12),
              Text(
                isFiltered ? 'No Results Found' : 'No Asset Categories Found',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                isFiltered
                    ? 'Try adjusting your search or filters.'
                    : 'No Asset Categories for the selected company. Create the first one.',
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              if (!isFiltered && provider.hasCreatePermission) ...[
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () {
                    // _openFormModal(context, mode: AssetCategoryFormMode.create);
                  },
                  icon: const Icon(Icons.add),
                  label: const Text('Create BOQ Header'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _AssetCategoryCard extends StatelessWidget {
  final AssetCategoryListItem assetCategory;
  const _AssetCategoryCard({required this.assetCategory});

  void _openHistoryByIdModal(BuildContext context, {required String id}) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<AssetCategoryProvider>(
          builder: (context, provider, _) {
            return AuditHistoryByIdModal(
              fetchAuditHistory: () => provider.fetchHistoryById(id: id, force: true),
              title: 'Budget History',
              moduleHeaderWidget: _assetCategoryHistoryHeader(context, provider.historyById?.moduleData),
              data: provider.historyById,
              status: provider.historyByIdStatus,
              error: provider.historyByIdError,
            );
          }
      ),
    );
  }

  Widget _assetCategoryHistoryHeader(BuildContext context, AssetCategoryHistoryByIdData? response) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        if (response?.codePrefix != null)...[
          GenericChip(
            label: response!.codePrefix,
            color: Theme.of(context).brightness == Brightness.dark
            ? AppTheme.secondaryColor.toMaterialColor.shade700
            : AppTheme.secondaryColor,
          ),
        ],

        Text(
          response?.name ?? 'N/A',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.read<AssetCategoryProvider>();
    return InkWell(
      onTap: () {
        Navigator.push(context, MaterialPageRoute(builder: (context) {
          return AssetCategoryDetailsScreen(assetCategoryId: assetCategory.id.toString());
        }));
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
                      child: GenericChip(
                        label: assetCategory.codePrefix,
                        color: Theme.of(context).brightness == Brightness.dark
                            ? AppTheme.secondaryColor.toMaterialColor.shade700
                            : AppTheme.secondaryColor,
                      ),
                    ),

                    Text(
                      assetCategory.name,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.bold
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              PopupMenuButton(
                itemBuilder: (context) => [
                  if (provider.hasDeletePermission)...[
                    PopupMenuItem(
                      onTap: () {
                        showDialog(
                          context: context,
                          builder: (context) => DeleteDialog(
                            title: 'Delete Asset Category',
                            subtitle: 'Are you sure you want to delete this Asset Category?',
                            content: Text(
                              assetCategory.name,
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                            ),
                            isIrreversible: true,
                            onDelete: () {
                              provider.deleteAssetCategory(assetCategory.id.toString());
                              if (!context.mounted) return;
                              Navigator.pop(context);
                            },
                          ),
                        );
                      },
                      child: const Text('Delete'),
                    ),
                  ],
                  if (provider.hasAuditViewModelPermission)...[
                    PopupMenuItem(
                      onTap: () => _openHistoryByIdModal(context, id: assetCategory.id.toString()),
                      child: const Text('View History'),
                    ),
                  ],

                ]
              ),
            ],
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              TitleValueText(
                title: 'Depreciation Method:',
                value: provider.utils?.assetDepreciationMethod[assetCategory.defaultDepreciationMethod],
                style: Theme.of(context).textTheme.labelLarge,
              ),

              Wrap(
                spacing: 8,
                runSpacing: 4,
                alignment: WrapAlignment.start,
                children: [
                  // ActionChip(
                  //   padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  //   visualDensity: VisualDensity.compact,
                  //   onPressed: () {
                  //
                  //   },
                  //   label: Row(
                  //     mainAxisSize: MainAxisSize.min,
                  //     children: [
                  //       RichText(
                  //         text: TextSpan(
                  //           text: assetCategory.subCategoryCount.toString(),
                  //           style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  //             fontWeight: FontWeight.bold,
                  //           ),
                  //           children: [
                  //             TextSpan(
                  //               text: (assetCategory.subCategoryCount == 1) ? ' sub-category' : ' sub-categories',
                  //               style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  //                 fontWeight: FontWeight.normal,
                  //               ),
                  //             )
                  //           ]
                  //         ),
                  //       ),
                  //       const SizedBox(width: 8),
                  //       Icon(
                  //         Icons.open_in_new_rounded,
                  //         color: AppTheme.primaryColor,
                  //         size: Theme.of(context).textTheme.bodyMedium?.fontSize
                  //       ),
                  //     ],
                  //   ),
                  // ),

                  InkWell(
                    customBorder: RoundedSuperellipseBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    onTap: () {
                      Navigator.pushReplacement(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const AssetSubCategoryScreen(),
                          settings: RouteSettings(
                            arguments: {'categoryId': assetCategory.id.toString()},
                          ),
                        ),
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: ShapeDecoration(
                        shape: RoundedSuperellipseBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        color: Colors.teal.withAlpha(40),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          RichText(
                            text: TextSpan(
                                text: assetCategory.subCategoryCount.toString(),
                                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                                children: [
                                  TextSpan(
                                    text: (assetCategory.subCategoryCount == 1) ? ' sub-category' : ' sub-categories',
                                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                                      fontWeight: FontWeight.normal,
                                    ),
                                  )
                                ]
                            ),
                          ),
                          const SizedBox(width: 8),
                          Icon(
                              Icons.open_in_new_rounded,
                              color: AppTheme.primaryColor,
                              size: Theme.of(context).textTheme.bodyMedium?.fontSize
                          ),
                        ],
                      ),
                    ),
                  ),

                  InkWell(
                    customBorder: RoundedSuperellipseBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    onTap: () {
                      Navigator.pushReplacement(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const AssetScreen(),
                            settings: RouteSettings(
                              arguments: {'categoryId': assetCategory.id.toString()},
                            ),
                          ),
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: ShapeDecoration(
                        shape: RoundedSuperellipseBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        color: Colors.teal.withAlpha(40),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          RichText(
                            text: TextSpan(
                                text: assetCategory.assetCount.toString(),
                                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                                children: [
                                  TextSpan(
                                    text: (assetCategory.assetCount == 1) ? ' asset' : ' assets',
                                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                                      fontWeight: FontWeight.normal,
                                    ),
                                  )
                                ]
                            ),
                          ),
                          const SizedBox(width: 8),
                          Icon(
                              Icons.open_in_new_rounded,
                              color: AppTheme.primaryColor,
                              size: Theme.of(context).textTheme.bodyMedium?.fontSize
                          ),
                        ],
                      ),
                    ),
                  ),

                  // ActionChip(
                  //   padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  //   visualDensity: VisualDensity.compact,
                  //   onPressed: () {
                  //
                  //   },
                  //   label: Row(
                  //     mainAxisSize: MainAxisSize.min,
                  //     children: [
                  //       RichText(
                  //         text: TextSpan(
                  //           text: assetCategory.assetCount.toString(),
                  //           style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  //             fontWeight: FontWeight.bold,
                  //           ),
                  //           children: [
                  //             TextSpan(
                  //               text: (assetCategory.assetCount == 1) ? ' asset' : ' assets',
                  //               style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  //                 fontWeight: FontWeight.normal,
                  //               ),
                  //             )
                  //           ]
                  //         ),
                  //       ),
                  //       const SizedBox(width: 8),
                  //       Icon(
                  //         Icons.open_in_new_rounded,
                  //         color: AppTheme.primaryColor,
                  //         size: Theme.of(context).textTheme.bodyMedium?.fontSize
                  //       ),
                  //     ],
                  //   ),
                  // ),
                ],
              ),
            ],
          ),
        )
      ),
    );
  }
}

class AssetCategoryFormModal extends StatefulWidget {
  final Map<String, dynamic> depreciationMethods;
  final Map<String, dynamic> depreciationConventions;
  final String companyId;
  final AssetCategoryFormModalType type;
  final AssetCategoryDetail? existing;

  const AssetCategoryFormModal({super.key, required this.depreciationMethods, required this.depreciationConventions, required this.companyId, required this.type, this.existing});

  @override
  State<AssetCategoryFormModal> createState() => _AssetCategoryFormModalState();
}

class _AssetCategoryFormModalState extends State<AssetCategoryFormModal> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _defaultUsefulLifeMonthsController = TextEditingController();
  final _defaultResidualPercentController = TextEditingController();
  final _defaultDepreciationRateController = TextEditingController();

  String? _isDepreciable;
  String? _selectedDepreciationMethodKey;
  String? _selectedDefaultConventionKey;

  @override
  void initState() {
    super.initState();
    if (widget.type == AssetCategoryFormModalType.edit) {
      log("${widget.existing?.toJson().toString()}", name: 'AssetCategoryFormModal.existing');
      _nameController.text = widget.existing?.name ?? '';
      _descriptionController.text = widget.existing?.description ?? '';
      _isDepreciable = widget.existing?.defaultIsDepreciable == false ? 'false' : 'true';
      _selectedDepreciationMethodKey = widget.existing?.defaultDepreciationMethod;
      _selectedDefaultConventionKey = widget.existing?.defaultConvention;
      _defaultUsefulLifeMonthsController.text = widget.existing?.defaultUsefulLifeMonths?.toString() ?? '';
      _defaultResidualPercentController.text = widget.existing?.defaultResidualPercent?.toString() ?? '';
      _defaultDepreciationRateController.text = widget.existing?.defaultDepreciationRate?.toString() ?? '';
    }
    else {
      _selectedDepreciationMethodKey = widget.depreciationMethods.keys.first;
      _selectedDefaultConventionKey = widget.depreciationConventions.keys.first;
      _defaultUsefulLifeMonthsController.text = '60';
      _defaultResidualPercentController.text = '10';
      // _defaultDepreciationRateController.text = '600';
    }
  }

  @override
  void dispose() {
    super.dispose();
    _nameController.dispose();
    _descriptionController.dispose();
    _defaultUsefulLifeMonthsController.dispose();
    _defaultResidualPercentController.dispose();
    _defaultDepreciationRateController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final defaultDepreciationMethodKey = widget.depreciationMethods.keys.first;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsetsGeometry.symmetric(horizontal: 16, vertical: 8),
        child: Form(
          key: _formKey,
          child: CustomScrollView(
            slivers: [
              ModalHeaderSliverAppBar(
                icon: Icons.add_circle_outline_rounded,
                title: "${widget.type == AssetCategoryFormModalType.create ? 'Create' : 'Edit'} Asset Category",
                onClose: () => Navigator.pop(context),
              ),

              SliverPadding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                sliver: SliverList.list(
                  children: [
                    CustomTextFormField(
                      controller: _nameController,
                      label: 'Name',
                      hint: 'e.g: Heavy Equipment',
                      isRequired: true,
                      validator: (v) {
                        if (v == null || v.isEmpty) {
                          return 'Name is required';
                        }
                        return null;
                      },
                    ),

                    const SizedBox(height: 16),

                    CustomTextFormField(
                      controller: _descriptionController,
                      label: 'Description',
                      hint: 'Optional Description',
                      minLines: 1,
                      maxLines: 5,
                    ),

                    const SizedBox(height: 16),

                    CustomTextFormField(
                      isRequired: true,
                      controller: _defaultUsefulLifeMonthsController,
                      label: 'Default Useful Life (Months)',
                      textInputType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    ),

                    const SizedBox(height: 16),

                    CustomTextFormField(
                      isRequired: true,
                      controller: _defaultResidualPercentController,
                      label: 'Default Residual Percent (%)',
                      textInputType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*'))],
                    ),

                    const SizedBox(height: 16),

                    SearchFilterDropdown(
                      isDense: false,
                      isRequired: true,
                      label: 'Is Depreciable?',
                      values: const ['Yes', 'No'],
                      defaultValue: 'Yes',
                      selectedValue: _isDepreciable == 'false' ? 'No' : 'Yes',
                      onChanged: (v) {
                        setState(() {
                          _isDepreciable = v == 'Yes' ? 'true' : 'false';
                        });
                      }
                    ),

                    const SizedBox(height: 16),

                    SearchFilterDropdown(
                      isDense: false,
                      label: 'Depreciation Method',
                      values: [...widget.depreciationMethods.values],
                      defaultValue: widget.depreciationMethods[defaultDepreciationMethodKey],
                      selectedValue: widget.depreciationMethods[_selectedDepreciationMethodKey],
                      onChanged: (v) {
                        if (v == null) {
                          setState(() {
                            _selectedDepreciationMethodKey = defaultDepreciationMethodKey;
                          });
                        }
                        setState(() {
                          _selectedDepreciationMethodKey = widget.depreciationMethods
                            .keys.where((key) {
                              return widget.depreciationMethods[key] == v;
                            }).firstOrNull;
                        });
                      }
                    ),

                    const SizedBox(height: 16),

                    CustomTextFormField(
                      controller: _defaultDepreciationRateController,
                      enabled: _selectedDepreciationMethodKey == 'REDUCING_BALANCE' || _selectedDepreciationMethodKey == 'FIXED_PERCENTAGE',
                      label: 'Depreciation Rate (Annual)',
                      hint: _selectedDepreciationMethodKey == 'REDUCING_BALANCE' || _selectedDepreciationMethodKey == 'FIXED_PERCENTAGE' ? 'e.g: 10' : 'N/A',
                      textInputType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*'))],
                    ),

                    const SizedBox(height: 16),

                    SearchFilterDropdown(
                      isDense: false,
                      label: 'Default Convention',
                      values: [...widget.depreciationConventions.values],
                      defaultValue: widget.depreciationConventions[widget.depreciationConventions.keys.first],
                      selectedValue: widget.depreciationConventions[_selectedDefaultConventionKey],
                      onChanged: (v) {
                        if (v == null) {
                          setState(() {
                            _selectedDefaultConventionKey = widget.depreciationConventions.keys.first;
                          });
                        }
                        setState(() {
                          _selectedDefaultConventionKey = widget.depreciationConventions
                            .keys.where((key) {
                              return widget.depreciationConventions[key] == v;
                            }).firstOrNull;
                        });
                      },
                    ),

                    const SizedBox(height: 16),

                    const InfoCard(
                      info: 'Category code prefix is auto-generated by the system.',
                    ),

                    const SizedBox(height: 16),

                    ElevatedButton.icon(
                      onPressed: () {
                        if (!_formKey.currentState!.validate()) return;
                        final assetCategoryPayload = <String, dynamic>{
                          'company': widget.companyId,
                          'name': _nameController.text,
                          if (_descriptionController.text.isNotEmpty) 'description': _descriptionController.text,
                          'default_is_depreciable': _isDepreciable ?? true,
                          'default_depreciation_method': _selectedDepreciationMethodKey,
                          'default_useful_life_months': int.tryParse(_defaultUsefulLifeMonthsController.text),
                          'default_residual_percent': double.tryParse(_defaultResidualPercentController.text),
                          'default_depreciation_rate': _defaultDepreciationRateController.text.isNotEmpty
                              ? double.tryParse(_defaultDepreciationRateController.text) : null,
                          'default_convention': _selectedDefaultConventionKey,
                        };

                        log('$assetCategoryPayload', name: 'AssetCategoryFormModal.payload');
                        Navigator.pop(context, assetCategoryPayload);
                      },
                      icon: const Icon(Icons.save_rounded),
                      label: Text(widget.type == AssetCategoryFormModalType.create ? 'Create' : 'Edit'),
                    )
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum AssetCategoryFormModalType {
  create, edit
}

