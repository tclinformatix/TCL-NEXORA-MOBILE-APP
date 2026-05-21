import 'dart:async';
import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:nexora/models/assetManagement/asset_subcategory_models.dart';
import 'package:nexora/providers/assetManagementProviders/asset_subcategory_details_provider.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:nexora/utils/string_transformations.dart';
import 'package:nexora/widgets/dialogs/confirmation_dialogs.dart';
import 'package:nexora/widgets/filters/search_filter_dropdown.dart';
import 'package:nexora/widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../../modals/audit_history_by_id_modal.dart';
import '../../models/assetManagement/asset_category_models.dart';
import '../../models/assetManagement/asset_models.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../widgets/general/pagination_navigation_widget.dart';
import '../../widgets/general/text_item_display_widgets.dart';
import 'asset_category_details.dart';
import 'asset_screen.dart';
import 'asset_subcategory_screen.dart';

class AssetSubCategoryDetailsScreen extends StatefulWidget {
  final String subCategoryId;
  final String companyId;

  const AssetSubCategoryDetailsScreen({
    super.key,
    required this.subCategoryId,
    required this.companyId,
  });

  @override
  State<AssetSubCategoryDetailsScreen> createState() => _AssetSubCategoryDetailsScreenState();
}

class _AssetSubCategoryDetailsScreenState extends State<AssetSubCategoryDetailsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<AssetSubCategoryDetailsProvider>();
      provider.resetDataAndState(companyId: widget.companyId);
      await provider.checkActionPermissions(context: context);
      if (!mounted || !provider.hasViewPermission) return;
      await provider.fetchSubCategoryDetails(id: widget.subCategoryId);
      if (!mounted) return;
      provider.fetchUtils();
      provider.fetchSubCategoryAssets();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DefaultTabController(
        length: 2,
        child: NestedScrollView(
          headerSliverBuilder: (context, innerBoxIsScrolled) => [
            CustomSliverAppBar(
              floating: true,
              pinned: true,
              leading: IconButton(
                icon: const Icon(Icons.arrow_back_ios_new_rounded),
                onPressed: () => AppRoutes.navigatorKey.currentState?.pop(),
              ),
              title: 'Sub-Category Details',
              subtitle: context.watch<AssetSubCategoryDetailsProvider>().subCategoryDetails?.name,
              appBarBottomWidget: const PreferredSize(
                preferredSize: Size.fromHeight(kToolbarHeight - 14),
                child: TabBar(
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  tabs: [
                    TabHeader(title: 'Sub-Category Details', icon: Icons.list_rounded),
                    TabHeader(title: 'Assets', icon: Icons.inventory_2_outlined),
                  ],
                ),
              ),
            ),
          ],
          body: const TabBarView(
            children: [_SubCategoryDetailsTab(), _AssetsTab()],
          ),
        ),
      ),
    );
  }
}

// ── Tab 1: SubCategory Details ───────────────────────────────────────────────

class _SubCategoryDetailsTab extends StatelessWidget {
  const _SubCategoryDetailsTab();

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AssetSubCategoryDetailsProvider>();

