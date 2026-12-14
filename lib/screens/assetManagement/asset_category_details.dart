import 'dart:async';
import 'dart:developer';

import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/assetManagement/asset_category_models.dart';
import 'package:nexora/providers/assetManagementProviders/asset_category_details_provider.dart';
import 'package:nexora/utils/color_resolver.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:nexora/utils/string_transformations.dart';
import 'package:nexora/widgets/dialogs/confirmation_dialogs.dart';
import 'package:nexora/widgets/filters/searchable_dropdown.dart';
import 'package:nexora/widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import 'package:provider/provider.dart';

import '../../modals/audit_history_by_id_modal.dart';
import '../../models/assetManagement/asset_models.dart';
import '../../models/assetManagement/asset_subcategory_models.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/color_utils.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/pagination_navigation_widget.dart';
import '../../widgets/general/text_item_display_widgets.dart';
import 'asset_category_screen.dart';
import 'asset_details_screen.dart';
import 'asset_subcategory_details.dart';

class AssetCategoryDetailsScreen extends StatefulWidget {
  final String assetCategoryId;
  const AssetCategoryDetailsScreen({super.key, required this.assetCategoryId});

  @override
  State<AssetCategoryDetailsScreen> createState() =>
      _AssetCategoryDetailsScreenState();
}

class _AssetCategoryDetailsScreenState
    extends State<AssetCategoryDetailsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<AssetCategoryDetailsProvider>();
      provider.resetDataAndState();
      await provider.checkActionPermissions(context: context);
      if (!mounted || !provider.hasViewPermission) return;
      await provider.fetchAssetCategoryDetails(id: widget.assetCategoryId);
      if (!mounted) return;
      unawaited(provider.fetchUtils());
      unawaited(provider.fetchAssetCategorySubCategories());
      unawaited(provider.fetchAssetCategoryAssets());
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DefaultTabController(
        length: 3,
        child: NestedScrollView(
          headerSliverBuilder: (context, innerBoxIsScrolled) => [
            CustomSliverAppBar(
              floating: true,
              pinned: true,
              leading: IconButton(
                icon: const Icon(Icons.arrow_back_ios_new_rounded),
                onPressed: () => AppRoutes.navigatorKey.currentState?.pop(),
              ),
              title: 'Asset Category Details',
              subtitle: context
                  .watch<AssetCategoryDetailsProvider>()
                  .assetCategoryDetails
                  ?.name,
              appBarBottomWidget: const PreferredSize(
                preferredSize: Size.fromHeight(kToolbarHeight - 14),
                child: TabBar(
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  tabs: [
                    TabHeader(
                      title: 'Category Details',
                      icon: Icons.list_rounded,
                    ),
                    TabHeader(
                      title: 'Sub-Categories',
                      icon: Icons.category_outlined,
                    ),
                    TabHeader(title: 'Assets', icon: Icons.inventory_2_outlined),
                  ],
                ),
              ),
            ),
          ],
          body: const TabBarView(
            children: [_CategoryDetails(), _SubCategoriesList(), _AssetsList()],
          ),
        ),
      ),
    );
  }
}

class _CategoryDetails extends StatelessWidget {
  const _CategoryDetails();

  Widget _noDetailsView() {
    return Container(
      alignment: Alignment.center,
      padding: const EdgeInsets.all(16),
      child: const Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          Icon(Icons.info_outline_rounded, size: 60),
          Text('No details available'),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AssetCategoryDetailsProvider>();

    return RefreshIndicator(
      onRefresh: () {
        return provider.fetchAssetCategoryDetails(
          id: provider.assetCategoryDetails?.id.toString() ?? '',
          force: true,
        );
      },
      child: _buildBody(context, provider),
    );
  }

  _openEditCategoryModal(BuildContext context, AssetCategoryDetail existing) async {
    final provider = context.read<AssetCategoryDetailsProvider>();
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) => AssetCategoryFormModal(
          companyId: provider.getCompanyId.toString(),
          type: AssetCategoryFormModalType.edit,
          depreciationMethods: provider.utils?.assetDepreciationMethod ?? {},
          depreciationConventions: provider.utils?.assetDepreciationConvention ?? {},
          existing: existing
      ),
    );

    if (result == null || !context.mounted) return;

