import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:nexora/modals/audit_history_by_id_modal.dart';
import 'package:nexora/modals/audit_history_modal.dart';
import 'package:nexora/providers/projectManagementProviders/boq_header_line_items_provider.dart';
import 'package:nexora/screens/app_shell.dart';
import 'package:nexora/screens/projectManagement/boq_management_screen.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/widgets/dialogs/confirmation_dialogs.dart';
import 'package:nexora/widgets/filters/searchable_dropdown.dart';
import 'package:nexora/widgets/general/chips.dart';
import 'package:nexora/widgets/general/custom_sliver_app_bar.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:nexora/widgets/general/modal_header_sliver_app_bar.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:nexora/widgets/general/infinite_scroll.dart';
import 'package:nexora/widgets/general/text_item_display_widgets.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../models/permission_models.dart';
import '../../models/projectManagement/boq/boq_items_models.dart';
import '../../models/projectManagement/boq/boq_management_and_items_models.dart';
import '../../routes/app_routes.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/color_utils.dart';
import '../../utils/common_primitives.dart';
import '../../utils/input_formatting.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/info_cards.dart';
import '../../widgets/cards/outlined_cards.dart';
import '../../widgets/forms/read_only_field.dart';
import '../../widgets/loaders/skeleton/filters_list_skeleton_loader.dart';
import 'budget_items_from_header_screen.dart';
import '../../utils/date_formats.dart';
import '../../widgets/general/details_selection_area.dart';

class BoqHeaderLineItemsScreen extends StatefulWidget {
  const BoqHeaderLineItemsScreen({super.key});

  @override
  State<BoqHeaderLineItemsScreen> createState() =>
      _BoqHeaderLineItemsScreenState();
}

