import 'dart:async';
import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:nexora/models/assetManagement/asset_subcategory_models.dart';
import 'package:nexora/providers/assetManagementProviders/asset_subcategory_provider.dart';
import 'package:nexora/screens/app_shell.dart';
import 'package:nexora/widgets/filters/search_filter_dropdown.dart';
import 'package:nexora/widgets/forms/read_only_field.dart';
import 'package:nexora/widgets/general/text_item_display_widgets.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../models/permission_models.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/outlined_cards.dart';
import '../../widgets/dialogs/confirmation_dialogs.dart';
import '../../widgets/general/show_toast_message.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/pagination_navigation_widget.dart';
import '../../widgets/loaders/skeleton/filters_list_skeleton_loader.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import 'asset_screen.dart';
import 'asset_subcategory_details.dart';

class AssetSubCategoryScreen extends StatefulWidget {
  const AssetSubCategoryScreen({super.key});

  @override
  State<AssetSubCategoryScreen> createState() => _AssetSubCategoryScreenState();
}

class _AssetSubCategoryScreenState extends State<AssetSubCategoryScreen> {
  final TextEditingController _jumpController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;

  Future<void> _refresh() async {
    final provider = context.read<AssetSubCategoryProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted) return;
    if (!provider.hasViewPermission) return;
    await provider.fetchUtils();
    if (!mounted) return;
    if (provider.selectedCompanyId == null) return;
    await provider.fetchAssetSubCategories();
  }

  void _openModelHistoryModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<AssetSubCategoryProvider>(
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

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<AssetSubCategoryProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<AssetSubCategoryProvider>().clearSearch();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final provider = context.read<AssetSubCategoryProvider>();
      await provider.checkActionPermissions(context: context, forceRefresh: true);
      if (!mounted) return;
      if (!provider.hasViewPermission) return;
      await provider.fetchUtils();
      if (!mounted) return;
      final args = ModalRoute.of(context)?.settings.arguments;
      if (args is Map<String, dynamic> && args['categoryId'] != null) {
        provider.selectCategory(args['categoryId']);
      }
      else {
        if (provider.selectedCompanyId == null) return;
        await provider.fetchAssetSubCategories();
      }
    });
  }

  @override
  void dispose() {
    _jumpController.dispose();
    _searchController.dispose();
    _searchDebounce?.cancel();
    super.dispose();
  }

  Future<void> _openCreateModal(BuildContext context) async {
    final provider = context.read<AssetSubCategoryProvider>();

    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => AssetSubCategoryFormModal(
        companyId: provider.selectedCompanyId ?? '',
        categories: provider.filterCategories,
        type: AssetSubCategoryFormModalType.create,
      ),
    );

    if (result == null || !context.mounted) return;

    await provider.createAssetSubCategory(result);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AssetSubCategoryProvider>();

    return AppShell(
      currentRoute: AppRoutes.assetSubCategory,
      endDrawer: _buildFilters(),
      bottomNavBar: provider.subCategories.isNotEmpty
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
              isLoading: provider.subCategoryListStatus == DataUiStatus.loading,
              jumpController: _jumpController,
            )
          : null,
      floatingActionButton: provider.subCategoryListStatus == DataUiStatus.loading
          ? null
          : provider.subCategories.isNotEmpty && provider.subCategoryListStatus == DataUiStatus.loaded
              ? provider.hasCreatePermission || provider.hasAuditViewModelPermission
                  ? ExpandableFab(
                      distance: 112,
                      children: [
                        if (provider.hasAuditViewModelPermission)
                          ActionButton(
                            onPressed: () => _openModelHistoryModal(context),
                            icon: Icons.history_rounded,
                            color: AppTheme.secondaryColor,
                            tooltip: 'View Sub-Category History',
                          ),
                        if (provider.hasCreatePermission)
                          ActionButton(
                            onPressed: () => _openCreateModal(context),
                            icon: Icons.add_rounded,
                            color: AppTheme.primaryColor,
                            tooltip: 'Create Sub-Category',
                          ),
                      ],
                    )
                  : null
              : provider.hasCreatePermission && provider.selectedCompanyId != null
                  ? FloatingActionButton(
                      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
                      onPressed: () => _openCreateModal(context),
                      tooltip: 'Create Sub-Category',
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
                  title: 'Asset Sub-Categories',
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
                        onChanged: (v) => _onSearchChanged(v ?? ''),
                        maxLines: 1,
                      ),
                    ),
                  ),
                  actions: [
                    IconButton(
                      tooltip: 'Sub-Category Filters',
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
                        PermissionFeature.assetSubCategory,
                        PermissionAction.view,
                      ),
                    ),
                  ),
                ] else if (provider.subCategoryListStatus == DataUiStatus.loading || provider.utilsStatus == DataUiStatus.loading) ...[
                  const SliverFillRemaining(child: GenericSkeletonLoader(itemCount: 7, itemHeight: 90)),
                ] else if (provider.subCategoryListStatus == DataUiStatus.error) ...[
                  SliverFillRemaining(
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(provider.subCategoryListError ?? 'Failed to load sub-categories'),
                      ),
                    ),
                  ),
                ] else if (provider.selectedCompanyId == null) ...[
                  _noCompanySelectedView(),
                ] else if (provider.subCategoryListStatus == DataUiStatus.empty) ...[
                  _noItemsView(),
                ] else if (provider.subCategoryListStatus == DataUiStatus.initial) ...[
                  const SliverToBoxAdapter(child: SizedBox.shrink()),
                ] else ...[
                  _buildListView(provider.subCategories),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildListView(List<AssetSubCategoryListItem> items) {
    return SliverPadding(
      padding: const EdgeInsets.only(bottom: 64),
      sliver: SliverList.builder(
        itemCount: items.length,
        itemBuilder: (context, index) => _AssetSubCategoryCard(subCategory: items[index]),
      ),
    );
  }

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        double filterWidth = constraints.maxWidth > 600 ? 300 : constraints.maxWidth;
        return Consumer<AssetSubCategoryProvider>(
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

                  if (provider.utilsStatus == DataUiStatus.loading) ...[
                    const FiltersListSkeletonLoader(itemCount: 2),
                  ] else if (provider.utilsStatus == DataUiStatus.error) ...[
                    OutlinedErrorCard(
                      title: 'Filter Data Error',
                      message: provider.utilsError ?? 'Failed to load filter data',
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

                    const SizedBox(height: 12),

                    if (provider.selectedCompanyId != null) ...[
                      SearchFilterDropdown(
                        isDense: false,
                        label: 'Category',
                        icon: Icons.category_outlined,
                        width: filterWidth,
                        defaultValue: 'All Categories',
                        selectedValue: provider.selectedCategory?.name,
                        values: categoryValues,
                        onChanged: (value) {
                          if (value == null) {
                            provider.selectCategory(null);
                            return;
                          }
                          final matches = provider.filterCategories.where((c) => c.name == value).toList();
                          provider.selectCategory(matches.isEmpty ? null : matches.first.id.toString());
                        },
                      ),
                    ],
                  ],

                  const Divider(height: 40),

                  if (provider.selectedCompanyId != null) ...[
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: ElevatedButton(
                        onPressed: () {
                          provider.selectCategory(null);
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
            'No Company Selected.\nSelect a company from filters to load Asset Sub-Categories.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }

  Widget _noItemsView() {
    final provider = context.read<AssetSubCategoryProvider>();
    final isFiltered = _searchController.text.isNotEmpty || provider.selectedCategoryId != null;

    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(isFiltered ? Icons.search_off_rounded : Icons.category_outlined, size: 60),
              const SizedBox(height: 12),
              Text(
                isFiltered ? 'No Results Found' : 'No Sub-Categories Found',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                isFiltered
                    ? 'Try adjusting your search or filters.'
                    : 'No sub-categories for the selected company. Create the first one.',
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              if (!isFiltered && provider.hasCreatePermission) ...[
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => _openCreateModal(context),
                  icon: const Icon(Icons.add),
                  label: const Text('Create Sub-Category'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _AssetSubCategoryCard extends StatelessWidget {
  final AssetSubCategoryListItem subCategory;
  const _AssetSubCategoryCard({required this.subCategory});

  void _openHistoryByIdModal(BuildContext context, {required String id}) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<AssetSubCategoryProvider>(
        builder: (context, provider, _) {
          return AuditHistoryByIdModal(
            fetchAuditHistory: () => provider.fetchHistoryById(id: id, force: true),
            title: 'Sub-Category History',
            moduleHeaderWidget: _historyHeader(context, provider.historyById?.moduleData),
            data: provider.historyById,
            status: provider.historyByIdStatus,
            error: provider.historyByIdError,
          );
        },
      ),
    );
  }

  Widget _historyHeader(BuildContext context, AssetSubCategoryHistoryByIdData? data) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        if (data?.codePrefix != null) ...[
          GenericChip(
            label: data!.codePrefix,
            color: Theme.of(context).brightness == Brightness.dark
                ? AppTheme.secondaryColor.toMaterialColor.shade700
                : AppTheme.secondaryColor,
          ),
        ],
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
    final provider = context.read<AssetSubCategoryProvider>();
    return InkWell(
      onTap: () {
        Navigator.push(context, MaterialPageRoute(builder: (context) {
          return AssetSubCategoryDetailsScreen(
            subCategoryId: subCategory.id.toString(),
            companyId: provider.selectedCompanyId ?? '',
          );
        }));
      },
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: ListTile(
          contentPadding: const EdgeInsets.fromLTRB(12, 0, 0, 4),
          title: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  alignment: WrapAlignment.start,
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    GenericChip(
                      label: subCategory.codePrefix,
                      color: Theme.of(context).brightness == Brightness.dark
                          ? AppTheme.primaryColor.toMaterialColor.shade700
                          : AppTheme.primaryColor,
                    ),
                    Text(
                      subCategory.name,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              PopupMenuButton(
                itemBuilder: (context) => [
                  if (provider.hasDeletePermission) ...[
                    PopupMenuItem(
                      onTap: () {
                        showDialog(
                          context: context,
                          builder: (context) => DeleteDialog(
                            title: 'Delete Sub-Category',
                            subtitle: 'Are you sure you want to delete this sub-category?',
                            content: Text(
                              subCategory.name,
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                            ),
                            isIrreversible: true,
                            onDelete: () {
                              provider.deleteAssetSubCategory(subCategory.id.toString());
                              if (!context.mounted) return;
                              Navigator.pop(context);
                            },
                          ),
                        );
                      },
                      child: const Text('Delete'),
                    ),
                  ],
                  if (provider.hasAuditViewModelPermission) ...[
                    PopupMenuItem(
                      onTap: () => _openHistoryByIdModal(context, id: subCategory.id.toString()),
                      child: const Text('View History'),
                    ),
                  ],
                ],
              ),
            ],
          ),
          subtitle: Container(
            margin: const EdgeInsets.only(right: 12),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: ShapeDecoration(
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              color: Theme.of(context).colorScheme.surfaceContainerHighest.withAlpha(120),
            ),
            child: Wrap(
              spacing: 32,
              runSpacing: 4,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                TitleValueText(
                  title: 'Category:',
                  value: subCategory.categoryName,
                  style: Theme.of(context).textTheme.labelLarge,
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
                          arguments: {
                            'categoryId': provider.selectedCategoryId,
                            'subCategoryId': subCategory.id.toString(),
                          },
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
                            text: subCategory.assetCount.toString(),
                            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                            children: [
                              TextSpan(
                                text: (subCategory.assetCount == 1) ? ' asset' : ' assets',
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
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class AssetSubCategoryFormModal extends StatefulWidget {
  final String companyId;
  final List<AssetSubcategoryUtilsCategory> categories;
  final AssetSubCategoryFormModalType type;
  final AssetSubCategoryDetailModel? existing;

  const AssetSubCategoryFormModal({
    super.key,
    required this.companyId,
    required this.categories,
    required this.type,
    this.existing,
  });

  @override
  State<AssetSubCategoryFormModal> createState() => _AssetSubCategoryFormModalState();
}

class _AssetSubCategoryFormModalState extends State<AssetSubCategoryFormModal> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  String? _selectedCategoryId;

  @override
  void initState() {
    super.initState();
    if (widget.type == AssetSubCategoryFormModalType.edit && widget.existing != null) {
      _nameController.text = widget.existing!.name;
      _descriptionController.text = widget.existing!.description;
      _selectedCategoryId = widget.existing!.categoryId;
    } else if (widget.categories.isNotEmpty) {
      _selectedCategoryId = widget.categories.first.id.toString();
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.type == AssetSubCategoryFormModalType.edit;
    final categoryValues = widget.categories.map((e) => e.name).toList();
    final selectedCategoryName = widget.categories
        .where((c) => c.id.toString() == _selectedCategoryId)
        .map((c) => c.name)
        .firstOrNull;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsetsGeometry.symmetric(horizontal: 16, vertical: 8),
        child: Form(
          key: _formKey,
          child: CustomScrollView(
            slivers: [
              ModalHeaderSliverAppBar(
                icon: isEdit ? Icons.edit_outlined : Icons.add_circle_outline_rounded,
                title: isEdit ? 'Edit Sub-Category' : 'Create Sub-Category',
                onClose: () => Navigator.pop(context),
              ),

              SliverPadding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                sliver: SliverList.list(
                  children: [
                    if (!isEdit && categoryValues.isNotEmpty) ...[
                      SearchFilterDropdown(
                        isDense: false,
                        isRequired: true,
                        label: 'Category',
                        values: categoryValues,
                        defaultValue: categoryValues.first,
                        selectedValue: selectedCategoryName,
                        onChanged: (value) {
                          if (value == null) return;
                          final match = widget.categories.where((c) => c.name == value).firstOrNull;
                          setState(() => _selectedCategoryId = match?.id.toString());
                        },
                      ),
                      const SizedBox(height: 16),
                    ] else if (isEdit) ...[
                      ReadOnlyField(label: 'Category', value: widget.existing?.categoryName ?? 'N/A'),
                      const SizedBox(height: 16),
                      // Container(
                      //   padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      //   decoration: BoxDecoration(
                      //     borderRadius: BorderRadius.circular(12),
                      //     border: Border.all(color: Colors.grey.withAlpha(80)),
                      //   ),
                      //   child: Column(
                      //     crossAxisAlignment: CrossAxisAlignment.start,
                      //     children: [
                      //       Text('Category', style: Theme.of(context).textTheme.labelSmall?.copyWith(color: Colors.grey)),
                      //       const SizedBox(height: 4),
                      //       Text(
                      //         widget.existing?.categoryName ?? 'N/A',
                      //         style: Theme.of(context).textTheme.bodyMedium,
                      //       ),
                      //       const SizedBox(height: 2),
                      //       Text(
                      //         'Category cannot be changed after creation.',
                      //         style: Theme.of(context).textTheme.labelSmall?.copyWith(color: Colors.grey),
                      //       ),
                      //     ],
                      //   ),
                      // ),
                      // const SizedBox(height: 16),
                    ],

                    CustomTextFormField(
                      controller: _nameController,
                      label: 'Name',
                      hint: 'e.g: Samsung Laptops',
                      isRequired: true,
                      validator: (v) {
                        if (v == null || v.isEmpty) return 'Name is required';
                        return null;
                      },
                    ),

                    const SizedBox(height: 16),

                    CustomTextFormField(
                      controller: _descriptionController,
                      label: 'Description',
                      hint: 'Optional description',
                      minLines: 1,
                      maxLines: 5,
                    ),

                    const SizedBox(height: 24),

                    ElevatedButton.icon(
                      onPressed: () {
                        if (!_formKey.currentState!.validate()) return;
                        if (!isEdit && _selectedCategoryId == null) {
                          CustomToast.showToast('Please select a category', type: ToastType.warning);
                          return;
                        }

                        final payload = <String, dynamic>{
                          'name': _nameController.text,
                          if (_descriptionController.text.isNotEmpty) 'description': _descriptionController.text,
                          if (!isEdit) 'category': _selectedCategoryId,
                          if (!isEdit) 'company_id': widget.companyId,
                        };

                        log('$payload', name: 'AssetSubCategoryFormModal.payload');
                        Navigator.pop(context, payload);
                      },
                      icon: const Icon(Icons.save_rounded),
                      label: Text(isEdit ? 'Save Changes' : 'Create'),
                    ),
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

enum AssetSubCategoryFormModalType { create, edit }