    await provider.updateAssetCategory(existing.id.toString(), result);
  }

  Widget _buildBody(BuildContext context, AssetCategoryDetailsProvider provider) {
    final categoryDetails = provider.assetCategoryDetails;

    return CustomScrollView(
      slivers: [
        SliverList.list(
          children: [
            if (provider.assetCategoryDetailsStatus == DataUiStatus.initial ||
                provider.assetCategoryDetailsStatus == DataUiStatus.loading)...[
              const SkeletonLoaderCard(height: 50),
              const SkeletonLoaderCard(height: 150),
              const SkeletonLoaderCard(height: 30),
              for (int i = 0; i < 4; i++) ...[
                const SkeletonLoaderCard(height: 70),
              ],
            ]
            else if (provider.assetCategoryDetailsStatus == DataUiStatus.error)...[
              Center(
                child: Text(
                  provider.assetCategoryDetailsError ??
                      'Failed to load asset category details',
                ),
              ),
            ]
            else if (provider.assetCategoryDetailsStatus == DataUiStatus.empty || categoryDetails == null)...[
              _noDetailsView(),
            ]
            else...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 6, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: _assetCategoryDetailHeader(context, categoryDetails),
                    ),

                    if (provider.hasEditPermission && provider.utilsStatus == DataUiStatus.loaded) ...[
                      const SizedBox(width: 8),

                      Tooltip(
                        message: 'Edit Asset Category',
                        child: ElevatedButton(
                          onPressed: () {
                            _openEditCategoryModal(context, categoryDetails);
                          },
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.all(10),
                            shape: const CircleBorder(),
                            backgroundColor: Colors.orangeAccent,
                            overlayColor: Colors.black26,
                          ),
                          child: Icon(
                            Icons.edit_outlined,
                            size: Theme.of(
                              context,
                            ).textTheme.titleMedium?.fontSize,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: Divider(height: 32,),
              ),

              if (categoryDetails.description.isNotEmpty)...[
                Padding(
                  padding: const EdgeInsets.only(left: 16, right: 16, bottom: 16),
                  child: Text(
                    categoryDetails.description,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],

              const Padding(
                padding: EdgeInsets.only(left: 16, right: 16, bottom: 12),
                child: Text(
                  'Depreciation Details',
                ),
              ),

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 16,
                  children: [
                    Expanded(
                      flex: 3,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        spacing: 16,
                        children: [
                          LabelValueText(
                            label: 'Method',
                            value: provider.utils?.assetDepreciationMethod[categoryDetails.defaultDepreciationMethod] ?? 'N/A',
                          ),

                          LabelValueText(
                            label: 'Useful Life (Months)',
                            value: categoryDetails.defaultUsefulLifeMonths?.toString() ?? 'N/A',
                          ),

                          LabelValueText(
                            label: 'Depreciation Rate',
                            value: categoryDetails.defaultDepreciationRate?.toString() ?? 'N/A',
                          ),
                        ],
                      ),
                    ),

                    Expanded(
                      flex: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        spacing: 16,
                        children: [
                          LabelValueText(
                            label: 'Convention',
                            value: provider.utils?.assetDepreciationConvention[categoryDetails.defaultConvention] ?? 'N/A',
                          ),

                          LabelValueText(
                            label: 'Residual Percent',
                            value: categoryDetails.defaultResidualPercent?.toString() ?? 'N/A',
                          ),

                          LabelValueText(
                            label: 'Is Depreciable',
                            widgetValue: GenericChip(
                              label: categoryDetails.defaultIsDepreciable == true ? 'Yes' : 'No',
                              color: categoryDetails.defaultIsDepreciable == true ? Colors.green : AppTheme.dangerColor,
                              fontSize: Theme.of(context).textTheme.bodySmall?.fontSize,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: Divider(height: 32,),
              ),

              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  'Asset Field Requirements',
                  // style: Theme.of(context).textTheme.bodySmall,
                ),
              ),

              if (categoryDetails.assetFieldRequirements != null && categoryDetails.assetFieldRequirements!.isNotEmpty)...[
                for (var field in categoryDetails.assetFieldRequirements ?? <AssetCategoryFieldRequirement>[]) ...[
                  _AssetFieldRequirementCard(
                      categoryId: categoryDetails.id.toString(),
                      fieldRequirement: field,
                      provider: provider,
                      historyHeader: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        spacing: 4,
                        children: [
                          _assetCategoryDetailHeader(context, categoryDetails),
                          TitleValueText(
                            title: 'Field Name:',
                            value: field.fieldName,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      )
                  )
                ],
              ],

              Card(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                color: Theme.of(context).brightness == Brightness.dark ? Colors.grey.shade800 : Colors.grey.shade300,
                child: ListTile(
                  shape: Theme.of(context).cardTheme.shape,
                  leading: const Icon(Icons.add_circle_outline_rounded),
                  title: const Text('Add Field Requirement'),
                  titleTextStyle: Theme.of(context).textTheme.bodyMedium,
                  iconColor: Theme.of(context).brightness == Brightness.dark ? Colors.grey : Colors.grey.shade700,
                  textColor: Theme.of(context).brightness == Brightness.dark ? Colors.grey : Colors.grey.shade700,
                  onTap: () async {
                    final payload = await showDialog(
                      context: context,
                      builder: (context) => _FieldRequirementCreateDialog(
                        assetFieldChoices: provider.utils?.assetFieldChoices ?? {},
                        assetFieldRequirementLevels: provider.utils?.assetFieldRequirementLevel ?? {},
                        companyId: provider.getCompanyId.toString(),
                      ),
                    );

                    if (payload != null) {
                      unawaited(provider.assetCategorySetFieldRequirement(categoryDetails.id.toString(), payload));
                    }
                  }
                ),
            ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _assetCategoryDetailHeader(BuildContext context, AssetCategoryDetail categoryDetails) {
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 4,
      children: [
        GenericChip(
          label: categoryDetails.codePrefix,
          color:
          Theme.of(context).brightness == Brightness.dark
              ? AppTheme.primaryColor.toMaterialColor.shade700
              : AppTheme.primaryColor,
        ),

        Text(
          categoryDetails.name,
          style: Theme.of(context).textTheme.bodyLarge
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
      ],
    );
  }
}

class _FieldRequirementCreateDialog extends StatelessWidget {
  final Map<String, dynamic> assetFieldChoices;
  final Map<String, dynamic> assetFieldRequirementLevels;
  final String companyId;

  const _FieldRequirementCreateDialog({required this.assetFieldChoices, required this.assetFieldRequirementLevels, required this.companyId});

  @override
  Widget build(BuildContext context) {
    if (assetFieldChoices.isEmpty || assetFieldRequirementLevels.isEmpty) {
      return AlertDialog(
        title: const Text('Create Field Requirement'),
        titleTextStyle: Theme.of(context).textTheme.titleSmall,
        content: const Text('No asset fields or requirement levels are set up for this company.'),
        actions: [TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Close'))],
      );
    }
    String defaultFieldName = assetFieldChoices.values.first;
    String defaultFieldRequirement = assetFieldRequirementLevels.values.first;

    String? selectedFieldName = assetFieldChoices.keys.firstWhere((key) {
      return assetFieldChoices[key] == defaultFieldName;
    });
    String? selectedFieldRequirementKey = assetFieldRequirementLevels.keys.firstWhere((key) {
      return assetFieldRequirementLevels[key] == defaultFieldRequirement;
    });

    return AlertDialog(
      title: const Text('Create Field Requirement'),
      titleTextStyle: Theme.of(context).textTheme.titleSmall,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        spacing: 16,
        children: [
          SearchableDropdown(
            isDense: false,
            label: 'Field Name',
            defaultValue: assetFieldChoices.values.first,
            values: [...assetFieldChoices.values],
            onChanged: (value) {
              selectedFieldName = assetFieldChoices.keys.firstWhere((key) {
                return assetFieldChoices[key] == value;
              });
            }
          ),

          SearchableDropdown(
            isDense: false,
            label: 'Requirement',
            defaultValue: assetFieldRequirementLevels.values.first,
            values: [...assetFieldRequirementLevels.values],
            onChanged: (value) {
              selectedFieldRequirementKey = assetFieldRequirementLevels.keys.firstWhere((key) {
                return assetFieldRequirementLevels[key] == value;
              });
            }
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            visualDensity: VisualDensity.comfortable
          ),
          child: const Text('Cancel'),
        ),

        ElevatedButton(
          onPressed: () async {
            final payload = {
              'field_name': selectedFieldName,
              'requirement': selectedFieldRequirementKey,
              'company_id': companyId,
            };

            Navigator.of(context).pop(payload);
          },
          style: ElevatedButton.styleFrom(
            visualDensity: VisualDensity.compact
          ),
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _AssetFieldRequirementCard extends StatelessWidget {
  final String categoryId;
  final AssetCategoryFieldRequirement fieldRequirement;
  final AssetCategoryDetailsProvider provider;
  final Widget historyHeader;

  const _AssetFieldRequirementCard({required this.categoryId, required this.fieldRequirement, required this.provider, required this.historyHeader});

  void _openFieldRequirementHistoryModal(BuildContext context, {required String id}) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) => Consumer<AssetCategoryDetailsProvider>(
          builder: (context, provider, _) {
            return AuditHistoryByIdModal(
              fetchAuditHistory: () => provider.fetchAssetFieldRequirementHistory(categoryId: categoryId, id: fieldRequirement.id.toString(), force: true),
              title: 'Budget History',
              moduleHeaderWidget: historyHeader,
              data: provider.fieldReqHistory,
              status: provider.assetFieldRequirementHistoryStatus,
              error: provider.assetFieldRequirementHistoryStatusError,
            );
          }
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: ListTile(
          dense: true,
          contentPadding: const EdgeInsets.fromLTRB(12, 4, 4, 0),
          horizontalTitleGap: 6,
          title: TitleValueText(
            title: 'Field Name:',
            value: fieldRequirement.fieldName,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          subtitle: Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              TitleValueText(
                title: 'Requirement:',
                value: fieldRequirement.requirement,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Edit Field Requirement',
                onPressed: () async {
                  String? fieldRequirementKey;
                  String? fieldRequirementValue;
                  final shouldSave = await showDialog(
                    context: context,
                    builder: (context) => _FieldRequirementEditDialog(
                      fieldName: fieldRequirement.fieldName,
                      existingFieldRequirement: fieldRequirement.requirement,
                      requirementOptions: [...provider.utils?.assetFieldRequirementLevel.values ?? []],
                      onChanged: (value) {
                        fieldRequirementKey = provider.utils?.assetFieldChoices.keys.where((key) {
                          return provider.utils?.assetFieldChoices[key] == fieldRequirement.fieldName;
                        }).firstOrNull;

                        fieldRequirementValue = provider.utils?.assetFieldRequirementLevel.keys.where((key) {
                          return provider.utils?.assetFieldRequirementLevel[key] == value;
                        }).firstOrNull;

                      }
                    ),
                  );

                  if (shouldSave == true) {
                    final payload = {
                      'field_name': fieldRequirementKey,
                      'requirement': fieldRequirementValue,
                      'company_id': provider.getCompanyId.toString(),
                    };

                    log(payload.toString(), name: "RequirementLevel Dropdown payload");
                    unawaited(provider.assetCategoryUpdateFieldRequirement(categoryId, fieldRequirement.id.toString(), payload));
                  }
                },
                icon: const Icon(Icons.edit_note_rounded),
              ),
              // SearchFilterDropdown(
              //     isDense: true,
              //     enabled: provider.hasEditPermission && provider.utilsStatus == DataUiStatus.loaded,
              //     label: 'Requirement',
              //     defaultValue: fieldRequirement.requirement,
              //     values: [...provider.utils?.assetFieldRequirementLevel.values ?? []],
              //     onChanged: (value) {
              //       final fieldRequirementKey = provider.utils?.assetFieldChoices.keys.firstWhere((key) {
              //         return provider.utils?.assetFieldChoices[key] == fieldRequirement.fieldName;
              //       });
              //
              //       log(provider.utils?.assetFieldChoices.toString() ?? 'null', name: "Utils asset field choices");
              //
              //       final payload = {
              //         'field_name': fieldRequirementKey,
              //         'requirement': provider.utils?.assetFieldRequirementLevel.keys.firstWhere((key) {
              //           return provider.utils?.assetFieldRequirementLevel[key] == value;
              //         }),
              //         'company_id': provider.getCompanyId.toString(),
              //       };
              //
              //       log(payload.toString(), name: "RequirementLevel Dropdown payload");
              //       provider.assetCategoryUpdateFieldRequirement(categoryId, fieldRequirement.id.toString(), payload);
              //     }
              // ),
            ],
          ),
          trailing: PopupMenuButton(
              child: Container(
                  padding: const EdgeInsets.all(8),
                  child: const Icon(Icons.more_vert_rounded)
              ),
              itemBuilder: (context) => [
                PopupMenuItem(
                  onTap: () => _openFieldRequirementHistoryModal(context, id: fieldRequirement.id.toString()),
                  child: const Text('View Audit History'),
                ),
                PopupMenuItem(
                  onTap: () {
                    showDialog(
                        context: context,
                        builder: (context) => DeleteDialog(
                          title: 'Delete Field Requirement',
                          subtitle: 'Are you sure you want to delete this field requirement?',
                          content: Text(
                            fieldRequirement.fieldName,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          isIrreversible: true,
                          onDelete: () async {
                            await provider.deleteAssetCategoryFieldRequirement(categoryId, fieldRequirement.id.toString());
                            if (!context.mounted) return;
                            Navigator.of(context).pop();
                          },
                        )
                    );
                  },
                  child: const Text('Delete'),
                ),
              ]
          )
      ),
    );
  }
}

class _FieldRequirementEditDialog extends StatelessWidget {
  final String fieldName;
  final String existingFieldRequirement;
  final List<String> requirementOptions;
  final void Function(String?) onChanged;

  const _FieldRequirementEditDialog({required this.fieldName, required this.existingFieldRequirement, required this.requirementOptions, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit Field Requirement'),
      titleTextStyle: Theme.of(context).textTheme.titleSmall,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        spacing: 16,
        children: [
          Text(fieldName),

          SearchableDropdown(
              isDense: false,
              label: 'Requirement',
              defaultValue: existingFieldRequirement,
              values: requirementOptions,
              onChanged: onChanged
          )
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            visualDensity: VisualDensity.comfortable
          ),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.of(context).pop(true),
          style: ElevatedButton.styleFrom(
            visualDensity: VisualDensity.compact
          ),
          child: const Text('Save'),
        ),
      ]
    );
  }
}

class _SubCategoriesList extends StatefulWidget {
  const _SubCategoriesList();

  @override
  State<_SubCategoriesList> createState() => _SubCategoriesListState();
}

class _SubCategoriesListState extends State<_SubCategoriesList> {
  final _searchController = TextEditingController();
  final _jumpController = TextEditingController();
  Timer? _searchDebounce;

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<AssetCategoryDetailsProvider>().handleSubCategorySearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<AssetCategoryDetailsProvider>().clearSubCategorySearch();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _jumpController.dispose();
    _searchDebounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AssetCategoryDetailsProvider>();
    final status = provider.assetCategorySubCategoriesStatus;
    final items = provider.assetCategorySubCategories;

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () => provider.fetchAssetCategorySubCategories(),
        child: CustomScrollView(
          slivers: [
            SliverFloatingHeader(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
              ),
            ),

            _buildContent(context, provider, status, items),
          ],
        ),
      ),
      bottomNavigationBar: items.isNotEmpty && (status == DataUiStatus.loaded || status == DataUiStatus.loading) ?
      PaginationNavigationWidget(
        currentPage: provider.currentPageSubCat ?? 1,
        totalPages: provider.totalPagesSubCat ?? 1,
        pageSize: provider.pageSizeSubCat,
        onPageSizeChanged: provider.changePageSizeSubCat,
        canGoPrevious: provider.canGoPreviousSubCat,
        canGoNext: provider.canGoNextSubCat,
        onPrevious: provider.goToPreviousPageSubCat,
        onNext: provider.goToNextPageSubCat,
        onFirst: provider.goToFirstPageSubCat,
        onLast: provider.goToLastPageSubCat,
        jumpToPage: provider.jumpToPageSubCat,
        isLoading: status == DataUiStatus.loading,
        jumpController: _jumpController,
      ) : null,
    );
  }

  Widget _buildContent(BuildContext context, AssetCategoryDetailsProvider provider,
      DataUiStatus status, List<AssetSubCategoryListItem> items) {
    if (status == DataUiStatus.initial || status == DataUiStatus.loading) {
      return SliverList.builder(
        itemCount: 5,
        itemBuilder: (context, index) => const SkeletonLoaderCard(height: 70,),
      );
    }
    if (status == DataUiStatus.error) {
      return SliverFillRemaining(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(provider.assetCategorySubCategoriesError ?? 'Failed to load sub-categories'),
          ),
        ),
      );
    }
    if (status == DataUiStatus.empty || items.isEmpty) {
      return SliverFillRemaining(child: _emptyView(context));
    }
    return SliverPadding(
      padding: const EdgeInsets.only(bottom: 16),
      sliver: SliverList.builder(
        itemCount: items.length,
        itemBuilder: (context, index) => _SubCategoryCard(subCategory: items[index], companyId: provider.getCompanyId.toString()),
      ),
    );
  }

  Widget _emptyView(BuildContext context) {
    final isFiltered = _searchController.text.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.all(32),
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
                ? 'Try adjusting your search.'
                : 'No sub-categories for this category yet. Create the first one.',
            style: Theme.of(context).textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
          if (!isFiltered) ...[
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () {
                // TODO: Create sub-category
              },
              icon: const Icon(Icons.add),
              label: const Text('Create Sub-Category'),
            ),
          ],
        ],
      ),
    );
  }
}

class _SubCategoryCard extends StatelessWidget {
  final AssetSubCategoryListItem subCategory;
  final String companyId;
  const _SubCategoryCard({required this.subCategory, required this.companyId});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () {
        Navigator.push(context, MaterialPageRoute(builder: (context) {
          return AssetSubCategoryDetailsScreen(
            subCategoryId: subCategory.id.toString(),
            companyId: companyId,
          );
        }));
      },
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: ListTile(
          contentPadding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
          title: Wrap(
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
          subtitle: Container(
            margin: const EdgeInsets.only(right: 12, top: 6),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: ShapeDecoration(
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              color: Theme.of(context).colorScheme.surfaceContainerHighest.withAlpha(120),
            ),
            child: Wrap(
              spacing: 32,
              runSpacing: 4,
              children: [
                TitleValueText(
                  title: 'Category:',
                  value: subCategory.categoryName.toString(),
                  style: Theme.of(context).textTheme.labelLarge,
                ),

                TitleValueText(
                  title: 'Assets:',
                  value: subCategory.assetCount.toString(),
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AssetsList extends StatefulWidget {
  const _AssetsList();

  @override
  State<_AssetsList> createState() => _AssetsListState();
}

class _AssetsListState extends State<_AssetsList> {
  final _searchController = TextEditingController();
  final _jumpController = TextEditingController();
  Timer? _searchDebounce;

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<AssetCategoryDetailsProvider>().handleAssetCategoryAssetsSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<AssetCategoryDetailsProvider>().clearCategoryAssetsSearch();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _jumpController.dispose();
    _searchDebounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AssetCategoryDetailsProvider>();
    final status = provider.assetCategoryAssetsStatus;
    final items = provider.assetCategoryAssets;

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () => provider.fetchAssetCategoryAssets(),
        child: CustomScrollView(
          slivers: [
            SliverFloatingHeader(
              snapMode: FloatingHeaderSnapMode.scroll,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
              ),
            ),

            _buildContent(context, provider, status, items),
          ],
        ),
      ),
      bottomNavigationBar: items.isNotEmpty && (status == DataUiStatus.loaded || status == DataUiStatus.loading) ?
      PaginationNavigationWidget(
        currentPage: provider.currentPageAssets ?? 1,
        totalPages: provider.totalPagesAssets ?? 1,
        pageSize: provider.pageSizeAssets,
        onPageSizeChanged: provider.changePageSizeAssets,
        canGoPrevious: provider.canGoPreviousAssets,
        canGoNext: provider.canGoNextAssets,
        onPrevious: provider.goToPreviousPageAssets,
        onNext: provider.goToNextPageAssets,
        onFirst: provider.goToFirstPageAssets,
        onLast: provider.goToLastPageAssets,
        jumpToPage: provider.jumpToPageAssets,
        isLoading: status == DataUiStatus.loading,
        jumpController: _jumpController,
      ) : null,
    );
  }

  Widget _buildContent(BuildContext context, AssetCategoryDetailsProvider provider,
      DataUiStatus status, List<AssetListItem> items) {
    if (status == DataUiStatus.initial || status == DataUiStatus.loading) {
      return SliverList.builder(
        itemCount: 5,
        itemBuilder: (context, index) => const SkeletonLoaderCard(height: 70,),
      );
    }
    if (status == DataUiStatus.error) {
      return SliverFillRemaining(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(provider.assetCategoryAssetsError ?? 'Failed to load assets'),
          ),
        ),
      );
    }
    if (status == DataUiStatus.empty || items.isEmpty) {
      return SliverFillRemaining(child: _emptyView(context));
    }
    return SliverPadding(
      padding: const EdgeInsets.only(bottom: 16),
      sliver: SliverList.builder(
        itemCount: items.length,
        itemBuilder: (context, index) => AssetListCard(
          asset: items[index],
          companyId: provider.getCompanyId,
        ),
      ),
    );
  }

  Widget _emptyView(BuildContext context) {
    final isFiltered = _searchController.text.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.all(32),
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
                ? 'Try adjusting your search.'
                : 'No assets in this category yet. Create the first one.',
            style: Theme.of(context).textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
          if (!isFiltered) ...[
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () {
                // TODO: Create asset
              },
              icon: const Icon(Icons.add),
              label: const Text('Create Asset'),
            ),
          ],
        ],
      ),
    );
  }
}

