import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:nexora/modals/audit_history_by_id_modal.dart';
import 'package:nexora/modals/audit_history_modal.dart';
import 'package:nexora/providers/projectManagementProviders/budget_items_provider.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/app_shell.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/widgets/cards/info_cards.dart';
import 'package:nexora/widgets/cards/outlined_cards.dart';
import 'package:nexora/widgets/dialogs/confirmation_dialogs.dart';
import 'package:nexora/widgets/filters/searchable_dropdown.dart';
import 'package:nexora/widgets/forms/read_only_field.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/chips.dart';
import 'package:nexora/widgets/general/custom_sliver_app_bar.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:nexora/widgets/general/modal_header_sliver_app_bar.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:nexora/widgets/general/infinite_scroll.dart';
import 'package:nexora/widgets/general/text_item_display_widgets.dart';
import 'package:nexora/widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../models/permission_models.dart';
import '../../models/projectManagement/budget/budget_items_models.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/color_utils.dart';
import '../../utils/common_primitives.dart';
import '../../utils/input_formatting.dart';
import '../../utils/permission_registry.dart';
import '../../providers/common/paged_list.dart';

final numberFormat = NumberFormat.decimalPatternDigits(decimalDigits: 3);

class BudgetItemsScreen extends StatefulWidget {
  const BudgetItemsScreen({super.key});

  @override
  State<BudgetItemsScreen> createState() => _BudgetItemsScreenState();
}

class _BudgetItemsScreenState extends State<BudgetItemsScreen> {
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;

