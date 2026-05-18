import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:nexora/models/assetManagement/asset_category_models.dart';
import 'package:nexora/providers/assetManagementProviders/asset_category_details_provider.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:nexora/widgets/dialogs/confirmation_dialogs.dart';
import 'package:nexora/widgets/filters/search_filter_dropdown.dart';
import 'package:nexora/widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../../modals/audit_history_by_id_modal.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/text_item_display_widgets.dart';
import 'asset_category_screen.dart';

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
      provider.fetchUtils();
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
                      icon: Icons.groups_rounded,
                    ),
                    TabHeader(title: 'Assets', icon: Icons.inventory_rounded),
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

                      ElevatedButton(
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
                                color: categoryDetails.defaultIsDepreciable == true ? Colors.green : AppTheme.dangerColor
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
                for (var field in categoryDetails.assetFieldRequirements ?? <AssetFieldRequirement>[]) ...[
                  _AssetFieldRequirementCard(
                      categoryId: categoryDetails.id.toString(),
                      fieldRequirement: field,
                      provider: provider,
                      historyHeader: _assetCategoryDetailHeader(context, categoryDetails)
                  )
                ],
              ],

              Card(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                color: Colors.grey.withAlpha(60),
                child: ListTile(
                  shape: Theme.of(context).cardTheme.shape,
                  leading: const Icon(Icons.add_circle_outline_rounded),
                  title: const Text('Add Field Requirement'),
                  titleTextStyle: Theme.of(context).textTheme.bodyMedium,
                  iconColor: Colors.grey,
                  textColor: Colors.grey,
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
                      provider.assetCategorySetFieldRequirement(categoryDetails.id.toString(), payload);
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        Text(
          categoryDetails.name,
          style: Theme.of(context).textTheme.bodyLarge
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        GenericChip(
          label: categoryDetails.codePrefix,
          color:
          Theme.of(context).brightness ==
              Brightness.dark
              ? AppTheme
              .primaryColor
              .toMaterialColor
              .shade700
              : AppTheme.primaryColor,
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
          SearchFilterDropdown(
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

          SearchFilterDropdown(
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
  final AssetFieldRequirement fieldRequirement;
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
                        fieldRequirementKey = provider.utils?.assetFieldChoices.keys.firstWhere((key) {
                          return provider.utils?.assetFieldChoices[key] == fieldRequirement.fieldName;
                        });

                        fieldRequirementValue = provider.utils?.assetFieldRequirementLevel.keys.firstWhere((key) {
                          return provider.utils?.assetFieldRequirementLevel[key] == value;
                        });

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
                    provider.assetCategoryUpdateFieldRequirement(categoryId, fieldRequirement.id.toString(), payload);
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

          SearchFilterDropdown(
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

class _SubCategoriesList extends StatelessWidget {
  const _SubCategoriesList({super.key});

  @override
  Widget build(BuildContext context) {
    return const Placeholder();
  }
}

class _AssetsList extends StatelessWidget {
  const _AssetsList({super.key});

  @override
  Widget build(BuildContext context) {
    return const Placeholder();
  }
}