    return RefreshIndicator(
      onRefresh: () => provider.fetchSubCategoryDetails(
        id: provider.subCategoryDetails?.id.toString() ?? '',
        force: true,
      ),
      child: _buildBody(context, provider),
    );
  }

  void _openEditModal(BuildContext context, AssetSubCategoryDetailModel existing) async {
    final provider = context.read<AssetSubCategoryDetailsProvider>();
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) => AssetSubCategoryFormModal(
        companyId: provider.companyId ?? '',
        categories: const [],
        type: AssetSubCategoryFormModalType.edit,
        existing: existing,
      ),
    );

    if (result == null || !context.mounted) return;
    await provider.updateSubCategory(existing.id.toString(), result);
  }

  Widget _buildBody(BuildContext context, AssetSubCategoryDetailsProvider provider) {
    final details = provider.subCategoryDetails;

    return CustomScrollView(
      slivers: [
        SliverList.list(
          children: [
            if (provider.subCategoryDetailsStatus == DataUiStatus.initial ||
                provider.subCategoryDetailsStatus == DataUiStatus.loading) ...[
              const SkeletonLoaderCard(height: 50),
              const SkeletonLoaderCard(height: 120),
              const SkeletonLoaderCard(height: 30),
              for (int i = 0; i < 3; i++) const SkeletonLoaderCard(height: 70),
            ] else if (provider.subCategoryDetailsStatus == DataUiStatus.error) ...[
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(provider.subCategoryDetailsError ?? 'Failed to load sub-category details'),
                ),
              ),
            ] else if (details == null) ...[
              const Center(child: Text('No details available')),
            ] else ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 6, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(child: _subCategoryHeader(context, details)),
                        if (provider.hasEditPermission) ...[
                          const SizedBox(width: 8),
                          Tooltip(
                            message: 'Edit Sub-Category',
                            child: ElevatedButton(
                              onPressed: () => _openEditModal(context, details),
                              style: ElevatedButton.styleFrom(
                                padding: const EdgeInsets.all(10),
                                shape: const CircleBorder(),
                                backgroundColor: Colors.orangeAccent,
                                overlayColor: Colors.black26,
                              ),
                              child: Icon(
                                Icons.edit_outlined,
                                size: Theme.of(context).textTheme.titleMedium?.fontSize,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),

                    TitleValueText(
                      title: 'Category:',
                      value: details.categoryName,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),

              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: Divider(height: 32),
              ),

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 12,
                  children: [

                    if (details.description.isNotEmpty)
                      Text(details.description, style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),

              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: Divider(height: 32),
              ),

              // Inherited field requirements
              const Padding(
                padding: EdgeInsets.only(left: 16, right: 16, bottom: 8),
                child: Text('Inherited Field Requirements (from Category)'),
              ),

              if (details.inheritedFieldRequirements.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    'No inherited field requirements from parent category.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey),
                  ),
                )
              else
                for (var field in details.inheritedFieldRequirements)
                  Card(
                    margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    color: Theme.of(context).brightness == Brightness.dark ? Colors.blueGrey.shade900 : Colors.blueGrey.shade100,
                    child: ListTile(
                      dense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                      title: Row(
                        children: [
                          Expanded(
                            child: LabelValueText(
                              label: 'Field Name:',
                              value: field.fieldName,
                              textStyle: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),

                          Expanded(
                            child: LabelValueText(
                              label: 'Requirement:',
                              value: field.requirement,
                              textStyle: Theme.of(context).textTheme.bodySmall,
                            ),
                          )
                        ],
                      ),
                    ),
                  ),

              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: Divider(height: 32),
              ),

              // Own field requirements
              const Padding(
                padding: EdgeInsets.only(left: 16, right: 16, bottom: 8),
                child: Text('Sub-Category Field Requirements'),
              ),

              if (details.fieldRequirements.isNotEmpty)
                for (var field in details.fieldRequirements)
                  _SubCategoryFieldRequirementCard(
                    subCategoryId: details.id.toString(),
                    fieldRequirement: field,
                    provider: provider,
                    headerWidget: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      spacing: 4,
                      children: [
                        _subCategoryHeader(context, details),
                        TitleValueText(
                          title: 'Field:',
                          value: field.fieldName,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),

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
                  onTap: provider.utilsStatus != DataUiStatus.loaded ? null : () async {
                    final usedFieldNames = {
                      ...details.fieldRequirements.map((f) => f.fieldName),
                      ...details.inheritedFieldRequirements.map((f) => f.fieldName),
                    };
                    final filteredFieldChoices = Map<String, String>.from(provider.utils?.assetFieldChoices ?? {})
                      ..removeWhere((_, v) => usedFieldNames.contains(v));
                    final payload = await showDialog(
                      context: context,
                      builder: (context) => _FieldRequirementCreateDialog(
                        assetFieldChoices: filteredFieldChoices,
                        assetFieldRequirementLevels: Map<String, String>.from(provider.utils?.assetFieldRequirementLevel ?? {}),
                        companyId: provider.companyId ?? '',
                      ),
                    );

                    if (payload != null) {
                      provider.setFieldRequirement(details.id.toString(), payload);
                    }
                  },
                ),
              ),

              const SizedBox(height: 16),
            ],
          ],
        ),
      ],
    );
  }

  Widget _subCategoryHeader(BuildContext context, AssetSubCategoryDetailModel details) {
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        GenericChip(
          label: details.codePrefix,
          color: Theme.of(context).brightness == Brightness.dark
              ? AppTheme.primaryColor.toMaterialColor.shade700
              : AppTheme.primaryColor,
        ),

        Text(
          details.name,
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.bold),
        ),
      ],
    );
  }
}