class _BoqHeaderLineItemsScreenState extends State<BoqHeaderLineItemsScreen>
    with SingleTickerProviderStateMixin {
  bool _isCompanyItemsPage = false;
  String? _companyId;
  int? _boqHeaderId;

  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final args =
          ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
      if (args != null) {
        _companyId = args['companyId'] as String?;
        _boqHeaderId = args['boqHeaderId'] as int;
      }

      if (_boqHeaderId == null) {
        _isCompanyItemsPage = true;
      } else {
        _isCompanyItemsPage = false;
      }

      if (!mounted) return;
      // context.read<BoqHeaderLineItemsProvider>().resetAllDataAndState();
      context.read<BoqHeaderLineItemsProvider>().initialize(
        isCompanyItemsPage: _isCompanyItemsPage,
        boqHeaderId: _boqHeaderId,
        companyId: _companyId,
        context: context,
      );
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchDebounce?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    final provider = context.read<BoqHeaderLineItemsProvider>();
    await provider.initialize(
      isCompanyItemsPage: _isCompanyItemsPage,
      boqHeaderId: provider.selectedBoqHeaderId,
      companyId: provider.selectedCompanyId,
      context: context,
    );
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<BoqHeaderLineItemsProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<BoqHeaderLineItemsProvider>().clearSearch();
  }

  void _openModelHistoryModal(BuildContext context) {
    showAppSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => const AuditHistoryModal(
        baseEndpoint: ApiEndpoints.boqLineModelHistory,
        fallbackModelName: 'BOQ Line Item',
      ),
    );
  }

  void _openHistoryByIdModal(BuildContext context, {required String id}) {
    showAppSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<BoqHeaderLineItemsProvider>(
        builder: (context, provider, child) {
          return AuditHistoryByIdModal(
            fetchAuditHistory: () => provider.fetchHistoryById(id: id),
            title: 'BOQ Item History',
            moduleHeaderWidget: _boqLineItemHistoryHeader(
              provider.historyById?.moduleData,
            ),
            data: provider.historyById,
            status: provider.historyByIdStatus,
            error: provider.historyByIdError,
          );
        },
      ),
    );
  }

  Widget _boqLineItemHistoryHeader(BoqLineItemHistoryByIdData? response) {
    return Column(
      spacing: 2,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 16,
          runSpacing: 4,
          children: [
            TitleValueText(
              title: 'Header:',
              value: response?.boqHeaderTitle ?? 'N/A',
            ),

            GenericChip(
              label: 'Version ${response?.boqHeaderVersion ?? 'N/A'}',
              color: Colors.blue,
            ),
          ],
        ),

        if (response?.description != null)
          Text(
            response?.description ?? 'N/A',
            style: Theme.of(context).textTheme.bodySmall,
          ),
      ],
    );
  }

  Future<void> _openHeaderEditModal(BuildContext context) async {
    final provider = context.read<BoqHeaderLineItemsProvider>();
    final detail = provider.headerDetail;
    if (detail == null) return;

    final existingItem = BoqHeaderListItem(
      id: detail.id,
      code: detail.code,
      title: detail.title,
      version: detail.version,
      status: detail.status,
      statusDisplay: detail.statusDisplay,
      projectName: detail.project?.projectName ?? '',
      projectCode: detail.project?.projectCode ?? '',
      projectWorkName: detail.projectWork?.projectWorkName ?? '',
      projectWorkId: detail.projectWork?.projectWorkId ?? '',
      createdAt: detail.createdAt,
      updatedAt: detail.updatedAt,
    );

    final result = await showAppSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => BoqFormModal(
        mode: BoqFormMode.edit,
        // companies: const [],
        existingItem: existingItem,
        selectedCompanyId: _companyId ?? provider.selectedCompanyId!,
        statuses: provider.headerStatuses,
        // initialProjects: const [],
        fetchProjectsForCompany: (_) async => const [],
        fetchProjectWorksForProject: (_, __) async => const [],
        previewCode: ({required Map<String, dynamic> data}) async => null,
      ),
    );

    if (result == null || !context.mounted) return;
    await provider.updateBoqHeader(data: result);
  }

  Future<void> _openLineItemFormModal(
    BuildContext context, {
    _LineItemFormMode mode = _LineItemFormMode.create,
    BoqLineItemListItem? existing,
  }) async {
    final provider = context.read<BoqHeaderLineItemsProvider>();

    final result = await showAppSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => _BoqLineItemFormModal(
        mode: mode,
        boqHeaderId: provider.selectedBoqHeaderId,
        existingItem: existing,
        fetchDetail:
            (mode == _LineItemFormMode.view ||
                    mode == _LineItemFormMode.edit) &&
                existing != null
            ? () => provider.fetchLineItemById(existing.id)
            : null,
      ),
    );

    if (result == null || !context.mounted) return;

    if (mode == _LineItemFormMode.create) {
      await provider.createLineItem(data: result);
    } else if (mode == _LineItemFormMode.edit && existing != null) {
      await provider.updateLineItem(id: existing.id, data: result);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Rebuild only for what is shown here, not for every change in the provider.
    context.select<BoqHeaderLineItemsProvider, Object?>(
      (p) => (
        p.selectedBoqHeaderId,
        p.selectedCompanyId,
        p.headerDetail,
        p.headerStatuses,
        p.list.shown,
        p.hasCreatePermission,
        p.hasAuditViewModelPermission,
        p.selectedCompany,
        p.activeFilterCount,
        p.companies,
        p.projects,
        p.boqHeaders,
        p.workBreakdowns,
        p.selectedProjectCode,
        p.selectedWorkBreakdownId,
        p.utilsStatus,
        p.utilsError,
        p.selectedProject,
        p.selectedBoqHeader,
        p.selectedWorkBreakdown,
        p.hasViewPermission,
        p.listError,
        p.hasBudgetLineViewPermission,
        p.hasBudgetHeaderCreatePermission,
        p.hasEditPermission,
        p.hasDeletePermission,
        p.hasAuditViewPermission,
      ),
    );
    final provider = context.read<BoqHeaderLineItemsProvider>();
    final displayedItems = provider.items;

    final fab = provider.listStatus == DataUiStatus.loading
        ? null
        : displayedItems.isNotEmpty &&
              provider.listStatus == DataUiStatus.loaded
        ? provider.hasCreatePermission || provider.hasAuditViewModelPermission
              ? ExpandableFab(
                  children: [
                    if (provider.hasAuditViewModelPermission)
                      ActionButton(
                        onPressed: () => _openModelHistoryModal(context),
                        icon: Icons.history_rounded,
                        color: AppTheme.secondaryColor,
                        tooltip: 'View Items History',
                      ),
                    if (provider.hasCreatePermission)
                      ActionButton(
                        onPressed: () => _openLineItemFormModal(context),
                        icon: Icons.add_rounded,
                        color: AppTheme.primaryColor,
                        tooltip: 'Create BOQ Item',
                      ),
                  ],
                )
              : null
        : provider.hasCreatePermission
        ? FloatingActionButton(
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            onPressed: () => _openLineItemFormModal(context),
            tooltip: 'Create BOQ Item',
            child: const Icon(Icons.add_rounded),
          )
        : null;

    if (_isCompanyItemsPage) {
      return AppShell(
        currentRoute: AppRoutes.boqItems,
        endDrawer: _buildCompanyItemsFilters(),
        floatingActionButton: fab,
        child: _buildScrollContent(provider, displayedItems),
      );
    } else {
      return Scaffold(
        floatingActionButton: fab,
        body: _buildScrollContent(provider, displayedItems),
      );
    }
  }

  Widget _buildScrollContent(
    BoqHeaderLineItemsProvider provider,
    List<BoqLineItemListItem> displayedItems,
  ) {
    return RefreshIndicator(
      onRefresh: _refresh,
      child: InfiniteScroll(
        list: provider.list,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            CustomSliverAppBar(
              floating: true,
              pinned: true,
              leading: !_isCompanyItemsPage
                  ? IconButton(
                      tooltip: 'Back',
                      icon: const Icon(Icons.arrow_back_ios_new_rounded),
                      onPressed: () =>
                          AppRoutes.navigatorKey.currentState?.pop(),
                    )
                  : null,
              title: 'BOQ Items',
              subtitle: !_isCompanyItemsPage
                  ? provider.headerDetail?.code != null
                        ? "Header: ${provider.headerDetail?.code}"
                        : null
                  : provider.selectedCompany?.companyName,
              appBarBottomWidget: PreferredSize(
                preferredSize: const Size.fromHeight(kToolbarHeight + 6),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 6,
                  ),
                  child: CustomTextFormField(
                    controller: _searchController,
                    hint: 'Search items...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffix: _searchController.text.isNotEmpty
                        ? IconButton(
                            tooltip: 'Clear',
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
                if (!_isCompanyItemsPage) ...[
                  IconButton(
                    tooltip: 'View Header Details',
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (context) {
                          return HeaderDetailsDialog(
                            onOpenEditModal: () =>
                                _openHeaderEditModal(context),
                          );
                          // return _buildHeaderDetailsDialog(provider);
                        },
                      );
                    },
                    icon: const Icon(Icons.info_outline_rounded),
                  ),
                ],

                if (_isCompanyItemsPage) ...[
                  Builder(
                    builder: (context) => IconButton(
                      tooltip: 'Filters',
                      onPressed: () => Scaffold.of(context).openEndDrawer(),
                      icon: Badge(
                        isLabelVisible: provider.activeFilterCount > 0,
                        label: Text('${provider.activeFilterCount}'),
                        child: const Icon(Icons.filter_alt_rounded),
                      ),
                    ),
                  ),
                ],
              ],
            ),

            ..._buildItemsSlivers(provider, displayedItems),
          ],
        ),
      ),
    );
  }

  Widget _buildCompanyItemsFilters() {
    final provider = context.read<BoqHeaderLineItemsProvider>();

    return LayoutBuilder(
      builder: (context, constraints) {
        final filterWidth = constraints.maxWidth > 600
            ? 300.0
            : constraints.maxWidth;

        final companyValues =
            provider.companies
                .map((e) => e.companyName)
                .where((e) => e.isNotEmpty)
                .toList()
              ..sort();
        final projectValues = provider.projects
            .map((e) => '${e.name} (${e.code})')
            .where((e) => e.isNotEmpty)
            .toList();
        final boqHeaderValues = provider.boqHeaders
            .map((e) => '${e.title} (${e.code})')
            .where((e) => e.isNotEmpty)
            .toList();
        final workBreakdownValues = provider.workBreakdowns
            .map((e) => '${e.name} (${e.code})')
            .where((e) => e.isNotEmpty)
            .toList();

        final hasActiveFilters =
            provider.selectedProjectCode != null ||
            provider.selectedBoqHeaderId != null ||
            provider.selectedWorkBreakdownId != null;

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

              if (provider.utilsStatus == DataUiStatus.loading) ...[
                const FiltersListSkeletonLoader(itemCount: 4),
              ] else if (provider.utilsStatus == DataUiStatus.error) ...[
                OutlinedErrorCard(
                  title: 'Filter Data Error',
                  message: provider.utilsError ?? 'Failed to load filter data',
                  isExpanded: true,
                ),
              ] else if (provider.utilsStatus == DataUiStatus.loaded) ...[
                SearchableDropdown(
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
                    final matches = provider.companies
                        .where((c) => c.companyName == value)
                        .toList();
                    provider.selectCompany(
                      matches.isEmpty ? null : matches.first.id,
                    );
                  },
                ),

                if (provider.selectedCompanyId != null) ...[
                  const SizedBox(height: 12),

                  SearchableDropdown(
                    isDense: false,
                    label: 'Project',
                    icon: Icons.folder_outlined,
                    width: filterWidth,
                    defaultValue: 'All Projects',
                    selectedValue: provider.selectedProjectCode != null
                        ? '${provider.selectedProject!.name} (${provider.selectedProject!.code})'
                        : null,
                    values: projectValues,
                    onChanged: (value) {
                      if (value == null) {
                        provider.selectProject(null);
                        return;
                      }
                      final matches = provider.projects
                          .where((p) => '${p.name} (${p.code})' == value)
                          .toList();
                      provider.selectProject(
                        matches.isEmpty ? null : matches.first.code,
                      );
                    },
                  ),

                  if (provider.selectedProjectCode != null) ...[
                    const SizedBox(height: 12),

                    SearchableDropdown(
                      isDense: false,
                      label: 'BOQ Header',
                      icon: Icons.work_outline_rounded,
                      width: filterWidth,
                      defaultValue: 'All BOQ Headers',
                      selectedValue: provider.selectedBoqHeader != null
                          ? '${provider.selectedBoqHeader!.title} (${provider.selectedBoqHeader!.code})'
                          : null,
                      values: boqHeaderValues,
                      onChanged: (value) {
                        if (value == null) {
                          provider.selectBoqHeader(null);
                          return;
                        }
                        final matches = provider.boqHeaders
                            .where((bh) => '${bh.title} (${bh.code})' == value)
                            .toList();
                        provider.selectBoqHeader(
                          matches.isEmpty ? null : matches.first.pk,
                        );
                      },
                    ),
                  ],

                  const SizedBox(height: 12),

                  SearchableDropdown(
                    isDense: false,
                    label: 'Work Breakdown',
                    icon: Icons.flag_outlined,
                    width: filterWidth,
                    defaultValue: 'All Work Breakdowns',
                    selectedValue: provider.selectedWorkBreakdown != null
                        ? '${provider.selectedWorkBreakdown!.name} (${provider.selectedWorkBreakdown!.code})'
                        : null,
                    values: workBreakdownValues,
                    onChanged: (value) {
                      if (value == null) {
                        provider.selectWorkBreakdown(null);
                        return;
                      }
                      final matches = provider.workBreakdowns
                          .where((wb) => '${wb.name} (${wb.code})' == value)
                          .toList(growable: false);
                      provider.selectWorkBreakdown(
                        matches.isEmpty ? null : matches.first.pk,
                      );
                    },
                  ),
                ],
              ],

              const Divider(height: 40),

              if (hasActiveFilters) ...[
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: ElevatedButton(
                    onPressed: () => provider.clearFilters(),
                    child: const Text('Clear Filters'),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Future<void> _openBudgetCreateFormModal(
    BuildContext context,
    BoqLineItemListItem item,
  ) async {
    final provider = context.read<BoqHeaderLineItemsProvider>();

    final result = await showAppSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => _CreateBudgetHeaderModal(boqItem: item),
    );

    if (result == null || !context.mounted) return;

    await provider
        .createBudgetHeader(
          boqItemId: result['boq_item_id'],
          title: result['title'],
        )
        .then((budgetHeaderId) {
          if (!context.mounted || budgetHeaderId == null) return;
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => DetailsSelectionArea(child: BudgetItemsFromHeaderScreen(
                budgetHeaderPk: budgetHeaderId,
                companyId: _companyId ?? provider.selectedCompanyId!,
              )),
            ),
          ).then((_) {
            if (context.mounted) {
              return context
                  .read<BoqHeaderLineItemsProvider>()
                  .fetchLineItemById(item.id);
            }
          });
        });
  }

  List<Widget> _buildItemsSlivers(
    BoqHeaderLineItemsProvider provider,
    List<BoqLineItemListItem> items,
  ) {
    if (!provider.hasViewPermission &&
        provider.listStatus != DataUiStatus.loading &&
        provider.listStatus != DataUiStatus.initial) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: NoPermissionDialog(
            requiredPermission: PermissionCheckRequest(
              PermissionFeature.boqItems,
              PermissionAction.view,
            ),
          ),
        ),
      ];
    }

    if (provider.listStatus == DataUiStatus.loading ||
        provider.listStatus == DataUiStatus.initial) {
      return [
        const SliverFillRemaining(
          child: GenericSkeletonLoader(itemCount: 6, itemHeight: 80),
        ),
      ];
    }

    if (provider.listStatus == DataUiStatus.error) {
      return [
        SliverFillRemaining(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(provider.listError ?? 'Failed to load BOQ items'),
            ),
          ),
        ),
      ];
    }

    if (items.isEmpty) {
      final isFiltered =
          _searchController.text.isNotEmpty ||
          provider.selectedProjectCode != null ||
          (provider.selectedBoqHeaderId != null && _isCompanyItemsPage) ||
          provider.selectedWorkBreakdownId != null;
      return [
        SliverFillRemaining(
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
                        : Icons.list_alt_outlined,
                    size: 60,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    isFiltered ? 'No Results Found' : 'No BOQ Items Found',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  if (_isCompanyItemsPage) ...[
                    Text(
                      isFiltered
                          ? 'Try adjusting your search.'
                          : provider.selectedCompany == null
                          ? 'Please select a company first'
                          : 'No items exist for this company.',
                      style: Theme.of(context).textTheme.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                  ] else ...[
                    Text(
                      isFiltered
                          ? 'Try adjusting your search.'
                          : 'No items added to this BOQ header yet.',
                      style: Theme.of(context).textTheme.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                  ],

                  if (!isFiltered &&
                      provider.hasCreatePermission &&
                      (!_isCompanyItemsPage ||
                          provider.selectedCompanyId != null)) ...[
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: () => _openLineItemFormModal(context),
                      icon: const Icon(Icons.add),
                      label: const Text('Create BOQ Item'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ];
    }

    return [
      SliverMainAxisGroup(
        slivers: [
          SliverPadding(
            padding: const EdgeInsetsGeometry.only(bottom: 0),
            sliver: SliverList.builder(
              itemCount: items.length,
              itemBuilder: (context, index) {
                final item = items[index];
                return BoqLineItemTile(
                  item: item,
                  onViewBudgetItems:
                      provider.hasBudgetLineViewPermission &&
                          item.boqBudgetingHeaderPk != null
                      ? () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => DetailsSelectionArea(child: BudgetItemsFromHeaderScreen(
                              budgetHeaderPk: item.boqBudgetingHeaderPk!,
                              companyId:
                                  _companyId ?? provider.selectedCompanyId!,
                            )),
                          ),
                        )
                      : null,
                  onCreateBudget: provider.hasBudgetHeaderCreatePermission
                      ? () => _openBudgetCreateFormModal(context, item)
                      : null,
                  onView: provider.hasViewPermission
                      ? () => _openLineItemFormModal(
                          context,
                          mode: _LineItemFormMode.view,
                          existing: item,
                        )
                      : null,
                  onEdit: provider.hasEditPermission
                      ? () => _openLineItemFormModal(
                          context,
                          mode: _LineItemFormMode.edit,
                          existing: item,
                        )
                      : null,
                  onDelete: provider.hasDeletePermission
                      ? () => showAppDialog(
                          context: context,
                          builder: (context) => DeleteDialog(
                            title: 'Delete BOQ Item',
                            subtitle:
                                'Are you sure you want to delete this BOQ item?',
                            content: Text(
                              '${item.workBreakdownName} (${item.workBreakdownCode})',
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(fontWeight: FontWeight.bold),
                            ),
                            isIrreversible: true,
                            onDelete: () {
                              context
                                  .read<BoqHeaderLineItemsProvider>()
                                  .deleteLineItem(item.id);
                              if (!context.mounted) return;
                              Navigator.pop(context);
                            },
                          ),
                        )
                      : null,
                  onAuditHistory: provider.hasAuditViewPermission
                      ? () => _openHistoryByIdModal(
                          context,
                          id: item.id.toString(),
                        )
                      : null,
                );
              },
            ),
          ),
          PagedListFooter(list: provider.list),
        ],
      ),
    ];
  }
}

class _CreateBudgetHeaderModal extends StatefulWidget {
  final BoqLineItemListItem boqItem;

  const _CreateBudgetHeaderModal({required this.boqItem});

  @override
  State<_CreateBudgetHeaderModal> createState() =>
      _CreateBudgetHeaderModalState();
}

class _CreateBudgetHeaderModalState extends State<_CreateBudgetHeaderModal> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _titleController = TextEditingController();

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Form(
          key: _formKey,
          child: CustomScrollView(
            slivers: [
              ModalHeaderSliverAppBar(
                icon: Icons.add_circle_outline,
                title: 'Create Budget Header',
                onClose: () => Navigator.pop(context),
              ),

              SliverPadding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                sliver: SliverList.list(
                  children: [
                    Text(
                      'Boq Item',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),

                    const SizedBox(height: 8),

                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: ShapeDecoration(
                        color: Colors.blueGrey.withAlpha(30),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          GenericChip(
                            label: widget.boqItem.code,
                            color: AppTheme
                                .secondaryColor
                                .toMaterialColor
                                .shade700,
                          ),

                          Text(widget.boqItem.itemName),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

                    CustomTextFormField(
                      controller: _titleController,
                      isRequired: true,
                      label: 'Title',
                      hint: 'e.g: Phase 1 Budget',
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) {
                          return 'Title is required';
                        }
                        return null;
                      },
                      maxLines: 1,
                    ),

                    const SizedBox(height: 16),
                    const InfoCard(
                      info:
                          'The budgeting header code is auto-generated by the system.',
                    ),

                    const SizedBox(height: 12),
                  ],
                ),
              ),

              SliverFillRemaining(
                hasScrollBody: false,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ElevatedButton.icon(
                      onPressed: () {
                        if (!_formKey.currentState!.validate()) return;
                        final payload = <String, dynamic>{
                          'boq_item_id': widget.boqItem.id.toString(),
                          'title': _titleController.text.trim(),
                        };
                        Navigator.pop(context, payload);
                      },
                      icon: const Icon(Icons.save_outlined),
                      label: const Text('Create Budget Header'),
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

class HeaderDetailsDialog extends StatelessWidget {
  final VoidCallback onOpenEditModal;
  const HeaderDetailsDialog({super.key, required this.onOpenEditModal});

  Color _boqStatusColor(String status) {
    return switch (status.toLowerCase()) {
      'approved' => Colors.green,
      'pending' => Colors.orange,
      'rejected' => AppTheme.dangerColor,
      'draft' => AppTheme.primaryColor,
      _ => Colors.blueGrey,
    };
  }

  @override
  Widget build(BuildContext context) {
    // Rebuild only for what is shown here, not for every change in the provider.
    context.select<BoqHeaderLineItemsProvider, Object?>(
      (p) => (
        p.hasHeaderViewPermission,
        p.headerStatus,
        p.headerDetail,
        p.headerError,
        p.hasHeaderEditPermission,
      ),
    );
    final provider = context.read<BoqHeaderLineItemsProvider>();

    if (!provider.hasHeaderViewPermission &&
        provider.headerStatus != DataUiStatus.loading) {
      return NoPermissionDialog(
        requiredPermission: PermissionCheckRequest(
          PermissionFeature.boqManagement,
          PermissionAction.view,
        ),
      );
    }

    final detail = provider.headerDetail;

    return Dialog(
      constraints: const BoxConstraints(minHeight: 300),
      child: AnimatedSize(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeIn,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            spacing: 6,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'BOQ Header Details',
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),

                  IconButton(
                    tooltip: 'Refresh',
                    onPressed: provider.fetchHeaderDetail,
                    icon: const Icon(Icons.refresh_rounded),
                  ),

                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),

              const SizedBox(height: 4),

              if (provider.headerStatus == DataUiStatus.loading ||
                  provider.headerStatus == DataUiStatus.initial) ...[
                const SizedBox(
                  height: 200,
                  child: Center(child: CircularProgressIndicator()),
                ),
              ] else if (provider.headerStatus == DataUiStatus.error) ...[
                SizedBox(
                  height: 200,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        provider.headerError ?? 'Failed to load BOQ header',
                      ),
                    ),
                  ),
                ),
              ] else if (detail != null) ...[
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    GenericChip(
                      label: detail.code,
                      color: AppTheme.secondaryColor.toMaterialColor.shade700,
                    ),
                    SolidColorChip(
                      label: detail.statusDisplay,
                      color: _boqStatusColor(detail.status),
                      labelStyle: Theme.of(context).textTheme.labelLarge
                          ?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                  ],
                ),

                TitleValueText(title: 'Title:', value: detail.title),

                TitleValueText(
                  title: 'Version:',
                  value: detail.version.toString(),
                ),

                const Divider(height: 16),

                if (detail.project != null) ...[
                  TitleValueText(
                    title: 'Project:',
                    value: detail.project!.projectName,
                  ),

                  TitleValueText(
                    title: 'Project Code:',
                    value: detail.project!.projectCode,
                  ),

                  TitleValueText(
                    title: 'Project Type:',
                    value: detail.project!.projectType,
                  ),

                  if (detail.project!.projectValue != null &&
                      detail.project!.projectValue != 'None') ...[
                    TitleValueText(
                      title: 'Project Value:',
                      value: detail.project!.projectValue!,
                    ),
                  ],
                ],

                if (detail.projectWork != null) ...[
                  const SizedBox(height: 4),

                  TitleValueText(
                    title: 'Project Work:',
                    value: detail.projectWork!.projectWorkName,
                  ),

                  TitleValueText(
                    title: 'Work Code:',
                    value: detail.projectWork!.projectWorkId,
                  ),

                  TitleValueText(
                    title: 'Work Status:',
                    value: detail.projectWork!.statusDisplay,
                  ),

                  if (detail.projectWork!.expectedDeliveryDate != null) ...[
                    TitleValueText(
                      title: 'Due Date:',
                      value: _date(
                        detail.projectWork!.expectedDeliveryDate!,
                        'dd MMM yyyy',
                        local: true,
                      ),
                    ),
                  ],
                ],

                const Divider(height: 16),

                TitleValueText(
                  title: 'Created:',
                  value: _date(
                    detail.createdAt,
                    'dd MMM yyyy, hh:mm a',
                    local: true,
                  ),
                ),

                TitleValueText(
                  title: 'Updated:',
                  value: _date(
                    detail.updatedAt,
                    'dd MMM yyyy, hh:mm a',
                    local: true,
                  ),
                ),

                if (provider.hasHeaderEditPermission) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.only(top: 16),
                    child: ElevatedButton.icon(
                      onPressed: () => onOpenEditModal,
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Edit BOQ Header'),
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Line Item List Tile ───────────────────────────────────────────────────────

class BoqLineItemTile extends StatelessWidget {
  final BoqLineItemListItem item;
  final VoidCallback? onViewBudgetItems;
  final VoidCallback? onCreateBudget;
  final VoidCallback? onView;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onAuditHistory;

  const BoqLineItemTile({
    super.key,
    required this.item,
    this.onViewBudgetItems,
    this.onCreateBudget,
    this.onView,
    this.onEdit,
    this.onDelete,
    this.onAuditHistory,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () {
        if (onViewBudgetItems != null) {
          onViewBudgetItems!();
        } else if (onCreateBudget != null) {
          onCreateBudget!();
        }
      },
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 10, 0, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 4,
                      children: [
                        GenericChip(
                          label: item.code,
                          color:
                              AppTheme.secondaryColor.toMaterialColor.shade700,
                        ),

                        Text(item.itemName),
                      ],
                    ),
                  ),
                  const SizedBox(width: 4),

                  if (onViewBudgetItems != null ||
                      onCreateBudget != null ||
                      onView != null ||
                      onEdit != null ||
                      onDelete != null ||
                      onAuditHistory != null) ...[
                    PopupMenuButton(
                      padding: EdgeInsets.zero,
                      itemBuilder: (context) {
                        final menuItems = <PopupMenuEntry<dynamic>>[];

                        if (onViewBudgetItems != null) {
                          menuItems.add(
                            PopupMenuItem(
                              onTap: () => WidgetsBinding.instance
                                  .addPostFrameCallback((_) {
                                    if (!context.mounted) return;
                                    onViewBudgetItems!();
                                  }),
                              child: const Text('Budget Items'),
                            ),
                          );
                        } else if (onCreateBudget != null) {
                          menuItems.add(
                            PopupMenuItem(
                              onTap: () => WidgetsBinding.instance
                                  .addPostFrameCallback((_) {
                                    if (!context.mounted) return;
                                    onCreateBudget!();
                                  }),
                              child: const Text('Create Budget Header'),
                            ),
                          );
                        }

                        if (onView != null) {
                          menuItems.add(
                            PopupMenuItem(
                              onTap: () => WidgetsBinding.instance
                                  .addPostFrameCallback((_) {
                                    if (!context.mounted) return;
                                    onView!();
                                  }),
                              child: const Text('View Details'),
                            ),
                          );
                        }

                        if (onAuditHistory != null) {
                          menuItems.add(
                            PopupMenuItem(
                              onTap: () => WidgetsBinding.instance
                                  .addPostFrameCallback((_) {
                                    if (!context.mounted) return;
                                    onAuditHistory!();
                                  }),
                              child: const Text('View Audit History'),
                            ),
                          );
                        }

                        if (onEdit != null) {
                          menuItems.add(
                            PopupMenuItem(
                              onTap: () => WidgetsBinding.instance
                                  .addPostFrameCallback((_) {
                                    if (!context.mounted) return;
                                    onEdit!();
                                  }),
                              child: const Text('Edit'),
                            ),
                          );
                        }

                        if (onDelete != null) {
                          menuItems.add(
                            PopupMenuItem(
                              onTap: () => WidgetsBinding.instance
                                  .addPostFrameCallback((_) {
                                    if (!context.mounted) return;
                                    onDelete!();
                                  }),
                              child: const Text('Delete'),
                            ),
                          );
                        }

                        return menuItems;
                      },
                    ),
                  ],
                ],
              ),
              Container(
                width: double.infinity,
                margin: const EdgeInsets.fromLTRB(0, 4, 10, 0),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                decoration: ShapeDecoration(
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  color: Colors.blueGrey.withAlpha(40),
                ),
                child: Column(
                  spacing: 2,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TitleValueText(
                      title: 'Work Type: ',
                      value: item.workType.isNotEmpty ? item.workType : 'N/A',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),

                    TitleValueText(
                      title: 'Work Breakdown: ',
                      value:
                          "${item.workBreakdownName} (${item.workBreakdownCode})",
                      style: Theme.of(context).textTheme.labelLarge,
                    ),

                    Wrap(
                      spacing: 20,
                      runSpacing: 2,
                      children: [
                        TitleValueText(
                          title: 'Unit: ',
                          value: item.unit.isNotEmpty ? item.unit : 'N/A',
                          style: Theme.of(context).textTheme.labelLarge,
                        ),

                        Text(
                          '|',
                          style: Theme.of(context).textTheme.labelLarge,
                        ),

                        TitleValueText(
                          title: 'Quantity: ',
                          value: item.quantity != null
                              ? item.quantity?.toStringAsFixed(2)
                              : 'N/A',
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                      ],
                    ),

                    Wrap(
                      spacing: 20,
                      runSpacing: 2,
                      children: [
                        TitleValueText(
                          title: 'Rate: ',
                          value: item.rate != null
                              ? item.rate?.toStringAsFixed(2)
                              : 'N/A',
                          style: Theme.of(context).textTheme.labelLarge,
                        ),

                        Text(
                          '|',
                          style: Theme.of(context).textTheme.labelLarge,
                        ),

                        TitleValueText(
                          title: 'Estimated Cost: ',
                          value: item.estimatedCost != null
                              ? item.estimatedCost?.toStringAsFixed(2)
                              : 'N/A',
                          style: Theme.of(context).textTheme.labelLarge,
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

// ─── Line Item Form Modal ──────────────────────────────────────────────────────

enum _LineItemFormMode { create, edit, view }

class _BoqLineItemFormModal extends StatefulWidget {
  final _LineItemFormMode mode;
  final int? boqHeaderId;
  final BoqLineItemListItem? existingItem;
  final Future<BoqLineItemDetail?> Function()? fetchDetail;

  const _BoqLineItemFormModal({
    required this.mode,
    this.boqHeaderId,
    this.existingItem,
    this.fetchDetail,
  });

  @override
  State<_BoqLineItemFormModal> createState() => _BoqLineItemFormModalState();
}

class _BoqLineItemFormModalState extends State<_BoqLineItemFormModal> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _itemNameController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _quantityController = TextEditingController();
  final TextEditingController _rateController = TextEditingController();
  final TextEditingController _estimatedCostController =
      TextEditingController();
  final TextEditingController _referenceController = TextEditingController();

  // BoqLineItemProject? _selectedProject;
  // BoqLineItemBoqHeader? _selectedBoqHeader;
  // BoqWorkBreakdownUtils? _selectedWorkBreakdown;
  // BoqLineItemUnit? _selectedUnit;

  BoqLineItemDetail? _detail;
  bool _loadingDetail = true;

  bool get _isCreate => widget.mode == _LineItemFormMode.create;
  bool get _isEdit => widget.mode == _LineItemFormMode.edit;
  bool get _isView => widget.mode == _LineItemFormMode.view;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      BoqHeaderLineItemsProvider provider = context
          .read<BoqHeaderLineItemsProvider>();
      provider.resetModalSelections();
      if (_isEdit || _isView) {
        await provider.fetchUtilsForModal();
        if (widget.fetchDetail == null) {
          if (mounted) setState(() => _loadingDetail = false);
          return;
        }
        final detail = await widget.fetchDetail!();
        if (!mounted) return;

        setState(() {
          _detail = detail;
          _loadingDetail = false;
          if (detail != null) {
            _itemNameController.text = detail.itemName;
            _descriptionController.text = detail.description ?? '';
            _quantityController.text = detail.quantity != null
                ? detail.quantity!.toStringAsFixed(2)
                : '';
            _rateController.text = detail.rate != null
                ? detail.rate!.toStringAsFixed(2)
                : '';
            _estimatedCostController.text = detail.estimatedCost != null
                ? detail.estimatedCost!.toStringAsFixed(2)
                : '';
            _referenceController.text = detail.referenceToClientBoq ?? '';
            if (widget.boqHeaderId == null) {
              provider.selectProjectForModal(detail.projectCode);
            }

            provider.selectBoqHeaderForModal(
              widget.boqHeaderId ?? int.tryParse(detail.boqHeaderPk),
            );
            provider.selectWorkBreakdownForModal(detail.workBreakdown.pk);
            provider.selectUnitForModal(detail.unit);

            // _selectedBoqProject = widget.boqProjects?.where((bp) => bp.pk == detail.projectCode).firstOrNull;
            // _selectedBoqHeader = widget.boqHeaders?.where((bh) => bh.pk == int.tryParse(detail.boqHeaderPk)).firstOrNull;

            // if (detail.workBreakdown != null) {
            //   try {
            //     // _selectedWorkBreakdown = widget.workBreakdowns.firstWhere(
            //     //   (wb) => wb.code == detail.workBreakdown!.code,
            //     // );
            //   } catch (_) {}
            // }
            //
            // try {
            //   // _selectedUnit = widget.units.firstWhere(
            //   //   (u) => u.pk == detail.unit,
            //   // );
            // } catch (_) {}
          }
        });
      } else {
        await provider.fetchUtilsForModal();
        if (!mounted) return;
        setState(() {
          _loadingDetail = false;
        });
      }
    });
  }

  @override
  void dispose() {
    _itemNameController.dispose();
    _descriptionController.dispose();
    _quantityController.dispose();
    _rateController.dispose();
    _estimatedCostController.dispose();
    _referenceController.dispose();
    super.dispose();
  }

  void _updateEstimatedCost() {
    final qty = double.tryParse(_quantityController.text.trim()) ?? 0;
    final rate = double.tryParse(_rateController.text.trim()) ?? 0;
    _estimatedCostController.text = (qty * rate).toStringAsFixed(4);
  }

  bool get _canSubmit {
    final provider = context.read<BoqHeaderLineItemsProvider>();
    // return _selectedWorkBreakdown != null &&
    //     _selectedUnit != null &&
    //     _descriptionController.text.trim().isNotEmpty &&
    //     _quantityController.text.trim().isNotEmpty &&
    //     _rateController.text.trim().isNotEmpty;

    return !(widget.boqHeaderId == null &&
            provider.selectedProjectCodeForModal == null &&
            provider.selectedBoqHeaderIdForModal == null) &&
        provider.selectedWorkBreakdownForModal != null &&
        provider.selectedUnitForModal != null &&
        _itemNameController.text.trim().isNotEmpty &&
        _descriptionController.text.trim().isNotEmpty &&
        _quantityController.text.trim().isNotEmpty &&
        _rateController.text.trim().isNotEmpty;
  }

  String _modalTitle() => switch (widget.mode) {
    _LineItemFormMode.create => 'Create BOQ Item',
    _LineItemFormMode.edit => 'Edit BOQ Item',
    _LineItemFormMode.view => 'BOQ Item Details',
  };

  IconData _modalIcon() => switch (widget.mode) {
    _LineItemFormMode.create => Icons.add_circle_outline,
    _LineItemFormMode.edit => Icons.edit_outlined,
    _LineItemFormMode.view => Icons.visibility_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<BoqHeaderLineItemsProvider>();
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
              if (_loadingDetail) ...[
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: CircularProgressIndicator()),
                ),
              ] else ...[
                SliverPadding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  sliver: SliverList.list(
                    children: [
                      // Work Breakdown
                      if (widget.boqHeaderId == null) ...[
                        if (!_isCreate && _detail != null) ...[
                          ReadOnlyField(
                            label: 'Project',
                            value: provider.selectedProjectForModal != null
                                ? '${provider.selectedProjectForModal!.name} (${provider.selectedProjectForModal!.code})'
                                : 'N/A',
                          ),

                          const SizedBox(height: 16),

                          ReadOnlyField(
                            label: 'BOQ Header',
                            value: provider.selectedBoqHeaderForModal != null
                                ? '${provider.selectedBoqHeaderForModal!.title} (${provider.selectedBoqHeaderForModal!.code})'
                                : 'N/A',
                          ),
                        ] else ...[
                          SearchableDropdown(
                            isDense: false,
                            label: 'Project',
                            isRequired: true,
                            icon: Icons.work_outline_rounded,
                            defaultValue: 'Select Project',
                            selectedValue:
                                provider.selectedProjectForModal != null
                                ? '${provider.selectedProjectForModal!.name} (${provider.selectedProjectForModal!.code})'
                                : null,
                            values: provider.projectsForModal
                                .map((bp) => '${bp.name} (${bp.code})')
                                .toList(),
                            onChanged: (value) {
                              if (value == null) {
                                context
                                    .read<BoqHeaderLineItemsProvider>()
                                    .selectProjectForModal(null);
                                return;
                              }
                              try {
                                final match = provider.projectsForModal
                                    .where(
                                      (bp) =>
                                          '${bp.name} (${bp.code})' == value,
                                    )
                                    .firstOrNull;
                                setState(
                                  () => provider.selectProjectForModal(
                                    match?.code,
                                  ),
                                );
                              } catch (_) {}
                            },
                            validator: (value) {
                              if (!_isView &&
                                  (value == null || value.trim().isEmpty)) {
                                return 'This field is required';
                              }
                              return null;
                            },
                          ),

                          const SizedBox(height: 16),

                          SearchableDropdown(
                            isDense: false,
                            isLoading: provider.isModalBoqHeadersLoading,
                            enabled: provider.selectedProjectForModal != null,
                            disabledHint: 'Select a project first',
                            label: 'BOQ Header',
                            isRequired: true,
                            icon: Icons.flag_outlined,
                            // defaultValue: provider.selectedBoqHeaderForModal != null
                            //     ? '${provider.selectedBoqHeaderForModal!.title} (${provider.selectedBoqHeaderForModal!.code})'
                            //     : 'Select BOQ Header',
                            defaultValue: 'Select BOQ Header',
                            selectedValue:
                                provider.selectedBoqHeaderForModal != null
                                ? '${provider.selectedBoqHeaderForModal!.title} (${provider.selectedBoqHeaderForModal!.code})'
                                : null,
                            values: provider.boqHeadersForModal
                                .map((bh) => '${bh.title} (${bh.code})')
                                .toList(),
                            onChanged: (value) {
                              if (value == null) {
                                context
                                    .read<BoqHeaderLineItemsProvider>()
                                    .selectBoqHeaderForModal(null);
                                return;
                              }
                              try {
                                final match = provider.boqHeadersForModal
                                    .where(
                                      (bh) =>
                                          '${bh.title} (${bh.code})' == value,
                                    )
                                    .firstOrNull;
                                // setState(() => _selectedBoqHeader = match);
                                setState(
                                  () => provider.selectBoqHeaderForModal(
                                    match?.pk,
                                  ),
                                );
                              } catch (_) {}
                            },
                            validator: (value) {
                              if (!_isView &&
                                  (value == null || value.trim().isEmpty)) {
                                return 'This field is required';
                              }
                              return null;
                            },
                          ),
                        ],

                        const SizedBox(height: 16),
                      ],

                      CustomTextFormField(
                        controller: _itemNameController,
                        label: 'Item Name',
                        enabled: !_isView,
                        isRequired: !_isView,
                        hint: 'Enter Item Name',
                        onChanged: (_) => setState(() {}),
                        validator: (value) {
                          if (!_isView &&
                              (value == null || value.trim().isEmpty)) {
                            return 'This field is required';
                          }
                          return null;
                        },
                      ),

                      const SizedBox(height: 16),

                      if (_isView && _detail != null) ...[
                        ReadOnlyField(
                          label: 'Work Breakdown',
                          value:
                              '${_detail!.workBreakdown.name} (${_detail!.workBreakdown.code})',
                        ),
                      ] else ...[
                        SearchableDropdown(
                          isDense: false,
                          label: 'Work Breakdown',
                          isRequired: true,
                          icon: Icons.category_outlined,
                          defaultValue: 'Select Work Breakdown',
                          // defaultValue: provider.selectedWorkBreakdownForModal != null
                          //     ? '${provider.selectedWorkBreakdownForModal!.name} (${provider.selectedWorkBreakdownForModal!.code})'
                          //     : 'Select Work Breakdown',
                          selectedValue:
                              provider.selectedWorkBreakdownForModal != null
                              ? '${provider.selectedWorkBreakdownForModal!.name} (${provider.selectedWorkBreakdownForModal!.code})'
                              : widget.existingItem != null
                              ? '${widget.existingItem!.workBreakdownName} (${widget.existingItem!.workBreakdownCode})'
                              : null,
                          values: provider.workBreakdownsForModal
                              .map((wb) => '${wb.name} (${wb.code})')
                              .toList(),
                          onChanged: (value) {
                            if (value == null) return;
                            try {
                              final match = provider.workBreakdownsForModal
                                  .firstWhere(
                                    (wb) => '${wb.name} (${wb.code})' == value,
                                  );
                              // setState(() => _selectedWorkBreakdown = match);
                              setState(
                                () => provider.selectWorkBreakdownForModal(
                                  match.pk,
                                ),
                              );
                            } catch (_) {}
                          },
                          validator: (value) {
                            if (!_isView &&
                                (value == null || value.trim().isEmpty)) {
                              return 'This field is required';
                            }
                            return null;
                          },
                        ),
                      ],

                      const SizedBox(height: 16),

                      // Unit
                      if (_isView && _detail != null) ...[
                        ReadOnlyField(
                          label: 'Unit',
                          value: provider.selectedUnitForModal != null
                              ? '${provider.selectedUnitForModal!.name} (${provider.selectedUnitForModal!.symbol})'
                              : 'N/A',
                        ),
                      ] else ...[
                        SearchableDropdown(
                          isDense: false,
                          label: 'Unit',
                          isRequired: true,
                          icon: Icons.straighten_outlined,
                          // defaultValue: provider.selectedUnitForModal != null
                          //     ? '${provider.selectedUnitForModal!.name} (${provider.selectedUnitForModal!.symbol})'
                          //     : 'Select Unit',
                          defaultValue: 'Select Unit',
                          selectedValue: provider.selectedUnitForModal != null
                              ? '${provider.selectedUnitForModal!.name} (${provider.selectedUnitForModal!.symbol})'
                              : null,
                          values: provider.unitsForModal
                              .map((u) => '${u.name} (${u.symbol})')
                              .toList(),
                          onChanged: (value) {
                            if (value == null) return;
                            try {
                              final match = provider.unitsForModal.firstWhere(
                                (u) => '${u.name} (${u.symbol})' == value,
                              );
                              // setState(() => _selectedUnit = match);
                              setState(
                                () => provider.selectUnitForModal(match.pk),
                              );
                            } catch (_) {}
                          },
                          validator: (value) {
                            if (!_isView &&
                                (value == null || value.trim().isEmpty)) {
                              return 'This field is required';
                            }
                            return null;
                          },
                        ),
                      ],

                      const SizedBox(height: 16),

                      // Description
                      CustomTextFormField(
                        controller: _descriptionController,
                        label: 'Description',
                        enabled: !_isView,
                        isRequired: !_isView,
                        hint: 'Enter description',
                        onChanged: (_) => setState(() {}),
                        validator: (value) {
                          if (!_isView &&
                              (value == null || value.trim().isEmpty)) {
                            return 'This field is required';
                          }
                          return null;
                        },
                      ),

                      const SizedBox(height: 16),

                      // Quantity
                      CustomTextFormField(
                        controller: _quantityController,
                        label: 'Quantity',
                        enabled: !_isView,
                        isRequired: !_isView,
                        hint: 'Enter quantity',
                        textInputType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [
                          InputFormatting.toDecimalPlaces(decimalPlaces: 3),
                        ],
                        onChanged: (_) {
                          setState(() {});
                          _updateEstimatedCost();
                        },
                        validator: (value) {
                          if (!_isView &&
                              (value == null || value.trim().isEmpty)) {
                            return 'This field is required';
                          }
                          if (!_isView &&
                              double.tryParse(value?.trim() ?? '') == null) {
                            return 'Must be a valid number';
                          }
                          return null;
                        },
                      ),

                      const SizedBox(height: 16),

                      // Rate
                      CustomTextFormField(
                        controller: _rateController,
                        label: 'Rate',
                        enabled: !_isView,
                        isRequired: !_isView,
                        hint: 'Enter rate',
                        textInputType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [
                          InputFormatting.toDecimalPlaces(decimalPlaces: 3),
                        ],
                        onChanged: (_) {
                          setState(() {});
                          _updateEstimatedCost();
                        },
                        validator: (value) {
                          if (!_isView &&
                              (value == null || value.trim().isEmpty)) {
                            return 'This field is required';
                          }
                          if (!_isView &&
                              double.tryParse(value?.trim() ?? '') == null) {
                            return 'Must be a valid number';
                          }
                          return null;
                        },
                      ),

                      const SizedBox(height: 16),

                      // Estimated Cost (read-only, auto-calculated)
                      CustomTextFormField(
                        controller: _estimatedCostController,
                        label: 'Estimated Cost',
                        enabled: false,
                        hint: 'Auto-calculated',
                      ),

                      const SizedBox(height: 16),

                      // Reference to Client BOQ
                      CustomTextFormField(
                        controller: _referenceController,
                        label: 'Reference to Client BOQ',
                        enabled: !_isView,
                        hint: 'e.g. Client BOQ ref...',
                        onChanged: (_) => setState(() {}),
                      ),

                      if (_isCreate) ...[
                        const SizedBox(height: 16),
                        const InfoCard(
                          info:
                              'Work breakdown and unit cannot be changed after creation.',
                        ),
                      ],
                    ],
                  ),
                ),
                if (!_isView)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ElevatedButton.icon(
                          onPressed: !_canSubmit
                              ? null
                              : () {
                                  final ok =
                                      _formKey.currentState?.validate() ?? true;
                                  if (!ok) return;
                                  final payload = <String, dynamic>{
                                    // if (_isCreate) 'boq_header': widget.boqHeaderId ?? _selectedBoqHeader?.pk,
                                    // if (_isCreate && _selectedWorkBreakdown != null)
                                    //   'work_breakdown': _selectedWorkBreakdown!.pk,
                                    // if (_isCreate && _selectedUnit != null)
                                    //   'unit': _selectedUnit!.pk,
                                    if (_isCreate)
                                      'boq_header':
                                          widget.boqHeaderId ??
                                          provider
                                              .selectedBoqHeaderForModal
                                              ?.pk,
                                    if (_isCreate &&
                                        provider.selectedWorkBreakdownForModal !=
                                            null)
                                      'work_breakdown': provider
                                          .selectedWorkBreakdownForModal!
                                          .pk,
                                    if (_isCreate &&
                                        provider.selectedUnitForModal != null)
                                      'unit': provider.selectedUnitForModal!.pk,
                                    'item_name': _itemNameController.text
                                        .trim(),
                                    'description': _descriptionController.text
                                        .trim(),
                                    'quantity':
                                        double.tryParse(
                                          _quantityController.text.trim(),
                                        ) ??
                                        0,
                                    'rate':
                                        double.tryParse(
                                          _rateController.text.trim(),
                                        ) ??
                                        0,
                                    'estimated_cost':
                                        double.tryParse(
                                          _estimatedCostController.text.trim(),
                                        ) ??
                                        0,
                                    if (_referenceController.text
                                        .trim()
                                        .isNotEmpty)
                                      'reference_to_client_BOQ':
                                          _referenceController.text.trim(),
                                  };
                                  Navigator.pop(context, payload);
                                },
                          icon: const Icon(Icons.save_outlined),
                          label: Text(
                            _isCreate ? 'Create BOQ Item' : 'Save Changes',
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// [raw] in [format], or [raw] itself when it is not a date.
String _date(String raw, String format, {bool local = false}) {
  final parsed = DateTime.tryParse(raw);
  if (parsed == null) return raw.isEmpty ? '—' : raw;
  return dateFormat(format).format(local ? parsed.toLocal() : parsed);
}
