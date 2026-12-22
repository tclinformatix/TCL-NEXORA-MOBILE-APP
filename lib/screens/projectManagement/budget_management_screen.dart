import 'dart:async';
import 'dart:developer';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/providers/projectManagementProviders/budget_management_provider.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/app_shell.dart';
import 'package:nexora/screens/projectManagement/budget_items_from_header_screen.dart';
import 'package:nexora/widgets/forms/read_only_field.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/custom_sliver_app_bar.dart';
import 'package:nexora/widgets/general/modal_header_sliver_app_bar.dart';
import 'package:nexora/widgets/general/text_item_display_widgets.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../models/permission_models.dart';
import '../../models/projectManagement/budget/budget_management_models.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../utils/string_transformations.dart';
import '../../widgets/cards/info_cards.dart';
import '../../widgets/cards/outlined_cards.dart';
import '../../widgets/dialogs/confirmation_dialogs.dart';
import '../../widgets/filters/searchable_dropdown.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/infinite_scroll.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../../widgets/general/details_selection_area.dart';

class BudgetManagementScreen extends StatefulWidget {
  const BudgetManagementScreen({super.key});

  @override
  State<BudgetManagementScreen> createState() => _BudgetManagementScreenState();
}

class _BudgetManagementScreenState extends State<BudgetManagementScreen> {
  final TextEditingController _searchController = TextEditingController();

  final TextEditingController _filterCompanyController =
      TextEditingController();
  final TextEditingController _filterProjectController =
      TextEditingController();
  final TextEditingController _filterBoqHeaderController =
      TextEditingController();

  Timer? _searchDebounce;