class _FieldRequirementCreateDialog extends StatelessWidget {
  final Map<String, String> assetFieldChoices;
  final Map<String, String> assetFieldRequirementLevels;
  final String companyId;

  const _FieldRequirementCreateDialog({
    required this.assetFieldChoices,
    required this.assetFieldRequirementLevels,
    required this.companyId,
  });

  @override
  Widget build(BuildContext context) {
    if (assetFieldChoices.isEmpty || assetFieldRequirementLevels.isEmpty) {
      return AlertDialog(
        title: const Text('Create Field Requirement'),
        content: const Text('No field choices available.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Close')),
        ],
      );
    }

    String? selectedFieldKey = assetFieldChoices.keys.first;
    String? selectedRequirementKey = assetFieldRequirementLevels.keys.first;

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
              selectedFieldKey = assetFieldChoices.keys.firstWhere(
                (key) => assetFieldChoices[key] == value,
                orElse: () => assetFieldChoices.keys.first,
              );
            },
          ),
          SearchFilterDropdown(
            isDense: false,
            label: 'Requirement',
            defaultValue: assetFieldRequirementLevels.values.first,
            values: [...assetFieldRequirementLevels.values],
            onChanged: (value) {
              selectedRequirementKey = assetFieldRequirementLevels.keys.firstWhere(
                (key) => assetFieldRequirementLevels[key] == value,
                orElse: () => assetFieldRequirementLevels.keys.first,
              );
            },
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8)),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () {
            final payload = {
              'field_name': selectedFieldKey,
              'requirement': selectedRequirementKey,
              'company_id': companyId,
            };
            Navigator.of(context).pop(payload);
          },
          style: ElevatedButton.styleFrom(visualDensity: VisualDensity.compact),
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _SubCategoryFieldRequirementCard extends StatelessWidget {
  final String subCategoryId;
  final AssetSubCategoryFieldRequirement fieldRequirement;
  final AssetSubCategoryDetailsProvider provider;
  final Widget headerWidget;

  const _SubCategoryFieldRequirementCard({
    required this.subCategoryId,
    required this.fieldRequirement,
    required this.provider,
    required this.headerWidget,
  });

  void _openHistoryModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) => Consumer<AssetSubCategoryDetailsProvider>(
        builder: (context, provider, _) {
          return AuditHistoryByIdModal(
            fetchAuditHistory: () => provider.fetchFieldRequirementHistory(
              fieldPk: fieldRequirement.id.toString(),
              force: true,
            ),
            title: 'Field Requirement History',
            moduleHeaderWidget: headerWidget,
            data: provider.fieldReqHistory,
            status: provider.fieldReqHistoryStatus,
            error: provider.fieldReqHistoryError,
          );
        },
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
            if (provider.hasEditPermission)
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
                      existingRequirement: fieldRequirement.requirement,
                      requirementOptions: [...Map<String, String>.from(provider.utils?.assetFieldRequirementLevel ?? {}).values],
                      onChanged: (value) {
                        final choices = Map<String, String>.from(provider.utils?.assetFieldChoices ?? {});
                        final levels = Map<String, String>.from(provider.utils?.assetFieldRequirementLevel ?? {});

                        fieldRequirementKey = choices.keys.firstWhere(
                          (key) => choices[key] == fieldRequirement.fieldName,
                          orElse: () => fieldRequirement.fieldName,
                        );
                        fieldRequirementValue = levels.keys.firstWhere(
                          (key) => levels[key] == value,
                          orElse: () => fieldRequirement.requirement,
                        );
                      },
                    ),
                  );

                  if (shouldSave == true && fieldRequirementKey != null && fieldRequirementValue != null) {
                    final payload = {
                      'field_name': fieldRequirementKey,
                      'requirement': fieldRequirementValue,
                    };
                    log(payload.toString(), name: 'SubCategory FieldRequirement update payload');
                    provider.updateFieldRequirement(subCategoryId, fieldRequirement.id.toString(), payload);
                  }
                },
                icon: const Icon(Icons.edit_note_rounded),
              ),
          ],
        ),
        trailing: PopupMenuButton(
          child: Container(padding: const EdgeInsets.all(8), child: const Icon(Icons.more_vert_rounded)),
          itemBuilder: (context) => [
            PopupMenuItem(
              onTap: () => _openHistoryModal(context),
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
                        await provider.deleteAssetSubCategoryFieldRequirement(subCategoryId, fieldRequirement.id.toString());
                        if (!context.mounted) return;
                        Navigator.of(context).pop();
                      },
                    )
                );
              },
              child: const Text('Delete'),
            ),
          ],
        ),
      ),
    );
  }
}