  Future<void> _refresh() async {
    final provider = context.read<BudgetItemsProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted) return;
    if (!provider.hasViewPermission) return;
    await provider.fetchUtils();
    if (!mounted) return;
    if (provider.selectedCompanyId == null) return;
    await provider.fetchItems();
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<BudgetItemsProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<BudgetItemsProvider>().clearSearch();
  }

  Future<void> _openFormModal(
    BuildContext context, {
    required BudgetItemFormMode mode,
    BudgetLineListDetail? existing,
  }) async {
    final provider = context.read<BudgetItemsProvider>();

    final result = await showAppSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) =>
          BudgetItemFormModal(mode: mode, existingItem: existing),
    );

    if (result == null || !context.mounted) return;

    if (mode == BudgetItemFormMode.create) {
      await provider.createBudgetItem(data: result);
    } else if (mode == BudgetItemFormMode.edit && existing != null) {
      await provider.updateBudgetItem(id: existing.uuid, data: result);
    }
  }

  void _openModelHistoryModal(BuildContext context) {
    showAppSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => const AuditHistoryModal(
        baseEndpoint: ApiEndpoints.budgetItemModelHistory,
        fallbackModelName: 'Budget Line',
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final provider = context.read<BudgetItemsProvider>();
      provider.resetStateAndData();
      await _refresh();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchDebounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<BudgetItemsProvider>();
    final itemTypes = provider.itemTypes;
    final hasItems = itemTypes.isNotEmpty;

    return AppShell(
      currentRoute: AppRoutes.budgetItems,
      endDrawer: _buildFilters(),
      floatingActionButton: provider.itemsStatus == DataUiStatus.loading
          ? null
          : hasItems && provider.itemsStatus == DataUiStatus.loaded
          ? (provider.hasCreatePermission ||
                    provider.hasAuditViewModelPermission)
                ? ExpandableFab(
                    children: [
                      if (provider.hasAuditViewModelPermission)
                        ActionButton(
                          onPressed: () => _openModelHistoryModal(context),
                          icon: Icons.history_rounded,
                          color: AppTheme.secondaryColor,
                          tooltip: 'View History',
                        ),
                      if (provider.hasCreatePermission)
                        ActionButton(
                          onPressed: () => _openFormModal(
                            context,
                            mode: BudgetItemFormMode.create,
                          ),
                          icon: Icons.add_rounded,
                          color: AppTheme.primaryColor,
                          tooltip: 'Add Budget Item',
                        ),
                    ],
                  )
                : null
          : provider.hasCreatePermission && provider.selectedCompanyId != null
          ? FloatingActionButton(
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              onPressed: () =>
                  _openFormModal(context, mode: BudgetItemFormMode.create),
              tooltip: 'Add Budget Item',
              child: const Icon(Icons.add_rounded),
            )
          : null,
      child: Builder(
        builder: (context) => RefreshIndicator(
          onRefresh: _refresh,
          child: InfiniteScroll(
            list: provider.list,
            child: CustomScrollView(
              slivers: [
                CustomSliverAppBar(
                  floating: true,
                  pinned: true,
                  title: 'Budget Items',
                  subtitle: provider.selectedCompany?.companyName,
                  appBarBottomWidget: PreferredSize(
                    preferredSize: const Size.fromHeight(kToolbarHeight + 6),
                    child: Padding(
                      padding: const EdgeInsets.only(
                        left: 16,
                        right: 16,
                        bottom: 8,
                        top: 6,
                      ),
                      child: CustomTextFormField(
                        controller: _searchController,
                        hint: 'Search budget items...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffix: _searchController.text.isNotEmpty
                            ? IconButton(
                                tooltip: 'Clear',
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
                        PermissionFeature.budgetItems,
                        PermissionAction.view,
                      ),
                    ),
                  ),
                ] else if (provider.itemsStatus == DataUiStatus.loading ||
                    provider.utilsStatus == DataUiStatus.loading) ...[
                  const SliverFillRemaining(
                    child: GenericSkeletonLoader(itemCount: 6, itemHeight: 120),
                  ),
                ] else if (provider.itemsStatus == DataUiStatus.error) ...[
                  SliverFillRemaining(
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          provider.itemsError ?? 'Failed to load budget items',
                        ),
                      ),
                    ),
                  ),
                ] else if (provider.selectedCompanyId == null) ...[
                  _noCompanySelectedView(),
                ] else if (provider.itemsStatus == DataUiStatus.empty) ...[
                  _noItemsView(),
                ] else if (provider.itemsStatus == DataUiStatus.initial) ...[
                  const SliverToBoxAdapter(child: SizedBox.shrink()),
                ] else ...[
                  SliverList.list(
                    children: [
                      ...itemTypes.map(
                        (itemType) => Padding(
                          padding: const EdgeInsetsGeometry.only(bottom: 8),
                          child: ItemTypeSection(
                            itemType: itemType,
                            hasViewPermission: provider.hasViewPermission,
                            hasEditPermission: provider.hasEditPermission,
                            hasDeletePermission: provider.hasDeletePermission,
                            hasAuditViewPermission:
                                provider.hasAuditViewPermission,
                            onView: (context, line) => _openFormModal(
                              context,
                              mode: BudgetItemFormMode.view,
                              existing: line,
                            ),
                            onEdit: (context, line) => _openFormModal(
                              context,
                              mode: BudgetItemFormMode.edit,
                              existing: line,
                            ),
                            onDelete: (context, line) => showAppDialog(
                              context: context,
                              builder: (ctx) => DeleteDialog(
                                title: 'Delete Budget Item',
                                subtitle:
                                    'Are you sure you want to delete this budget item?',
                                content: Text(
                                  '${line.boqItem.name} (${line.boqItem.sku})',
                                  style: Theme.of(context).textTheme.bodyMedium
                                      ?.copyWith(fontWeight: FontWeight.bold),
                                ),
                                isIrreversible: true,
                                onDelete: () {
                                  provider.deleteBudgetItem(id: line.uuid);
                                  if (!ctx.mounted) return;
                                  Navigator.pop(ctx);
                                },
                              ),
                            ),
                            onAuditHistory: (context, line) =>
                                showAppSheet(
                                  context: context,
                                  useSafeArea: true,
                                  isScrollControlled: true,
                                  requestFocus: false,
                                  builder: (ctx) =>
                                      Consumer<BudgetItemsProvider>(
                                        builder: (context, provider, _) {
                                          return AuditHistoryByIdModal(
                                            fetchAuditHistory: () =>
                                                provider.fetchHistoryById(
                                                  id: line.uuid,
                                                  force: true,
                                                ),
                                            title: 'Budget Line History',
                                            moduleHeaderWidget:
                                                BudgetLineHistoryHeader(
                                                  response: provider
                                                      .historyById
                                                      ?.moduleData,
                                                ),
                                            data: provider.historyById,
                                            status: provider.historyByIdStatus,
                                            error: provider.historyByIdError,
                                          );
                                        },
                                      ),
                                ),
                          ),
                        ),
                      ),

                      TotalsFooter(
                        list: provider.list,
                        grandTotal: provider.grandTotal,
                      ),
                    ],
                  ),
                  PagedListFooter(list: provider.list),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final filterWidth = constraints.maxWidth > 600
            ? 300.0
            : constraints.maxWidth;
        return Consumer<BudgetItemsProvider>(
          builder: (context, provider, _) {
            final companyValues =
                provider.filterCompanies
                    .map((e) => e.companyName)
                    .where((e) => e.isNotEmpty)
                    .toList()
                  ..sort();
            final projectValues = provider.filterProjects
                ?.map((e) => '${e.name} (${e.code})')
                .toList();
            final boqHeaderValues = provider.filterBoqHeaders
                ?.map((e) => '${e.code} - ${e.title}')
                .toList();
            final boqItemValues = provider.filterBoqItems
                ?.map((e) => e.code)
                .toList();
            final budgetHeaderValues = provider.filterBudgetHeaders
                ?.map((e) => e.title)
                .toList();
            final versionValues = provider.filterVersions
                ?.map((e) => 'Version ${e.versionNo}')
                .toList();

            final hasActiveFilters =
                provider.selectedProjectCode != null ||
                provider.selectedBoqHeaderPk != null ||
                provider.selectedBoqItemPk != null ||
                provider.selectedBudgetHeaderPk != null ||
                provider.selectedVersionPk != null;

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
                              const Expanded(child: Text('Filters')),
                              IconButton(
                                tooltip: 'Close',
                                onPressed: () =>
                                    Scaffold.of(context).closeEndDrawer(),
                                icon: const Icon(Icons.close),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  if (provider.utilsStatus == DataUiStatus.error) ...[
                    OutlinedErrorCard(
                      title: 'Filter Data Error',
                      message:
                          provider.utilsError ?? 'Failed to load filter data',
                      isExpanded: true,
                    ),
                  ] else ...[
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        children: [
                          SearchableDropdown(
                            isDense: false,
                            isLoading:
                                provider.utilsStatus == DataUiStatus.loading &&
                                provider.filterCompanies.isEmpty,
                            label: 'Company',
                            icon: Icons.apartment_rounded,
                            width: filterWidth,
                            defaultValue: 'Select Company',
                            selectedValue:
                                provider.selectedCompany?.companyName,
                            values: companyValues,
                            onChanged: (value) {
                              if (value == null) {
                                provider.selectCompany(null);
                                return;
                              }
                              final matches = provider.filterCompanies
                                  .where((c) => c.companyName == value)
                                  .toList();
                              provider.selectCompany(
                                matches.isEmpty ? null : matches.first.id,
                              );
                            },
                          ),
                          const SizedBox(height: 12),
                          SearchableDropdown(
                            isDense: false,
                            enabled: provider.selectedCompanyId != null,
                            isLoading:
                                provider.utilsStatus == DataUiStatus.loading,
                            label: 'Project',
                            icon: Icons.folder_outlined,
                            width: filterWidth,
                            defaultValue: 'All Projects',
                            selectedValue: provider.selectedProject != null
                                ? '${provider.selectedProject!.name} (${provider.selectedProject!.code})'
                                : null,
                            values: projectValues,
                            onChanged: (value) {
                              if (value == null) {
                                provider.selectProject(null);
                                return;
                              }
                              final matches = provider.filterProjects
                                  ?.where(
                                    (p) => '${p.name} (${p.code})' == value,
                                  )
                                  .toList();
                              provider.selectProject(
                                matches == null || matches.isEmpty
                                    ? null
                                    : matches.first.code,
                              );
                            },
                          ),
                          const SizedBox(height: 12),
                          SearchableDropdown(
                            isDense: false,
                            enabled: provider.selectedProjectCode != null,
                            isLoading:
                                provider.utilsStatus == DataUiStatus.loading,
                            label: 'BOQ Header',
                            icon: Icons.work_outline_rounded,
                            width: filterWidth,
                            defaultValue: 'All BOQ Headers',
                            selectedValue: provider.selectedBoqHeader != null
                                ? '${provider.selectedBoqHeader!.code} - ${provider.selectedBoqHeader!.title}'
                                : null,
                            values: boqHeaderValues,
                            onChanged: (value) {
                              if (value == null) {
                                provider.selectBoqHeader(null);
                                return;
                              }
                              final matches = provider.filterBoqHeaders
                                  ?.where(
                                    (h) => '${h.code} - ${h.title}' == value,
                                  )
                                  .toList();
                              provider.selectBoqHeader(
                                matches == null || matches.isEmpty
                                    ? null
                                    : matches.first.pk,
                              );
                            },
                          ),
                          const SizedBox(height: 12),
                          SearchableDropdown(
                            isDense: false,
                            enabled: provider.selectedBoqHeaderPk != null,
                            isLoading:
                                provider.utilsStatus == DataUiStatus.loading,
                            label: 'BOQ Item',
                            icon: Icons.list_alt_outlined,
                            width: filterWidth,
                            defaultValue: 'All BOQ Items',
                            selectedValue: provider.selectedBoqItem?.code,
                            values: boqItemValues,
                            onChanged: (value) {
                              if (value == null) {
                                provider.selectBoqItem(null);
                                return;
                              }
                              final matches = provider.filterBoqItems
                                  ?.where((i) => i.code == value)
                                  .toList();
                              provider.selectBoqItem(
                                matches == null || matches.isEmpty
                                    ? null
                                    : matches.first.pk,
                              );
                            },
                          ),
                          const SizedBox(height: 12),
                          SearchableDropdown(
                            isDense: false,
                            enabled: provider.selectedBoqItemPk != null,
                            isLoading:
                                provider.utilsStatus == DataUiStatus.loading,
                            label: 'Budget Header',
                            icon: Icons.account_balance_wallet_outlined,
                            width: filterWidth,
                            defaultValue: 'All Budget Headers',
                            selectedValue: provider.selectedBudgetHeader?.title,
                            values: budgetHeaderValues,
                            onChanged: (value) {
                              if (value == null) {
                                provider.selectBudgetHeader(null);
                                return;
                              }
                              final matches = provider.filterBudgetHeaders
                                  ?.where((h) => h.title == value)
                                  .toList();
                              provider.selectBudgetHeader(
                                matches == null || matches.isEmpty
                                    ? null
                                    : matches.first.pk,
                              );
                            },
                          ),
                          const SizedBox(height: 12),
                          SearchableDropdown(
                            isDense: false,
                            enabled: provider.selectedBudgetHeaderPk != null,
                            isLoading:
                                provider.utilsStatus == DataUiStatus.loading,
                            label: 'Version',
                            icon: Icons.layers_outlined,
                            width: filterWidth,
                            defaultValue: 'All Versions',
                            selectedValue: provider.selectedVersion != null
                                ? 'Version ${provider.selectedVersion!.versionNo}'
                                : null,
                            values: versionValues,
                            onChanged: (value) {
                              if (value == null) {
                                provider.selectVersion(null);
                                return;
                              }
                              final matches = provider.filterVersions
                                  ?.where(
                                    (v) => 'Version ${v.versionNo}' == value,
                                  )
                                  .toList();
                              provider.selectVersion(
                                matches == null || matches.isEmpty
                                    ? null
                                    : matches.first.pk,
                              );
                            },
                          ),
                          const Divider(height: 32),
                          if (hasActiveFilters)
                            Align(
                              alignment: AlignmentDirectional.centerEnd,
                              child: ElevatedButton(
                                onPressed: () => provider.clearFilters(),
                                child: const Text('Reset Filters'),
                              ),
                            ),
                        ],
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
            'No Company Selected.\nSelect a company from filters to load budget items.',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }

  Widget _noItemsView() {
    final provider = context.read<BudgetItemsProvider>();
    final isFiltered =
        _searchController.text.isNotEmpty ||
        provider.selectedProjectCode != null ||
        provider.selectedBudgetHeaderPk != null;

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
                    : Icons.receipt_long_outlined,
                size: 60,
              ),
              const SizedBox(height: 12),
              Text(
                isFiltered ? 'No Results Found' : 'No Budget Items Found',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                isFiltered
                    ? 'Try adjusting your search or filters.'
                    : 'No budget items for the selected filters.',
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              if (!isFiltered && provider.hasCreatePermission) ...[
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () =>
                      _openFormModal(context, mode: BudgetItemFormMode.create),
                  icon: const Icon(Icons.add),
                  label: const Text('Add Budget Item'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class BudgetLineHistoryHeader extends StatelessWidget {
  final BudgetLineHistoryByIdData? response;
  const BudgetLineHistoryHeader({super.key, this.response});

  @override
  Widget build(BuildContext context) {
    return Column(
      spacing: 4,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            TitleValueText(
              title: 'Budget Header:',
              value: response?.budgetHeaderTitle ?? 'N/A',
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            GenericChip(
              label: 'Version ${response?.budgetHeaderVersion ?? 'N/A'}',
              color: Colors.blue,
            ),
          ],
        ),
        Wrap(
          spacing: 16,
          runSpacing: 4,
          children: [
            TitleValueText(
              title: 'BOQ Item:',
              value: response?.boqItem ?? 'N/A',
            ),
            TitleValueText(title: 'Unit:', value: response?.unit ?? 'N/A'),
          ],
        ),
      ],
    );
  }
}

class TotalsFooter extends StatelessWidget {
  final PagedList<BudgetLineListDetail> list;

  /// Over every line, loaded or not.
  final BudgetLineGrandTotal? grandTotal;

  const TotalsFooter({super.key, required this.list, required this.grandTotal});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: ShapeDecoration(
        color: Colors.blueGrey.withAlpha(25),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          if (list.hasMore) ...[
            TotalsRow(
              label: 'Loaded so far',
              totalQuantity: BudgetLineFetchResponse.quantity(list.items),
              totalCost: BudgetLineFetchResponse.cost(list.items),
              isGrandTotal: false,
            ),
            const Divider(),
          ],
          TotalsRow(
            label: 'Grand Total',
            totalQuantity: grandTotal?.totalQuantity ?? 0,
            totalCost: grandTotal?.totalCost ?? 0,
            isGrandTotal: true,
          ),
        ],
      ),
    );
  }
}

class ItemTypeSection extends StatefulWidget {
  final BudgetLineItemType itemType;
  final bool hasViewPermission;
  final bool hasEditPermission;
  final bool hasDeletePermission;
  final bool hasAuditViewPermission;
  final void Function(BuildContext context, BudgetLineListDetail line) onView;
  final void Function(BuildContext context, BudgetLineListDetail line) onEdit;
  final void Function(BuildContext context, BudgetLineListDetail line) onDelete;
  final void Function(BuildContext context, BudgetLineListDetail line)
  onAuditHistory;

  const ItemTypeSection({
    super.key,
    required this.itemType,
    required this.onView,
    required this.onEdit,
    required this.hasViewPermission,
    required this.hasEditPermission,
    required this.hasDeletePermission,
    required this.hasAuditViewPermission,
    required this.onDelete,
    required this.onAuditHistory,
  });

  @override
  State<ItemTypeSection> createState() => _ItemTypeSectionState();
}

class _ItemTypeSectionState extends State<ItemTypeSection> {
  final _itemTypeExpansibleController = ExpansibleController();

  @override
  void dispose() {
    super.dispose();
    _itemTypeExpansibleController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final totalItems = widget.itemType.categories.fold<int>(
      0,
      (sum, cat) => sum + cat.budgetLines.length,
    );
    return Expansible(
      controller: _itemTypeExpansibleController,
      headerBuilder: (context, animation) {
        return ItemTypeHeader(
          name: widget.itemType.name,
          itemCount: totalItems,
          totalQuantity: widget.itemType.totalQuantity,
          totalCost: widget.itemType.totalCost,
          isExpanded: _itemTypeExpansibleController.isExpanded,
          onToggle: () {
            setState(() {
              _itemTypeExpansibleController.isExpanded
                  ? _itemTypeExpansibleController.collapse()
                  : _itemTypeExpansibleController.expand();
            });
          },
        );
      },
      bodyBuilder: (context, animation) {
        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          padding: const EdgeInsets.only(left: 12),
          decoration: const BoxDecoration(
            border: Border(
              left: BorderSide(color: AppTheme.secondaryColor, width: 2),
            ),
          ),
          child: Column(
            spacing: 12,
            children: [
              for (final category in widget.itemType.categories) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 12,
                  ),
                  decoration: ShapeDecoration(
                    shape: RoundedSuperellipseBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    color: Colors.grey.withAlpha(60),
                  ),
                  child: Column(
                    children: [
                      CategoryHeader(
                        name: category.name,
                        itemCount: category.budgetLines.length,
                        totalQuantity: numberFormat.format(
                          category.totalQuantity,
                        ),
                        totalCost: numberFormat.format(category.totalCost),
                      ),
                      const SizedBox(height: 8),
                      ListView.separated(
                        itemCount: category.budgetLines.length,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        separatorBuilder: (context, index) =>
                            const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final line = category.budgetLines[index];
                          return BudgetLineCard(
                            item: line,
                            canView: widget.hasViewPermission,
                            canEdit: widget.hasEditPermission,
                            canDelete: widget.hasDeletePermission,
                            canAudit: widget.hasAuditViewPermission,
                            onView: () => widget.onView(context, line),
                            onEdit: () => widget.onEdit(context, line),
                            onDelete: () => widget.onDelete(context, line),
                            onAuditHistory: () =>
                                widget.onAuditHistory(context, line),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      },
      expansibleBuilder: (context, header, body, animation) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [header, body],
        );
      },
    );
  }
}

// ─── ITEM TYPE HEADER ─────────────────────────────────────────────────────────

class ItemTypeHeader extends StatelessWidget {
  final String name;
  final int itemCount;
  final double totalQuantity;
  final double totalCost;
  final bool isExpanded;
  final VoidCallback onToggle;

  const ItemTypeHeader({
    super.key,
    required this.name,
    required this.itemCount,
    required this.totalQuantity,
    required this.totalCost,
    required this.isExpanded,
    required this.onToggle,
  });

  String get _displayName {
    return name
        .split('_')
        .map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}')
        .join(' ');
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: InkWell(
        borderRadius: !isExpanded
            ? BorderRadius.circular(12)
            : const BorderRadius.only(
                topLeft: Radius.circular(12),
                topRight: Radius.circular(12),
              ),
        onTap: onToggle,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          // margin: const EdgeInsets.symmetric(horizontal: 16),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: ShapeDecoration(
            color: AppTheme.primaryColor.withAlpha(20),
            shape: RoundedSuperellipseBorder(
              borderRadius: !isExpanded
                  ? BorderRadius.circular(12)
                  : const BorderRadius.only(
                      topLeft: Radius.circular(12),
                      topRight: Radius.circular(12),
                    ),
              side: BorderSide(
                color: AppTheme.primaryColor.withAlpha(60),
                width: 1,
              ),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AnimatedRotation(
                turns: isExpanded ? 0.25 : 0,
                duration: const Duration(milliseconds: 200),
                child: const Icon(
                  Icons.chevron_right_rounded,
                  color: AppTheme.primaryColor,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _displayName,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ),
                        GenericChip(
                          label:
                              '$itemCount ${itemCount == 1 ? 'item' : 'items'}',
                          color: Theme.of(context).brightness == Brightness.dark
                              ? AppTheme.primaryColor.toMaterialColor.shade700
                              : AppTheme.primaryColor,
                        ),
                      ],
                    ),

                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 16,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.start,
                      children: [
                        TitleValueText(
                          title: 'Qty: ',
                          value: numberFormat.format(totalQuantity),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        TitleValueText(
                          title: 'Cost: ',
                          value: numberFormat.format(totalCost),
                          style: Theme.of(context).textTheme.bodySmall,
                          valueStyle: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color:
                                    Theme.of(context).brightness ==
                                        Brightness.dark
                                    ? AppTheme
                                          .secondaryColor
                                          .toMaterialColor
                                          .shade700
                                    : AppTheme.secondaryColor,
                              ),
                        ),
                      ],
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

// ─── CATEGORY HEADER ──────────────────────────────────────────────────────────

class CategoryHeader extends StatelessWidget {
  final String name;
  final int itemCount;
  final String totalQuantity;
  final String totalCost;

  const CategoryHeader({
    super.key,
    required this.name,
    required this.itemCount,
    required this.totalQuantity,
    required this.totalCost,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.only(left: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  name,
                  style: textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              GenericChip(
                label: '$itemCount ${itemCount == 1 ? 'item' : 'items'}',
                color: Theme.of(context).brightness == Brightness.dark
                    ? Colors.blueGrey.shade300
                    : Colors.blueGrey,
              ),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              TitleValueText(
                title: 'Qty:',
                value: totalQuantity,
                style: textTheme.bodySmall,
              ),
              TitleValueText(
                title: 'Cost:',
                value: totalCost,
                style: textTheme.bodySmall,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ─── BUDGET LINE CARD ─────────────────────────────────────────────────────────

class BudgetLineCard extends StatelessWidget {
  final BudgetLineListDetail item;
  final bool canView;
  final bool canEdit;
  final bool canDelete;
  final bool canAudit;
  final VoidCallback onView;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onAuditHistory;

  const BudgetLineCard({
    super.key,
    required this.item,
    required this.canView,
    required this.canEdit,
    required this.canDelete,
    required this.canAudit,
    required this.onView,
    required this.onEdit,
    required this.onDelete,
    required this.onAuditHistory,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 8, 0, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            // Item name + SKU
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            item.boqItem.name,
                            style: textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          if (item.boqItem.sku.isNotEmpty) ...[
                            GenericChip(
                              label: "SKU: ${item.boqItem.sku}",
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
                        ],
                      ),
                      // Sub-category
                      TitleValueText(
                        title: 'Sub-Category:',
                        value: item.boqItemSubCategory.name,
                        style: textTheme.labelLarge,
                      ),
                    ],
                  ),
                ),
                PopupMenuButton(
                  padding: EdgeInsets.zero,
                  itemBuilder: (context) {
                    final menuItems = <PopupMenuEntry>[];
                    if (canView) {
                      menuItems.add(
                        PopupMenuItem(
                          onTap: onView,
                          child: const Text('View Details'),
                        ),
                      );
                    }
                    if (canEdit) {
                      menuItems.add(
                        PopupMenuItem(onTap: onEdit, child: const Text('Edit')),
                      );
                    }
                    if (canDelete) {
                      menuItems.add(
                        PopupMenuItem(
                          onTap: onDelete,
                          child: const Text('Delete'),
                        ),
                      );
                    }
                    if (canAudit) {
                      menuItems.add(
                        PopupMenuItem(
                          onTap: onAuditHistory,
                          child: const Text('View Audit History'),
                        ),
                      );
                    }
                    return menuItems;
                  },
                ),
              ],
            ),
            // Metrics row
            Container(
              margin: const EdgeInsets.only(right: 10),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: ShapeDecoration(
                shape: RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                color: colorScheme.surfaceContainerHighest.withAlpha(80),
              ),
              child: Wrap(
                spacing: 16,
                runSpacing: 4,
                children: [
                  TitleValueText(
                    title: 'Qty:',
                    value: numberFormat.format(item.plannedQuantity),
                    style: textTheme.labelLarge,
                  ),
                  TitleValueText(
                    title: 'Rate:',
                    value: numberFormat.format(item.plannedRate),
                    style: textTheme.labelLarge,
                  ),
                  TitleValueText(
                    title: 'Cost:',
                    value: numberFormat.format(item.plannedCost),
                    style: textTheme.labelLarge,
                    valueStyle: textTheme.labelLarge?.copyWith(
                      color: Theme.of(context).brightness == Brightness.dark
                          ? AppTheme.secondaryColor.toMaterialColor.shade700
                          : AppTheme.secondaryColor,
                    ),
                  ),
                  TitleValueText(
                    title: 'Consumption:',
                    value: numberFormat.format(item.consumption),
                    style: textTheme.labelLarge,
                  ),
                ],
              ),
            ),
            // Budget header info

            Wrap(
              spacing: 16,
              runSpacing: 4,
              children: [
                TitleValueText(
                  title: 'Base:',
                  value:
                      '${item.boqItem.baseUomName} (${item.boqItem.baseUomSymbol})',
                  style: textTheme.labelLarge,
                ),
                TitleValueText(
                  title: 'Purchase:',
                  value:
                      '${item.boqItem.purchaseUomName} (${item.boqItem.purchaseUomSymbol})',
                  style: textTheme.labelLarge,
                ),
                TitleValueText(
                  title: 'Sale:',
                  value:
                      '${item.boqItem.saleUomName} (${item.boqItem.saleUomSymbol})',
                  style: textTheme.bodySmall,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ─── TOTALS ROW ───────────────────────────────────────────────────────────────

class TotalsRow extends StatelessWidget {
  final String label;
  final double totalQuantity;
  final double totalCost;
  final bool isGrandTotal;

  const TotalsRow({
    super.key,
    required this.label,
    required this.totalQuantity,
    required this.totalCost,
    required this.isGrandTotal,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final color = isGrandTotal ? AppTheme.primaryColor : Colors.blueGrey;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        Text(
          label,
          style: textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),

        Wrap(
          spacing: 24,
          runSpacing: 4,
          children: [
            LabelValueText(
              label: 'Quantity',
              value: numberFormat.format(totalQuantity),
              textStyle: textTheme.bodySmall,
            ),
            LabelValueText(
              label: 'Cost',
              value: numberFormat.format(totalCost),
              textStyle: textTheme.bodySmall,
              valueStyle: textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: AppTheme.secondaryColor,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

// ─── FORM MODAL ───────────────────────────────────────────────────────────────

enum BudgetItemFormMode { create, edit, view }

class BudgetItemFormModal extends StatefulWidget {
  final BudgetItemFormMode mode;
  final BudgetLineListDetail? existingItem;

  const BudgetItemFormModal({super.key, required this.mode, this.existingItem});

  @override
  State<BudgetItemFormModal> createState() => _BudgetItemFormModalState();
}

class _BudgetItemFormModalState extends State<BudgetItemFormModal> {
  final _formKey = GlobalKey<FormState>();
  final _plannedQtyController = TextEditingController();
  final _plannedRateController = TextEditingController();
  double _plannedCost = 0;

  String? _selectedItemTypeKey;
  String? _selectedUnitId;

  bool get _isCreate => widget.mode == BudgetItemFormMode.create;
  bool get _isEdit => widget.mode == BudgetItemFormMode.edit;
  bool get _isView => widget.mode == BudgetItemFormMode.view;

  String _modalTitle() => switch (widget.mode) {
    BudgetItemFormMode.create => 'Add Budget Item',
    BudgetItemFormMode.edit => 'Edit Budget Item',
    BudgetItemFormMode.view => 'Budget Item Details',
  };

  IconData _modalIcon() => switch (widget.mode) {
    BudgetItemFormMode.create => Icons.add_circle_outline,
    BudgetItemFormMode.edit => Icons.edit_outlined,
    BudgetItemFormMode.view => Icons.visibility_outlined,
  };

  void _recalcCost() {
    final qty = double.tryParse(_plannedQtyController.text);
    final rate = double.tryParse(_plannedRateController.text);
    if (qty != null && rate != null) {
      _plannedCost = (qty * rate);
    }
  }

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = context.read<BudgetItemsProvider>();

      if (_isCreate) {
        provider.clearModalState();
      } else if (widget.existingItem != null) {
        final item = widget.existingItem!;
        _plannedQtyController.text = numberFormat.format(item.plannedQuantity);
        _plannedRateController.text = numberFormat.format(item.plannedRate);
        _plannedCost = item.plannedCost;
        _selectedItemTypeKey = item.boqItemType;
        provider.initModalForEdit(item);
      }
    });
  }

  @override
  void dispose() {
    _plannedQtyController.dispose();
    _plannedRateController.dispose();
    super.dispose();
  }

  bool get _canSubmit {
    final provider = context.read<BudgetItemsProvider>();
    if (_isView) return false;

    final hasItem = provider.modalItemId != null;
    final hasItemType = _selectedItemTypeKey != null;
    final hasUnit =
        _selectedUnitId != null || (_isEdit && provider.editingDetail != null);
    final hasQty = _plannedQtyController.text.trim().isNotEmpty;
    final hasRate = _plannedRateController.text.trim().isNotEmpty;
    final hasVersion = provider.modalVersionPk != null;

    if (_isCreate) {
      return provider.modalBudgetHeaderPk != null &&
          hasItem &&
          hasItemType &&
          hasUnit &&
          hasQty &&
          hasRate &&
          hasVersion;
    }
    return hasItem && hasItemType && hasUnit && hasQty && hasRate && hasVersion;
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final provider = context.read<BudgetItemsProvider>();

    final unitId = _selectedUnitId ?? provider.editingDetail?.unit.uuid;
    if (unitId == null) return;

    final payload = <String, dynamic>{
      'boq_item': provider.modalItemId,
      'boq_item_type': _selectedItemTypeKey,
      'planned_quantity': double.tryParse(_plannedQtyController.text) ?? 0,
      'unit': unitId,
      'planned_rate': double.tryParse(_plannedRateController.text) ?? 0,
      'planned_cost': numberFormat.format(_plannedCost),
      if (_isCreate) 'consumption': 0,
      if (_isCreate) 'boq_budgeting_header': provider.modalBudgetHeaderPk,
      if (_isCreate && provider.modalVersionPk != null)
        'version_id': provider.modalVersionPk,
    };

    Navigator.pop(context, payload);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<BudgetItemsProvider>();

    return SafeArea(
      child: Padding(
        padding: const EdgeInsetsGeometry.symmetric(
          horizontal: 16,
          vertical: 8,
        ),
        child: Form(
          key: _formKey,
          child: CustomScrollView(
            slivers: [
              ModalHeaderSliverAppBar(
                icon: _modalIcon(),
                title: _modalTitle(),
                onClose: () => Navigator.pop(context),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                sliver: SliverList.list(
                  children: [
                    // ── BUDGET CONTEXT (create only) ──────────────────────────
                    if (_isCreate) ...[
                      const _SectionLabel(label: 'BUDGET CONTEXT'),
                      const SizedBox(height: 12),
                      SearchableDropdown(
                        isDense: false,
                        enabled: true,
                        isRequired: true,
                        isLoading:
                            provider.modalUtilsStatus == DataUiStatus.loading &&
                            provider.modalProjects == null,
                        label: 'Project',
                        icon: Icons.folder_outlined,
                        defaultValue: 'Select Project',
                        values: provider.modalProjects
                            ?.map((e) => '${e.name} (${e.code})')
                            .toList(),
                        selectedValue: provider.modalSelectedProject != null
                            ? '${provider.modalSelectedProject!.name} (${provider.modalSelectedProject!.code})'
                            : null,
                        validator: (v) =>
                            v == null ? 'This field is required' : null,
                        onChanged: (value) {
                          if (value == null) {
                            provider.modalSelectProject(null);
                            return;
                          }
                          final code = value
                              .split('(')
                              .last
                              .replaceAll(')', '')
                              .trim();
                          provider.modalSelectProject(code);
                        },
                      ),
                      const SizedBox(height: 12),
                      SearchableDropdown(
                        isDense: false,
                        enabled: provider.modalProjectCode != null,
                        isRequired: true,
                        isLoading:
                            provider.modalUtilsStatus == DataUiStatus.loading &&
                            provider.modalBoqHeaders == null,
                        label: 'BOQ Header',
                        icon: Icons.work_outline_rounded,
                        defaultValue: 'Select BOQ Header',
                        values: provider.modalBoqHeaders
                            ?.map((e) => '[${e.code}] ${e.title}')
                            .toList(),
                        selectedValue: provider.modalSelectedBoqHeader != null
                            ? '[${provider.modalSelectedBoqHeader!.code}] ${provider.modalSelectedBoqHeader!.title}'
                            : null,
                        validator: (v) =>
                            v == null ? 'This field is required' : null,
                        onChanged: (value) {
                          if (value == null) {
                            provider.modalSelectBoqHeader(null);
                            return;
                          }
                          final pk =
                              (provider.modalBoqHeaders
                                          ?.where(
                                            (h) =>
                                                '[${h.code}] ${h.title}' ==
                                                value,
                                          )
                                          .firstOrNull ??
                                      provider.modalBoqHeaders?.firstOrNull)
                                  ?.pk;
                          provider.modalSelectBoqHeader(pk);
                        },
                      ),
                      const SizedBox(height: 12),
                      SearchableDropdown(
                        isDense: false,
                        enabled: provider.modalBoqHeaderPk != null,
                        isRequired: true,
                        isLoading:
                            provider.modalUtilsStatus == DataUiStatus.loading &&
                            provider.modalBoqItems == null,
                        label: 'BOQ Item',
                        icon: Icons.list_alt_outlined,
                        defaultValue: 'Select BOQ Item',
                        values: provider.modalBoqItems
                            ?.map((e) => e.code)
                            .toList(),
                        selectedValue: provider.modalSelectedBoqItem?.code,
                        validator: (v) =>
                            v == null ? 'This field is required' : null,
                        onChanged: (value) {
                          if (value == null) {
                            provider.modalSelectBoqItem(null);
                            return;
                          }
                          final pk =
                              (provider.modalBoqItems
                                          ?.where((i) => i.code == value)
                                          .firstOrNull ??
                                      provider.modalBoqItems?.firstOrNull)
                                  ?.pk;
                          provider.modalSelectBoqItem(pk);
                        },
                      ),
                      const SizedBox(height: 12),
                      SearchableDropdown(
                        isDense: false,
                        enabled: provider.modalBoqItemPk != null,
                        isRequired: true,
                        isLoading:
                            provider.modalUtilsStatus == DataUiStatus.loading &&
                            (provider.modalBudgetHeaders == null ||
                                provider.modalBudgetHeaders!.isEmpty),
                        label: 'Budget Header',
                        icon: Icons.account_balance_wallet_outlined,
                        defaultValue: 'Select Budget Header',
                        values: provider.modalBudgetHeaders
                            ?.map((e) => e.title)
                            .toList(),
                        selectedValue:
                            provider.modalSelectedBudgetHeader?.title,
                        validator: (v) =>
                            v == null ? 'This field is required' : null,
                        onChanged: (value) {
                          if (value == null) {
                            provider.modalSelectBudgetHeader(null);
                            return;
                          }
                          final pk =
                              (provider.modalBudgetHeaders
                                          ?.where((h) => h.title == value)
                                          .firstOrNull ??
                                      provider.modalBudgetHeaders?.firstOrNull)
                                  ?.pk;
                          provider.modalSelectBudgetHeader(pk);
                        },
                      ),
                      const SizedBox(height: 12),
                      SearchableDropdown(
                        isDense: false,
                        isRequired: true,
                        enabled: provider.modalBudgetHeaderPk != null,
                        isLoading:
                            provider.modalUtilsStatus == DataUiStatus.loading &&
                            provider.modalVersions == null,
                        label: 'Version',
                        icon: Icons.layers_outlined,
                        defaultValue: 'Select Version',
                        values: provider.modalVersions
                            ?.map((e) => 'Version ${e.versionNo}')
                            .toList(),
                        selectedValue: provider.modalSelectedVersion != null
                            ? 'Version ${provider.modalSelectedVersion!.versionNo}'
                            : null,
                        validator: (v) =>
                            v == null ? 'This field is required' : null,
                        onChanged: (value) {
                          if (value == null) {
                            provider.modalSelectVersion(null);
                            return;
                          }
                          final pk =
                              (provider.modalVersions
                                          ?.where(
                                            (v) =>
                                                'Version ${v.versionNo}' ==
                                                value,
                                          )
                                          .firstOrNull ??
                                      provider.modalVersions?.firstOrNull)
                                  ?.pk;
                          provider.modalSelectVersion(pk);
                        },
                      ),
                      const SizedBox(height: 20),
                    ],

                    // ── ITEM DETAILS ──────────────────────────────────────────
                    const _SectionLabel(label: 'ITEM DETAILS'),
                    const SizedBox(height: 12),

                    if (_isView && widget.existingItem != null) ...[
                      ReadOnlyField(
                        label: 'Item Category',
                        value: widget.existingItem!.boqItemCategory.name,
                      ),
                      const SizedBox(height: 12),
                      ReadOnlyField(
                        label: 'Item Sub-Category',
                        value: widget.existingItem!.boqItemSubCategory.name,
                      ),
                      const SizedBox(height: 12),
                      ReadOnlyField(
                        label: 'Item',
                        value:
                            '${widget.existingItem!.boqItem.name} (${widget.existingItem!.boqItem.sku})',
                      ),
                      const SizedBox(height: 12),
                      ReadOnlyField(
                        label: 'BOQ Item Type',
                        value: _formatItemType(
                          widget.existingItem!.boqItemType,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ReadOnlyField(
                        label: 'Planned Quantity',
                        value: numberFormat.format(
                          widget.existingItem!.plannedQuantity,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ReadOnlyField(
                        label: 'Planned Rate',
                        value: numberFormat.format(
                          widget.existingItem!.plannedRate,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ReadOnlyField(
                        label: 'Planned Cost',
                        value: numberFormat.format(
                          widget.existingItem!.plannedCost,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ReadOnlyField(
                        label: 'Consumption',
                        value: numberFormat.format(
                          widget.existingItem!.consumption,
                        ),
                      ),
                    ] else ...[
                      // Item Category
                      SearchableDropdown(
                        isDense: false,
                        enabled: !_isView,
                        isRequired: true,
                        isLoading:
                            provider.modalUtilsStatus == DataUiStatus.loading &&
                            provider.modalItemCategories == null,
                        label: 'Item Category',
                        icon: Icons.category_outlined,
                        defaultValue: 'Select Item Category',
                        values: provider.modalItemCategories
                            ?.map((e) => '${e.name} (${e.code})')
                            .toList(),
                        selectedValue:
                            provider.modalSelectedItemCategory != null
                            ? '${provider.modalSelectedItemCategory!.name} (${provider.modalSelectedItemCategory!.code})'
                            : null,
                        validator: (v) =>
                            v == null ? 'This field is required' : null,
                        onChanged: (value) {
                          if (value == null) {
                            provider.modalSelectItemCategory(null);
                            return;
                          }
                          final id =
                              (provider.modalItemCategories
                                          ?.where(
                                            (c) =>
                                                '${c.name} (${c.code})' ==
                                                value,
                                          )
                                          .firstOrNull ??
                                      provider.modalItemCategories?.firstOrNull)
                                  ?.uuid;
                          provider.modalSelectItemCategory(id);
                        },
                      ),
                      const SizedBox(height: 12),
                      SearchableDropdown(
                        isDense: false,
                        enabled: provider.modalItemCategoryId != null,
                        isRequired: true,
                        isLoading:
                            provider.modalUtilsStatus == DataUiStatus.loading &&
                            provider.modalItemSubCategories == null,
                        label: 'Item Sub-Category',
                        icon: Icons.subdirectory_arrow_right_rounded,
                        defaultValue: 'Select Sub-Category',
                        values: provider.modalItemSubCategories
                            ?.map((e) => e.name)
                            .toList(),
                        selectedValue:
                            provider.modalSelectedItemSubCategory?.name,
                        validator: (v) =>
                            v == null ? 'This field is required' : null,
                        onChanged: (value) {
                          if (value == null) {
                            provider.modalSelectItemSubCategory(null);
                            return;
                          }
                          final id =
                              (provider.modalItemSubCategories
                                          ?.where((c) => c.name == value)
                                          .firstOrNull ??
                                      provider
                                          .modalItemSubCategories
                                          ?.firstOrNull)
                                  ?.uuid;
                          provider.modalSelectItemSubCategory(id);
                        },
                      ),
                      const SizedBox(height: 12),
                      SearchableDropdown(
                        isDense: false,
                        enabled: provider.modalItemSubCategoryId != null,
                        isRequired: true,
                        isLoading:
                            provider.modalUtilsStatus == DataUiStatus.loading &&
                            provider.modalBoqItemsList == null,
                        label: 'Item',
                        icon: Icons.inventory_2_outlined,
                        defaultValue: 'Select Item',
                        values: provider.modalBoqItemsList
                            ?.map((e) => '${e.name} (${e.sku})')
                            .toList(),
                        selectedValue:
                            provider.modalSelectedBoqItemDetail != null
                            ? '${provider.modalSelectedBoqItemDetail!.name} (${provider.modalSelectedBoqItemDetail!.sku})'
                            : null,
                        validator: (v) =>
                            v == null ? 'This field is required' : null,
                        onChanged: (value) {
                          if (value == null) {
                            provider.modalSelectItem(null);
                            return;
                          }
                          final id =
                              (provider.modalBoqItemsList
                                          ?.where(
                                            (i) =>
                                                '${i.name} (${i.sku})' == value,
                                          )
                                          .firstOrNull ??
                                      provider.modalBoqItemsList?.firstOrNull)
                                  ?.uuid;
                          provider.modalSelectItem(id);
                        },
                      ),
                      const SizedBox(height: 12),
                      // BOQ Item Type
                      SearchableDropdown(
                        isDense: false,
                        enabled: !_isView,
                        isRequired: true,
                        isLoading:
                            provider.modalUtilsStatus == DataUiStatus.loading &&
                            provider.modalItemTypes == null,
                        label: 'BOQ Item Type',
                        icon: Icons.label_outline_rounded,
                        defaultValue: 'Select BOQ Item Type',
                        values: provider.modalItemTypes
                            ?.map((e) => e.name)
                            .toList(),
                        selectedValue: _selectedItemTypeKey != null
                            ? (provider.modalItemTypes
                                          ?.where(
                                            (t) =>
                                                t.key == _selectedItemTypeKey,
                                          )
                                          .firstOrNull ??
                                      provider.modalItemTypes?.firstOrNull)
                                  ?.name
                            : null,
                        validator: (v) =>
                            v == null ? 'This field is required' : null,
                        onChanged: (value) {
                          if (value == null) {
                            setState(() => _selectedItemTypeKey = null);
                            return;
                          }
                          final key =
                              (provider.modalItemTypes
                                          ?.where((t) => t.name == value)
                                          .firstOrNull ??
                                      provider.modalItemTypes?.firstOrNull)
                                  ?.key;
                          setState(() => _selectedItemTypeKey = key);
                        },
                      ),
                      const SizedBox(height: 12),
                      // Unit
                      SearchableDropdown(
                        isDense: false,
                        enabled: !_isView,
                        isRequired: true,
                        isLoading:
                            provider.editingDetailStatus ==
                                DataUiStatus.loading &&
                            _isEdit,
                        label: 'Unit',
                        icon: Icons.straighten_outlined,
                        defaultValue: 'Select Unit',
                        values: provider.modalUnits
                            ?.map((e) => '${e.name} (${e.symbol})')
                            .toList(),
                        selectedValue: _selectedUnitId != null
                            ? provider.modalUnits
                                  ?.where((u) => u.uuid == _selectedUnitId)
                                  .map((u) => '${u.name} (${u.symbol})')
                                  .firstOrNull
                            : (_isEdit && provider.editingDetail != null)
                            ? '${provider.editingDetail!.unit.name} (${provider.editingDetail!.unit.symbol})'
                            : null,
                        validator: (v) {
                          if (v == null &&
                              _selectedUnitId == null &&
                              !(_isEdit && provider.editingDetail != null)) {
                            return 'This field is required';
                          }
                          return null;
                        },
                        onChanged: (value) {
                          if (value == null) {
                            setState(() => _selectedUnitId = null);
                            return;
                          }
                          final id =
                              (provider.modalUnits
                                          ?.where(
                                            (u) =>
                                                '${u.name} (${u.symbol})' ==
                                                value,
                                          )
                                          .firstOrNull ??
                                      provider.modalUnits?.firstOrNull)
                                  ?.uuid;
                          setState(() => _selectedUnitId = id);
                        },
                      ),

                      const SizedBox(height: 12),
                      // Planned Quantity
                      CustomTextFormField(
                        autoValidateMode: AutovalidateMode.onUserInteraction,
                        controller: _plannedQtyController,
                        label: 'Planned Quantity',
                        hint: 'e.g. 10',
                        isRequired: true,
                        textInputType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [
                          InputFormatting.toDecimalPlaces(decimalPlaces: 3),
                        ],
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'This field is required'
                            : null,
                        maxLines: 1,
                        onChanged: (_) => _recalcCost(),
                      ),
                      const SizedBox(height: 12),

                      CustomTextFormField(
                        autoValidateMode: AutovalidateMode.onUserInteraction,
                        controller: _plannedRateController,
                        label: 'Planned Rate',
                        hint: 'e.g. 8.00',
                        isRequired: true,
                        textInputType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [
                          InputFormatting.toDecimalPlaces(decimalPlaces: 3),
                        ],
                        validator: (v) =>
                            (v == null || v.trim().isEmpty) ? 'Required' : null,
                        maxLines: 1,
                        onChanged: (_) => _recalcCost(),
                      ),

                      const SizedBox(height: 12),

                      ReadOnlyField(
                        label: 'Planned Cost',
                        value: numberFormat.format(_plannedCost),
                      ),

                      const SizedBox(height: 16),
                      if (!_isView) ...[
                        InfoCard(
                          info: _isCreate
                              ? 'Budget context (header and version) cannot be changed after creation.'
                              : 'Budget header and version cannot be changed.',
                        ),
                        const SizedBox(height: 12),
                        ElevatedButton.icon(
                          onPressed: _canSubmit ? _submit : null,
                          icon: const Icon(Icons.save_outlined),
                          label: Text(_isCreate ? 'Add Item' : 'Save Changes'),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatItemType(String key) {
    return key
        .split('_')
        .map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}')
        .join(' ');
  }
}

class _SectionLabel extends StatelessWidget {
  final String label;

  const _SectionLabel({required this.label});

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
        letterSpacing: 1.2,
        color: Theme.of(context).textTheme.bodySmall?.color?.withAlpha(150),
      ),
    );
  }
}