class AssetListCard extends StatelessWidget {
  final AssetListItem asset;
  final String? companyId;
  const AssetListCard({super.key, required this.asset, this.companyId});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: companyId == null
          ? null
          : () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => AssetDetailsScreen(
                    assetId: asset.id.toString(),
                    companyId: companyId!,
                  ),
                ),
              ),
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: ListTile(
          contentPadding: const EdgeInsets.fromLTRB(12, 0, 0, 0),
          title: Column(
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

// class AssetCard extends StatelessWidget {
//   final AssetListItem asset;
//   const AssetCard({super.key, required this.asset});
//
//   Color statusColors (String status) {
//     return switch (status) {
//       'draft' => AppTheme.secondaryColor,
//       'active' => Colors.green,
//       'assigned' => Colors.orange,
//       'sold' => Colors.teal,
//       'breakdown' => AppTheme.dangerColor,
//       'lost' => AppTheme.dangerColor,
//       _ => Colors.grey,
//     };
//   }
//
//   resolveStatus(String statusKey) {
//     return statusKey.split('_').map((e) => e.capitalize()).join(' ');
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return Card(
//       margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
//       child: ListTile(
//         contentPadding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
//         title: Column(
//           crossAxisAlignment: CrossAxisAlignment.start,
//           mainAxisSize: MainAxisSize.min,
//           spacing: 4,
//           children: [
//             Row(
//               mainAxisAlignment: MainAxisAlignment.spaceBetween,
//               children: [
//                 GenericChip(
//                   label: asset.assetCode,
//                   color: Theme.of(context).brightness == Brightness.dark
//                       ? AppTheme.secondaryColor.toMaterialColor.shade700
//                       : AppTheme.secondaryColor,
//                   fontSize: Theme.of(context).textTheme.bodySmall?.fontSize,
//                 ),
//
//                 SolidColorChip(
//                   label: resolveStatus(asset.status),
//                   color: statusColors(asset.status),
//                   fontSize: Theme.of(context).textTheme.bodySmall?.fontSize,
//                 )
//               ],
//             ),
//             Text(
//               asset.name,
//               style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
//             ),
//           ],
//         ),
//         subtitle: Container(
//           margin: const EdgeInsets.only(top: 4),
//           padding: const EdgeInsets.all(8),
//           decoration: ShapeDecoration(
//             shape: RoundedRectangleBorder(
//               borderRadius: BorderRadius.circular(12),
//             ),
//             color: Theme.of(context).colorScheme.surfaceContainerHighest.withAlpha(120)
//           ),
//           child: Wrap(
//             spacing: 32,
//             runSpacing: 4,
//             children: [
//               TitleValueText(
//                 title: 'Category:',
//                 value: asset.categoryName,
//                 style: Theme.of(context).textTheme.bodySmall,
//               ),
//               TitleValueText(
//                 title: 'Sub-Category:',
//                 value: asset.subCategoryName,
//                 style: Theme.of(context).textTheme.bodySmall,
//               ),
//               TitleValueText(
//                 title: 'Purchase Cost:',
//                 value: asset.purchaseCost.toStringAsFixed(2),
//                 style: Theme.of(context).textTheme.bodySmall,
//               ),
//             ],
//           ),
//         ),
//       ),
//     );
//   }
// }