class _FieldRequirementEditDialog extends StatelessWidget {
  final String fieldName;
  final String existingRequirement;
  final List<String> requirementOptions;
  final void Function(String?) onChanged;

  const _FieldRequirementEditDialog({
    required this.fieldName,
    required this.existingRequirement,
    required this.requirementOptions,
    required this.onChanged,
  });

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
            defaultValue: existingRequirement,
            values: requirementOptions,
            onChanged: onChanged,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8)),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.of(context).pop(true),
          style: ElevatedButton.styleFrom(visualDensity: VisualDensity.compact),
          child: const Text('Save'),
        ),
      ],
    );
  }
}

// ── Tab 2: Assets ────────────────────────────────────────────────────────────

class _AssetsTab extends StatefulWidget {
  const _AssetsTab();

  @override
  State<_AssetsTab> createState() => _AssetsTabState();
}

class _AssetsTabState extends State<_AssetsTab> {
  final _searchController = TextEditingController();
  final _jumpController = TextEditingController();
  Timer? _searchDebounce;

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<AssetSubCategoryDetailsProvider>().handleAssetsSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<AssetSubCategoryDetailsProvider>().clearAssetsSearch();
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
    final provider = context.watch<AssetSubCategoryDetailsProvider>();
    final status = provider.subCategoryAssetsStatus;
    final items = provider.assets;

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () => provider.fetchSubCategoryAssets(),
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
                      ? IconButton(onPressed: _clearSearch, icon: const Icon(Icons.close_rounded))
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
      bottomNavigationBar: items.isNotEmpty && (status == DataUiStatus.loaded || status == DataUiStatus.loading)
          ? PaginationNavigationWidget(
              currentPage: provider.currentPageAssets ?? 1,
              totalPages: provider.totalPagesAssets ?? 1,
              canGoPrevious: provider.canGoPreviousAssets,
              canGoNext: provider.canGoNextAssets,
              onPrevious: provider.goToPreviousPageAssets,
              onNext: provider.goToNextPageAssets,
              onFirst: provider.goToFirstPageAssets,
              onLast: provider.goToLastPageAssets,
              jumpToPage: provider.jumpToPageAssets,
              isLoading: status == DataUiStatus.loading,
              jumpController: _jumpController,
            )
          : null,
    );
  }

  Widget _buildContent(BuildContext context, AssetSubCategoryDetailsProvider provider,
      DataUiStatus status, List<AssetListItem> items) {
    if (status == DataUiStatus.initial || status == DataUiStatus.loading) {
      return SliverList.builder(
        itemCount: 5,
        itemBuilder: (context, index) => const SkeletonLoaderCard(height: 70),
      );
    }
    if (status == DataUiStatus.error) {
      return SliverFillRemaining(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(provider.subCategoryAssetsError ?? 'Failed to load assets'),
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
        itemBuilder: (context, index) => AssetListCard(asset: items[index]),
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
            isFiltered ? 'Try adjusting your search.' : 'No assets in this sub-category yet.',
            style: Theme.of(context).textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