  Future<void> _refresh() async {
    final provider = context.read<BudgetManagementProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted) return;
    if (!provider.hasViewPermission) return;
    await provider.fetchUtils();
    if (!mounted) return;
    if (provider.selectedCompanyId == null) return;
    await provider.fetchBudgetHeaders();
  }

  Future<void> _openFormModal(
    BuildContext context, {
    required BudgetHeaderFormMode mode,
    BudgetHeaderListItem? existing,
  }) async {
    final provider = context.read<BudgetManagementProvider>();

    final result = await showAppSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) =>
          BudgetHeaderFormModal(mode: mode, existingItem: existing),
    );

    if (result == null || !context.mounted) return;

    if (mode == BudgetHeaderFormMode.create) {
      await provider.createBudgetHeader(
        boqItemId: result['boq_item_id'],
        title: result['title'],
      );
    } else if (mode == BudgetHeaderFormMode.edit && existing != null) {
      await provider.updateBudgetHeader(
        id: existing.uuid,
        title: result['title'],
      );
    }
  }

  void _openModelHistoryModal(BuildContext context) {
    showAppSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => const AuditHistoryModal(
        baseEndpoint: ApiEndpoints.budgetHeaderModelHistory,
        fallbackModelName: 'Budget Header',
      ),
    );
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<BudgetManagementProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<BudgetManagementProvider>().clearSearch();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _refresh();

      if (!mounted) return;
      final provider = context.read<BudgetManagementProvider>();
      if (provider.filterProjects == null || provider.filterProjects!.isEmpty) {
        unawaited(provider.fetchUtils());
      }
    });
  }

  @override
  void dispose() {
    super.dispose();
    _searchController.dispose();
    _filterCompanyController.dispose();
    _filterProjectController.dispose();
    _filterBoqHeaderController.dispose();
    _searchDebounce?.cancel();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<BudgetManagementProvider>();
    final displayedItems = provider.items;

    return AppShell(
      currentRoute: AppRoutes.budgetManagement,
      endDrawer: _buildFilters(),
      floatingActionButton: provider.headerListStatus == DataUiStatus.loading
          ? null
          : displayedItems.isNotEmpty &&
                provider.headerListStatus == DataUiStatus.loaded
          ? provider.hasCreatePermission || provider.hasAuditViewModelPermission
                ? ExpandableFab(
                    children: [
                      if (provider.hasAuditViewModelPermission)
                        ActionButton(
                          onPressed: () => _openModelHistoryModal(context),
                          icon: Icons.history_rounded,
                          color: AppTheme.secondaryColor,
                          tooltip: 'View Budget History',
                        ),
                      if (provider.hasCreatePermission)
                        ActionButton(
                          onPressed: () => _openFormModal(
                            context,
                            mode: BudgetHeaderFormMode.create,
                          ),
                          icon: Icons.add_rounded,
                          color: AppTheme.primaryColor,
                          tooltip: 'Create Budget Header',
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
                  _openFormModal(context, mode: BudgetHeaderFormMode.create),
              tooltip: 'Create BOQ Header',
              child: const Icon(Icons.add_rounded),
            )
          : null,
      child: Builder(
        builder: (context) {
          return RefreshIndicator(
            onRefresh: _refresh,
            child: InfiniteScroll(
              list: provider.list,
              child: CustomScrollView(
                slivers: [
                  CustomSliverAppBar(
                    floating: true,
                    pinned: true,
                    title: 'Budget Management',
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
                          hint: 'Search Budget headers...',
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffix: _searchController.text.isNotEmpty
                              ? IconButton(
                                  tooltip: 'Clear',
                                  onPressed: _clearSearch,
                                  icon: const Icon(Icons.close_rounded),
                                )
                              : null,
                          suffixIcon: IconButton(
                            tooltip: 'Budget Filters',
                            onPressed: () =>
                                Scaffold.of(context).openEndDrawer(),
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
                          PermissionFeature.budgetManagement,
                          PermissionAction.view,
                        ),
                      ),
                    ),
                  ] else if (provider.headerListStatus ==
                          DataUiStatus.loading ||
                      provider.utilsStatus == DataUiStatus.loading) ...[
                    const SliverFillRemaining(
                      child: GenericSkeletonLoader(
                        itemCount: 7,
                        itemHeight: 100,
                      ),
                    ),
                  ] else if (provider.headerListStatus ==
                      DataUiStatus.error) ...[
                    SliverFillRemaining(
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            provider.headerListError ??
                                'Failed to load Budget headers',
                          ),
                        ),
                      ),
                    ),
                  ] else if (provider.selectedCompanyId == null) ...[
                    _noCompanySelectedView(),
                  ] else if (provider.headerListStatus ==
                      DataUiStatus.empty) ...[
                    _noItemsView(),
                  ] else if (provider.headerListStatus ==
                      DataUiStatus.initial) ...[
                    const SliverToBoxAdapter(child: SizedBox.shrink()),
                  ] else ...[
                    _buildListView(displayedItems),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildListView(List<BudgetHeaderListItem> items) {
    return SliverMainAxisGroup(
      slivers: [
        SliverList.builder(
          itemCount: items.length,
          itemBuilder: (context, index) {
            final item = items[index];
            return _BudgetListTile(
              item: item,
              onNavigate: () {
                final provider = context.read<BudgetManagementProvider>();

                if (provider.selectedCompanyId != null) {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => DetailsSelectionArea(child: BudgetItemsFromHeaderScreen(
                        budgetHeaderPk: item.uuid,
                        companyId:
                            context
                                .read<BudgetManagementProvider>()
                                .selectedCompanyId ??
                            '',
                      )),
                    ),
                  );
                }

                // AppRoutes.navigatorKey.currentState?.pushNamed(
                //   AppRoutes.boqItems,
                //   arguments: {
                //     'boqHeaderId': item.id,
                //     'boqHeaderCode': item.code,
                //     'companyId': context.read<BoqManagementProvider>().selectedCompanyId ?? '',
                //   },
                // );
              },
              onView: () => _openFormModal(
                context,
                mode: BudgetHeaderFormMode.view,
                existing: item,
              ),
              onEdit: () => _openFormModal(
                context,
                mode: BudgetHeaderFormMode.edit,
                existing: item,
              ),
              onDelete: () {
                showAppDialog(
                  context: context,
                  builder: (context) => DeleteDialog(
                    title: 'Delete Budget Header',
                    subtitle:
                        'Are you sure you want to delete this Budget header?',
                    content: Text(
                      item.title,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    isIrreversible: true,
                    onDelete: () {
                      context
                          .read<BudgetManagementProvider>()
                          .deleteBudgetHeader(id: item.uuid);
                      if (!context.mounted) return;
                      Navigator.pop(context);
                    },
                  ),
                );
              },
            );
          },
        ),
        PagedListFooter(list: context.read<BudgetManagementProvider>().list),
      ],
    );
  }

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final filterWidth = constraints.maxWidth > 600
            ? 300.0
            : constraints.maxWidth;
        return Consumer<BudgetManagementProvider>(
          builder: (context, provider, _) {
            final companyValues =
                provider.filterCompanies
                    .map((e) => e.companyName)
                    .where((e) => e.isNotEmpty)
                    .toList()
                  ..sort();
            final projectValues = provider.filterProjects
                ?.map((e) => '${e.projectName} (${e.projectCode})')
                .toList();
            final boqHeaderValues = provider.filterBoqHeaders
                ?.map((e) => '${e.title} (${e.code})')
                .toList();
            final statusValues = provider.filterStatuses
                ?.map((s) => s.capitalize())
                .toList();

            final hasActiveFilters =
                provider.selectedProject != null ||
                provider.selectedBoqHeader != null ||
                provider.selectedStatus != null;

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
                    SearchableDropdown(
                      isDense: false,
                      searchController: _filterCompanyController,
                      isLoading:
                          provider.utilsStatus == DataUiStatus.loading &&
                          provider.filterCompanies.isEmpty,
                      label: 'Company',
                      icon: Icons.apartment_rounded,
                      width: filterWidth,
                      defaultValue: 'Select Company',
                      selectedValue: provider.selectedCompany?.companyName,
                      values: companyValues,
                      onChanged: (value) {
                        _filterCompanyController.clear();
                        if (value == null) {
                          provider.selectCompany(null);
                          return;
                        }
                        final matches = provider.filterCompanies
                            .where((c) => c.companyName == value)
                            .toList();
                        provider.selectCompany(
                          matches.isEmpty ? null : matches.firstOrNull?.id,
                        );
                      },
                    ),

                    const SizedBox(height: 12),

                    SearchableDropdown(
                      isDense: false,
                      searchController: _filterProjectController,
                      enabled: provider.selectedCompanyId != null,
                      isLoading:
                          provider.utilsStatus == DataUiStatus.loading &&
                          (provider.filterProjects == null ||
                              provider.filterProjects!.isEmpty),
                      label: 'Project',
                      icon: Icons.folder_outlined,
                      width: filterWidth,
                      defaultValue: 'All Projects',
                      selectedValue: provider.selectedProject != null
                          ? '${provider.selectedProject!.projectName} (${provider.selectedProject!.projectCode})'
                          : null,
                      values: projectValues,
                      onChanged: (value) {
                        _filterProjectController.clear();
                        if (value == null) {
                          provider.selectProject(null);
                          return;
                        }
                        final matches = provider.filterProjects
                            ?.where(
                              (p) =>
                                  '${p.projectName} (${p.projectCode})' ==
                                  value,
                            )
                            .toList();
                        provider.selectProject(
                          matches == null || matches.isEmpty
                              ? null
                              : matches.firstOrNull?.projectCode,
                        );
                      },
                    ),

                    const SizedBox(height: 12),

                    SearchableDropdown(
                      isDense: false,
                      searchController: _filterBoqHeaderController,
                      enabled: provider.selectedProject != null,
                      isLoading:
                          provider.utilsStatus == DataUiStatus.loading &&
                          (provider.filterBoqHeaders == null ||
                              provider.filterBoqHeaders!.isEmpty),
                      label: 'BOQ Header',
                      icon: Icons.work_outline_rounded,
                      width: filterWidth,
                      defaultValue: 'All BOQ Headers',
                      selectedValue: provider.selectedBoqHeader != null
                          ? '${provider.selectedBoqHeader!.title} (${provider.selectedBoqHeader!.code})'
                          : null,
                      values: boqHeaderValues,
                      onChanged: (value) {
                        _filterBoqHeaderController.clear();
                        if (value == null) {
                          provider.selectBoqHeader(null);
                          return;
                        }
                        final matches = provider.filterBoqHeaders
                            ?.where((p) => '${p.title} (${p.code})' == value)
                            .toList();
                        provider.selectBoqHeader(
                          matches == null || matches.isEmpty
                              ? null
                              : matches.firstOrNull?.code,
                        );
                      },
                    ),

                    const SizedBox(height: 12),

                    SearchableDropdown(
                      isDense: false,
                      enabled: provider.selectedCompanyId != null,
                      label: 'Status',
                      icon: Icons.flag_outlined,
                      width: filterWidth,
                      defaultValue: 'All Statuses',
                      selectedValue: provider.selectedStatus?.capitalize(),
                      values: statusValues,
                      onChanged: (value) {
                        if (value == null) {
                          provider.selectStatus(null);
                          return;
                        }
                        final raw = provider.filterStatuses?.firstWhere(
                          (s) => s.capitalize() == value,
                          orElse: () => '',
                        );
                        provider.selectStatus(
                          raw == null || raw.isEmpty ? null : raw,
                        );
                      },
                    ),
                  ],

                  const Divider(height: 40),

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
            'No Company Selected.\nSelect a company from filters to load BOQ headers.',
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
    final provider = context.read<BudgetManagementProvider>();
    final isFiltered =
        _searchController.text.isNotEmpty ||
        provider.selectedProjectId != null ||
        provider.selectedStatus != null;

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
                    : Icons.description_outlined,
                size: 60,
              ),
              const SizedBox(height: 12),
              Text(
                isFiltered ? 'No Results Found' : 'No BOQ Headers Found',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                isFiltered
                    ? 'Try adjusting your search or filters.'
                    : 'No BOQ headers for the selected company. Create the first one.',
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              if (!isFiltered && provider.hasCreatePermission) ...[
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () {
                    _openFormModal(context, mode: BudgetHeaderFormMode.create);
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

class _BudgetListTile extends StatelessWidget {
  final BudgetHeaderListItem item;
  final VoidCallback? onNavigate;
  final VoidCallback onView;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _BudgetListTile({
    required this.item,
    this.onNavigate,
    required this.onView,
    required this.onEdit,
    required this.onDelete,
  });

  Color _statusColor(String status) {
    return switch (status.toLowerCase()) {
      'approved' => Colors.green,
      'submitted' => Colors.orange,
      'rejected' => AppTheme.dangerColor,
      'draft' => AppTheme.primaryColor,
      'deleted' => Colors.grey.shade700,
      _ => Colors.blueGrey,
    };
  }

  void _openHistoryByIdModal(BuildContext context, {required String id}) {
    showAppSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<BudgetManagementProvider>(
        builder: (context, provider, _) {
          return AuditHistoryByIdModal(
            fetchAuditHistory: () =>
                provider.fetchHistoryById(id: id, force: true),
            title: 'Budget History',
            moduleHeaderWidget: _budgetHeaderHistoryHeader(
              context,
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

  Widget _budgetHeaderHistoryHeader(
    BuildContext context,
    BudgetHeaderHistoryByIdData? response,
  ) {
    Color statusColor(String? status) {
      return switch (status?.toLowerCase()) {
        'approved' => Colors.green,
        'submitted' => Colors.orange,
        'rejected' => AppTheme.dangerColor,
        'draft' => AppTheme.primaryColor,
        'deleted' => Colors.grey,
        _ => Colors.blueGrey,
      };
    }

    return Column(
      spacing: 4,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RichText(
          text: TextSpan(
            text: response?.title ?? '',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
            children: [
              WidgetSpan(
                child: Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: GenericChip(
                    label: response?.status ?? 'N/A',
                    color: statusColor(response?.status),
                  ),
                ),
              ),
            ],
          ),
        ),
        TitleValueText(
          title: 'BOQ header: ',
          value: response?.boqHeaderCode ?? 'N/A',
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.read<BudgetManagementProvider>();
    final statusColor = _statusColor(item.statusDisplay);
    return InkWell(
      onTap: onNavigate ?? onView,
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: ListTile(
          contentPadding: const EdgeInsets.fromLTRB(12, 0, 0, 4),
          title: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    spacing: 4,
                    children: [
                      SolidColorChip(
                        label: item.statusDisplay,
                        color: statusColor,
                        labelStyle: Theme.of(context).textTheme.labelLarge
                            ?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                      ),

                      Text(
                        item.title,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),

              PopupMenuButton(
                padding: EdgeInsets.zero,
                itemBuilder: (context) {
                  final menuItems = <PopupMenuEntry>[];

                  if (provider.hasViewPermission) {
                    menuItems.add(
                      PopupMenuItem(
                        onTap: onView,
                        child: const Text('View Details'),
                      ),
                    );
                  }

                  if (provider.hasEditPermission) {
                    menuItems.add(
                      PopupMenuItem(onTap: onEdit, child: const Text('Edit')),
                    );
                  }

                  if (provider.hasDeletePermission) {
                    menuItems.add(
                      PopupMenuItem(
                        onTap: onDelete,
                        child: const Text('Delete'),
                      ),
                    );
                  }

                  if (provider.hasAuditViewPermission) {
                    menuItems.add(
                      PopupMenuItem(
                        onTap: () =>
                            _openHistoryByIdModal(context, id: item.uuid),
                        child: const Text('View Audit History'),
                      ),
                    );
                  }

                  return menuItems;
                },
              ),
            ],
          ),
          subtitle: Container(
            width: double.infinity,
            margin: const EdgeInsets.only(top: 8, right: 12),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: ShapeDecoration(
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              color: Colors.blueGrey.withAlpha(40),
            ),
            child: Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                TitleValueText(
                  title: 'Project: ',
                  style: Theme.of(context).textTheme.labelLarge,
                  value: item.boqHeaderProjectCode,
                ),
                Text('|', style: Theme.of(context).textTheme.labelLarge),
                TitleValueText(
                  title: 'Boq Header: ',
                  style: Theme.of(context).textTheme.labelLarge,
                  value: item.boqHeaderCode,
                ),
              ],
            ),
          ),
          // trailing:
        ),
      ),
    );
  }
}

enum BudgetHeaderFormMode { create, edit, view }

class BudgetHeaderFormModal extends StatefulWidget {
  final BudgetHeaderFormMode mode;
  final BudgetHeaderListItem? existingItem;

  const BudgetHeaderFormModal({
    super.key,
    required this.mode,
    this.existingItem,
  });

  @override
  State<BudgetHeaderFormModal> createState() => _BudgetHeaderFormModalState();
}

class _BudgetHeaderFormModalState extends State<BudgetHeaderFormModal> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  bool get _isCreate => widget.mode == BudgetHeaderFormMode.create;
  bool get _isEdit => widget.mode == BudgetHeaderFormMode.edit;
  bool get _isView => widget.mode == BudgetHeaderFormMode.view;

  String _resolveProjectMenuItem(String projectCode) {
    final provider = context.read<BudgetManagementProvider>();
    if (provider.filterProjectsForModal == null) {
      return projectCode;
    } else {
      final project = provider.filterProjectsForModal
          ?.where((e) => e.projectCode == projectCode)
          .firstOrNull;
      if (project == null) {
        return projectCode;
      }
      return "${project.projectName} (${project.projectCode})";
    }
  }

  String _resolveBoqHeaderMenuItem(String boqHeaderCode) {
    final provider = context.read<BudgetManagementProvider>();
    if (provider.filterBoqHeadersForModal == null) {
      return boqHeaderCode;
    } else {
      final boqHeader = provider.filterBoqHeadersForModal
          ?.where((e) => e.code == boqHeaderCode)
          .firstOrNull;
      if (boqHeader == null) {
        return boqHeaderCode;
      }
      return "${boqHeader.code} (${boqHeader.code})";
    }
  }

  int? _getBoqHeaderId(String boqHeaderMenuItem) {
    final provider = context.read<BudgetManagementProvider>();
    final boqHeader = provider.filterBoqHeadersForModal
        ?.where((e) => e.code == _resolveCode(boqHeaderMenuItem))
        .firstOrNull;
    return boqHeader?.id;
  }

  String _resolveCode(String fullItemName) {
    return fullItemName.split('(').last.replaceAll(')', '');
  }

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = context.read<BudgetManagementProvider>();

      provider.clearFiltersForModal();

      if (widget.existingItem != null) {
        provider.setModalValues(
          widget.existingItem!.boqHeaderProjectCode,
          int.tryParse(widget.existingItem!.boqHeaderPk),
        );

        _titleController.text = widget.existingItem!.title;
      }

      provider.fetchUtilsForModal();
    });
  }

  String _modalTitle() => switch (widget.mode) {
    BudgetHeaderFormMode.create => 'Create Budget Header',
    BudgetHeaderFormMode.edit => 'Edit Budget Header',
    BudgetHeaderFormMode.view => 'Budget Header Details',
  };

  IconData _modalIcon() => switch (widget.mode) {
    BudgetHeaderFormMode.create => Icons.add_circle_outline,
    BudgetHeaderFormMode.edit => Icons.edit_outlined,
    BudgetHeaderFormMode.view => Icons.visibility_outlined,
  };

  bool get _canSubmit {
    final provider = context.read<BudgetManagementProvider>();
    if (_isCreate) {
      log(
        (provider.selectedProjectForModal != null).toString(),
        name: 'isProjectSelected',
      );
      log(
        (provider.selectedBoqHeaderForModal != null).toString(),
        name: 'isBoqHeaderSelected',
      );
      log(
        (provider.selectedBoqItemForModal != null).toString(),
        name: 'isBoqItemSelected',
      );
      log(
        (_titleController.text.trim().isNotEmpty).toString(),
        name: 'isTitleNotEmpty',
      );

      return
      // _selectedCompany != null &&
      provider.selectedProjectForModal != null &&
          provider.selectedBoqHeaderForModal != null &&
          provider.selectedBoqItemForModal != null &&
          _titleController.text.trim().isNotEmpty;
    }
    if (_isEdit) return _titleController.text.trim().isNotEmpty;
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<BudgetManagementProvider>();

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
                    if (_isView || _isEdit) ...[
                      ReadOnlyField(
                        label: 'Project',
                        value: _resolveProjectMenuItem(
                          widget.existingItem!.boqHeaderProjectCode,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ReadOnlyField(
                        label: 'BOQ Header',
                        value: _resolveBoqHeaderMenuItem(
                          widget.existingItem!.boqHeaderCode,
                        ),
                      ),

                      if (!_isEdit) ...[
                        const SizedBox(height: 12),
                        ReadOnlyField(
                          label: 'Title',
                          value: widget.existingItem!.title,
                        ),
                      ],
                    ] else ...[
                      SearchableDropdown(
                        isDense: false,
                        enabled: true,
                        isRequired: true,
                        isLoading:
                            provider.utilsStatusForModal ==
                                DataUiStatus.loading &&
                            provider.filterProjectsForModal == null,
                        label: 'Project',
                        icon: Icons.folder_outlined,
                        defaultValue: 'Select Project',
                        values: provider.filterProjectsForModal?.map((e) {
                          return "${e.projectName} (${e.projectCode})";
                        }).toList(),
                        selectedValue: provider.selectedProjectForModal != null
                            ? "${provider.selectedProjectForModal!.projectName} (${provider.selectedProjectForModal!.projectCode})"
                            : null,
                        validator: (value) =>
                            value == null ? 'This field is required' : null,
                        onChanged: (value) {
                          if (value == null) {
                            provider.selectProjectForModal(null);
                            return;
                          }
                          provider.selectProjectForModal(_resolveCode(value));
                        },
                      ),
                      const SizedBox(height: 12),
                      SearchableDropdown(
                        isDense: false,
                        enabled: provider.selectedProjectForModal != null,
                        disabledHint: 'Select a project first',
                        isRequired: true,
                        isLoading:
                            provider.utilsStatusForModal ==
                                DataUiStatus.loading &&
                            provider.filterBoqHeadersForModal == null,
                        label: 'BOQ Header',
                        icon: Icons.work_outline_rounded,
                        defaultValue: 'Select BOQ Header',
                        values: provider.filterBoqHeadersForModal?.map((e) {
                          return "${e.code} (${e.code})";
                        }).toList(),
                        selectedValue:
                            provider.selectedBoqHeaderForModal != null
                            ? "${provider.selectedBoqHeaderForModal!.code} (${provider.selectedBoqHeaderForModal!.code})"
                            : null,
                        validator: (value) =>
                            value == null ? 'This field is required' : null,
                        onChanged: (value) {
                          if (value == null) {
                            provider.selectBoqHeaderForModal(null);
                            return;
                          }
                          provider.selectBoqHeaderForModal(
                            _getBoqHeaderId(value),
                          );
                        },
                      ),
                      const SizedBox(height: 12),
                      SearchableDropdown(
                        isDense: false,
                        enabled: provider.selectedBoqHeaderForModal != null,
                        disabledHint: 'Select a BOQ header first',
                        isRequired: true,
                        isLoading:
                            provider.utilsStatusForModal ==
                                DataUiStatus.loading &&
                            provider.filterBoqItemsForModal == null,
                        label: 'BOQ Item',
                        icon: Icons.work_outline_rounded,
                        defaultValue: 'Select BOQ Item',
                        values: provider.filterBoqItemsForModal?.map((e) {
                          return e.code;
                        }).toList(),
                        selectedValue: provider.selectedBoqItemForModal?.code,
                        validator: (value) =>
                            value == null ? 'This field is required' : null,
                        onChanged: (value) {
                          if (value == null) {
                            provider.selectBoqItemForModal(null);
                            return;
                          }
                          final selectedBoqItem = provider
                              .filterBoqItemsForModal
                              ?.where((e) {
                                return e.code == value;
                              })
                              .firstOrNull;

                          if (selectedBoqItem == null) return;

                          provider.selectBoqItemForModal(selectedBoqItem.id);
                        },
                      ),
                    ],

                    if (!_isView) ...[
                      const SizedBox(height: 12),
                      CustomTextFormField(
                        autoValidateMode: AutovalidateMode.onUserInteraction,
                        controller: _titleController,
                        label: 'Title',
                        hint: 'e.g, Phase 1 Budget',
                        isRequired: true,
                        validator: (value) {
                          return value == null || value.trim().isEmpty
                              ? 'This field is required'
                              : null;
                        },
                        maxLines: 1,
                      ),
                      const SizedBox(height: 16),
                      InfoCard(
                        info: _isCreate
                            ? 'The budgeting header code is auto-generated by the system.'
                            : 'The budgeting header code is auto-generated by the system. Project and BOQ header cannot be changed after creation.',
                      ),

                      const SizedBox(height: 12),
                    ],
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
                      onPressed: _canSubmit
                          ? () {
                              if (!_formKey.currentState!.validate()) return;
                              final payload = <String, dynamic>{
                                if (_isCreate)
                                  'boq_item_id':
                                      provider.selectedBoqItemForModal?.id,
                                'title': _titleController.text.trim(),
                              };
                              Navigator.pop(context, payload);
                            }
                          : null,
                      icon: const Icon(Icons.save_outlined),
                      label: Text(
                        _isEdit ? 'Save Changes' : 'Create Budget Header',
                      ),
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
