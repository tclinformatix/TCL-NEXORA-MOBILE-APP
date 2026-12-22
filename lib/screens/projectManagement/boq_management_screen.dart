import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:nexora/providers/projectManagementProviders/boq_management_provider.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/app_shell.dart';
import 'package:nexora/utils/string_transformations.dart';
import 'package:nexora/widgets/dialogs/confirmation_dialogs.dart';
import 'package:nexora/widgets/filters/searchable_dropdown.dart';
import 'package:nexora/widgets/general/chips.dart';
import 'package:nexora/widgets/general/custom_sliver_app_bar.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:nexora/widgets/general/modal_header_sliver_app_bar.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:nexora/widgets/general/infinite_scroll.dart';
import 'package:nexora/widgets/general/text_item_display_widgets.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../models/permission_models.dart';
import '../../models/projectManagement/boq/boq_management_and_items_models.dart';
import '../../models/projectManagement/boq/boq_utils_models.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/color_utils.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/info_cards.dart';
import '../../widgets/cards/outlined_cards.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../../widgets/loaders/skeleton/filters_list_skeleton_loader.dart';
import '../../utils/date_formats.dart';

class BoqManagementScreen extends StatefulWidget {
  const BoqManagementScreen({super.key});

  @override
  State<BoqManagementScreen> createState() => _BoqManagementScreenState();
}

class _BoqManagementScreenState extends State<BoqManagementScreen> {
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;

  Future<void> _refresh() async {
    final provider = context.read<BoqManagementProvider>();
    await provider.resetFilters();
    if (!mounted) return;
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted) return;
    if (!provider.hasViewPermission) return;
    await provider.fetchUtils(force: true);
    if (!mounted) return;
    if (provider.selectedCompanyId == null) return;
    await Future.wait([
      provider.fetchUtilsForCompany(provider.selectedCompanyId!),
      provider.fetchBoqHeaders(),
    ]);
  }

  Future<void> _openFormModal(
    BuildContext context, {
    required BoqFormMode mode,
    BoqHeaderListItem? existing,
  }) async {
    final provider = context.read<BoqManagementProvider>();

    final result = await showAppSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => BoqFormModal(
        mode: mode,
        // companies: provider.companies,
        existingItem: existing,
        selectedCompanyId: provider.selectedCompanyId!,
        // selectedCompanyId: provider.selectedCompanyId,
        statuses: provider.statuses,
        // initialProjects: provider.filterProjects,
        fetchDetail: mode == BoqFormMode.view && existing != null
            ? () => provider.fetchBoqHeaderById(existing.id)
            : null,
        fetchProjectsForCompany: provider.fetchProjectsForCompany,
        fetchProjectWorksForProject: provider.fetchProjectWorksForProject,
        previewCode: provider.previewBoqHeaderCode,
      ),
    );

    if (result == null || !context.mounted) return;

    if (mode == BoqFormMode.create) {
      await provider.createBoqHeader(data: result);
    } else if (mode == BoqFormMode.edit && existing != null) {
      await provider.updateBoqHeader(id: existing.id, data: result);
    }
  }

  void _openModelHistoryModal(BuildContext context) {
    showAppSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => const AuditHistoryModal(
        baseEndpoint: ApiEndpoints.boqHeaderModelHistory,
        fallbackModelName: 'BOQ Header',
      ),
    );
  }

  void _openHistoryByIdModal(BuildContext context, {required String id}) {
    showAppSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<BoqManagementProvider>(
        builder: (context, provider, _) {
          return AuditHistoryByIdModal(
            fetchAuditHistory: () =>
                provider.fetchHistoryById(id: id, force: true),
            title: 'BOQ History',
            moduleHeaderWidget: _boqHeaderHistoryHeader(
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

  Widget _boqHeaderHistoryHeader(BoqHeaderHistoryByIdData? response) {
    return Column(
      spacing: 4,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              response?.title ?? 'N/A',
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            if (response?.code != null && response!.code.isNotEmpty)
              GenericChip(label: response.code, color: AppTheme.primaryColor),
          ],
        ),
        Text(
          '${response?.projectName ?? 'N/A'} (${response?.projectCode ?? 'N/A'}) · ${response?.projectWorkName ?? 'N/A'}',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<BoqManagementProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<BoqManagementProvider>().clearSearch();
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
    _searchController.dispose();
    _searchDebounce?.cancel();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<BoqManagementProvider>();
    final displayedItems = provider.items;

    return AppShell(
      currentRoute: AppRoutes.boqManagement,
      endDrawer: _buildFilters(),
      floatingActionButton: provider.listStatus == DataUiStatus.loading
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
                          tooltip: 'View BOQ History',
                        ),
                      if (provider.hasCreatePermission)
                        ActionButton(
                          onPressed: () =>
                              _openFormModal(context, mode: BoqFormMode.create),
                          icon: Icons.add_rounded,
                          color: AppTheme.primaryColor,
                          tooltip: 'Create BOQ Header',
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
                  _openFormModal(context, mode: BoqFormMode.create),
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
                    title: 'BOQ Management',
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
                          hint: 'Search BOQ headers...',
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffix: _searchController.text.isNotEmpty
                              ? IconButton(
                                  tooltip: 'Clear',
                                  onPressed: _clearSearch,
                                  icon: const Icon(Icons.close_rounded),
                                )
                              : null,
                          suffixIcon: IconButton(
                            tooltip: 'BOQ Filters',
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
                          PermissionFeature.boqManagement,
                          PermissionAction.view,
                        ),
                      ),
                    ),
                  ] else if (provider.listStatus == DataUiStatus.loading ||
                      provider.utilsStatus == DataUiStatus.loading) ...[
                    const SliverFillRemaining(
                      child: GenericSkeletonLoader(
                        itemCount: 7,
                        itemHeight: 100,
                      ),
                    ),
                  ] else if (provider.listStatus == DataUiStatus.error) ...[
                    SliverFillRemaining(
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            provider.listError ?? 'Failed to load BOQ headers',
                          ),
                        ),
                      ),
                    ),
                  ] else if (provider.selectedCompanyId == null) ...[
                    _noCompanySelectedView(),
                  ] else if (provider.listStatus == DataUiStatus.empty ||
                      displayedItems.isEmpty) ...[
                    _noItemsView(),
                  ] else if (provider.listStatus == DataUiStatus.initial) ...[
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
    final provider = context.read<BoqManagementProvider>();
    final isFiltered =
        _searchController.text.isNotEmpty ||
        provider.selectedProjectCode != null ||
        provider.selectedProjectWorkId != null ||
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
                  onPressed: () =>
                      _openFormModal(context, mode: BoqFormMode.create),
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

  Widget _buildListView(List<BoqHeaderListItem> items) {
    return SliverMainAxisGroup(
      slivers: [
        SliverPadding(
          padding: const EdgeInsetsGeometry.only(bottom: 0),
          sliver: SliverList.builder(
            itemCount: items.length,
            itemBuilder: (context, index) {
              final item = items[index];
              return _BoqListTile(
                item: item,
                onNavigate: () =>
                    AppRoutes.navigatorKey.currentState?.pushNamed(
                      AppRoutes.boqItems,
                      arguments: {
                        'boqHeaderId': item.id,
                        'boqHeaderCode': item.code,
                        'companyId':
                            context
                                .read<BoqManagementProvider>()
                                .selectedCompanyId ??
                            '',
                      },
                    ),
                onView: () => _openFormModal(
                  context,
                  mode: BoqFormMode.view,
                  existing: item,
                ),
                onEdit: () => _openFormModal(
                  context,
                  mode: BoqFormMode.edit,
                  existing: item,
                ),
                onDelete: () {
                  showAppDialog(
                    context: context,
                    builder: (context) => DeleteDialog(
                      title: 'Delete BOQ Header',
                      subtitle:
                          'Are you sure you want to delete this BOQ header?',
                      content: Text(
                        '${item.title} (${item.code})',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      isIrreversible: true,
                      onDelete: () {
                        context.read<BoqManagementProvider>().deleteBoqHeader(
                          item.id,
                        );
                        if (!context.mounted) return;
                        Navigator.pop(context);
                      },
                    ),
                  );
                },
                onAuditHistory: () =>
                    _openHistoryByIdModal(context, id: item.id.toString()),
              );
            },
          ),
        ),
        PagedListFooter(list: context.read<BoqManagementProvider>().list),
      ],
    );
  }

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final filterWidth = constraints.maxWidth > 600
            ? 300.0
            : constraints.maxWidth;
        return Consumer<BoqManagementProvider>(
          builder: (context, provider, _) {
            final companyValues =
                provider.companies
                    .map((e) => e.companyName)
                    .where((e) => e.isNotEmpty)
                    .toList()
                  ..sort();
            final projectValues = provider.filterProjects
                .map((e) => '${e.projectName} (${e.projectCode})')
                .toList();
            final projectWorkValues = provider.filterProjectWorks
                .map((e) => '${e.projectWorkName} (${e.projectWorkId})')
                .toList();
            final statusValues = provider.statuses
                .map((s) => s.capitalize())
                .toList();

            final hasActiveFilters =
                provider.selectedProjectCode != null ||
                provider.selectedProjectWorkId != null ||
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

                  if (provider.utilsStatus == DataUiStatus.loading) ...[
                    const FiltersListSkeletonLoader(itemCount: 4),
                  ] else if (provider.utilsStatus == DataUiStatus.error) ...[
                    OutlinedErrorCard(
                      title: 'Filter Data Error',
                      message:
                          provider.utilsError ?? 'Failed to load filter data',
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
                        if (value == null) return;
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
                        selectedValue: provider.selectedProject != null
                            ? '${provider.selectedProject!.projectName} (${provider.selectedProject!.projectCode})'
                            : null,
                        values: projectValues,
                        onChanged: (value) {
                          if (value == null) {
                            provider.selectProject(null);
                            return;
                          }
                          final matches = provider.filterProjects
                              .where(
                                (p) =>
                                    '${p.projectName} (${p.projectCode})' ==
                                    value,
                              )
                              .toList();
                          provider.selectProject(
                            matches.isEmpty ? null : matches.first.projectCode,
                          );
                        },
                      ),

                      if (provider.selectedProjectCode != null) ...[
                        const SizedBox(height: 12),

                        SearchableDropdown(
                          isDense: false,
                          label: 'Project Work',
                          icon: Icons.work_outline_rounded,
                          width: filterWidth,
                          defaultValue: 'All Works',
                          selectedValue: provider.selectedProjectWork != null
                              ? '${provider.selectedProjectWork!.projectWorkName} (${provider.selectedProjectWork!.projectWorkId})'
                              : null,
                          values: projectWorkValues,
                          onChanged: (value) {
                            if (value == null) {
                              provider.selectProjectWork(null);
                              return;
                            }
                            final matches = provider.filterProjectWorks
                                .where(
                                  (w) =>
                                      '${w.projectWorkName} (${w.projectWorkId})' ==
                                      value,
                                )
                                .toList();
                            provider.selectProjectWork(
                              matches.isEmpty
                                  ? null
                                  : matches.first.projectWorkId,
                            );
                          },
                        ),
                      ],

                      const SizedBox(height: 12),

                      SearchableDropdown(
                        isDense: false,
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
                          final raw = provider.statuses.firstWhere(
                            (s) => s.capitalize() == value,
                            orElse: () => '',
                          );
                          provider.selectStatus(raw.isEmpty ? null : raw);
                        },
                      ),
                    ],
                  ],

                  const Divider(height: 40),

                  if (hasActiveFilters)
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: ElevatedButton(
                        onPressed: () => provider.resetFilters(),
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
}

// ─── List Tile ────────────────────────────────────────────────────────────────

class _BoqListTile extends StatelessWidget {
  final BoqHeaderListItem item;
  final VoidCallback? onNavigate;
  final VoidCallback onView;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onAuditHistory;

  const _BoqListTile({
    required this.item,
    this.onNavigate,
    required this.onView,
    required this.onEdit,
    required this.onDelete,
    required this.onAuditHistory,
  });

  Color _statusColor(String status) {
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
    final provider = context.read<BoqManagementProvider>();
    final statusColor = _statusColor(item.status);

    return InkWell(
      onTap: onNavigate ?? onView,
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: ListTile(
          contentPadding: const EdgeInsets.fromLTRB(10, 0, 0, 4),
          title: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 6),
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      // alignment: WrapAlignment.spaceBetween,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        GenericChip(
                          label: item.code,
                          color:
                              AppTheme.secondaryColor.toMaterialColor.shade700,
                        ),
                        SolidColorChip(
                          label: item.statusDisplay,
                          color: statusColor,
                          labelStyle: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                        ),
                        GenericChip(
                          label: 'v${item.version}',
                          color: Theme.of(context).brightness == Brightness.dark
                              ? Colors.white
                              : Colors.black,
                        ),
                      ],
                    ),

                    const SizedBox(height: 2),

                    Text(
                      item.title,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),

              PopupMenuButton(
                padding: EdgeInsets.zero,
                itemBuilder: (context) {
                  final menuItems = <PopupMenuEntry<dynamic>>[];

                  if (provider.hasViewPermission) {
                    menuItems.add(
                      PopupMenuItem(
                        onTap: () =>
                            WidgetsBinding.instance.addPostFrameCallback((_) {
                              if (!context.mounted) return;
                              onView();
                            }),
                        child: const Text('View Details'),
                      ),
                    );
                  }

                  if (provider.hasEditPermission) {
                    menuItems.add(
                      PopupMenuItem(
                        onTap: () =>
                            WidgetsBinding.instance.addPostFrameCallback((_) {
                              if (!context.mounted) return;
                              onEdit();
                            }),
                        child: const Text('Edit'),
                      ),
                    );
                  }

                  if (provider.hasAuditViewPermission) {
                    menuItems.add(
                      PopupMenuItem(
                        onTap: () =>
                            WidgetsBinding.instance.addPostFrameCallback((_) {
                              if (!context.mounted) return;
                              onAuditHistory();
                            }),
                        child: const Text('Audit History'),
                      ),
                    );
                  }

                  if (provider.hasDeletePermission) {
                    menuItems.add(
                      PopupMenuItem(
                        onTap: () =>
                            WidgetsBinding.instance.addPostFrameCallback((_) {
                              if (!context.mounted) return;
                              onDelete();
                            }),
                        child: const Text('Delete'),
                      ),
                    );
                  }

                  return menuItems;
                },
              ),
            ],
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(right: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: ShapeDecoration(
                    shape: RoundedSuperellipseBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    color: Colors.blueGrey.withAlpha(40),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 4,
                    children: [
                      TitleValueText(
                        title: 'Project:',
                        value: item.projectName,
                        // value: '${item.projectName} (${item.projectCode})',
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                      TitleValueText(
                        title: 'Work:',
                        value: item.projectWorkName,
                        // value: '${item.projectWorkName} (${item.projectWorkId})',
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                    ],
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

// ─── Form Modal ───────────────────────────────────────────────────────────────

enum BoqFormMode { create, edit, view, createFromWorkItem }

class BoqFormModal extends StatefulWidget {
  final BoqFormMode mode;
  // final List<BoqCompany> companies;
  final BoqHeaderListItem? existingItem;
  final String selectedCompanyId;
  final List<String>? statuses;
  // final List<BoqProject> initialProjects;
  final String? projectFromWorkItem;
  final String? projectWorkFromWorkItem;
  final Future<BoqHeaderDetail?> Function()? fetchDetail;
  final Future<List<BoqUtilsProjectModel>> Function(String companyId)
  fetchProjectsForCompany;
  final Future<List<BoqUtilsProjectWorkModel>> Function(
    String companyId,
    String projectCode,
  )
  fetchProjectWorksForProject;
  final Future<String?> Function({required Map<String, dynamic> data})
  previewCode;

  const BoqFormModal({
    super.key,
    required this.mode,
    // required this.companies,
    this.existingItem,
    required this.selectedCompanyId,
    this.statuses,
    // required this.initialProjects,
    this.projectFromWorkItem,
    this.projectWorkFromWorkItem,
    this.fetchDetail,
    required this.fetchProjectsForCompany,
    required this.fetchProjectWorksForProject,
    required this.previewCode,
  });

  @override
  State<BoqFormModal> createState() => _BoqFormModalState();
}

class _BoqFormModalState extends State<BoqFormModal> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _titleController = TextEditingController();

  // BoqCompany? _selectedCompany;
  BoqUtilsProjectModel? _selectedProject;
  BoqUtilsProjectWorkModel? _selectedProjectWork;
  String? _selectedStatus;

  List<BoqUtilsProjectModel> _availableProjects = const [];
  List<BoqUtilsProjectWorkModel> _availableProjectWorks = const [];

  bool _loadingProjects = false;
  bool _loadingProjectWorks = false;

  BoqHeaderDetail? _detail;
  bool _loadingDetail = true;

  String? _previewedCode;
  bool _loadingPreview = false;

  bool get _isCreate => widget.mode == BoqFormMode.create;
  bool get _isEdit => widget.mode == BoqFormMode.edit;
  bool get _isView => widget.mode == BoqFormMode.view;

  @override
  void initState() {
    super.initState();

    if (widget.existingItem != null) {
      _titleController.text = widget.existingItem!.title;
      _selectedStatus = widget.existingItem!.status;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final provider = context.read<BoqManagementProvider>();
      // if (_isCreate) {
      if (widget.mode == BoqFormMode.create) {
        _availableProjects = await provider.fetchProjectsForCompany(
          provider.selectedCompanyId!,
        );
        if (!mounted) return;
        setState(() {
          _loadingProjects = false;
        });
      }

      if (_isView && widget.fetchDetail != null) {
        setState(() {
          _loadingDetail = true;
        });
        final detail = await widget.fetchDetail!();
        if (!mounted) return;

        setState(() {
          _detail = detail;
          _loadingDetail = false;
        });
      }
    });

    // if (_isCreate) {
    //   _loadingDetail = true;
    //   final provider = context.read<BoqManagementProvider>();
    //   WidgetsBinding.instance.addPostFrameCallback((_) async {
    //     _availableProjects = await provider.fetchProjectsForCompany(provider.selectedCompanyId!);
    //     setState(() {
    //       _loadingDetail = false;
    //     });
    //   });
    //   // _availableProjects = widget.initialProjects;
    //
    //   // if (widget.selectedCompanyId != null) {
    //   //   try {
    //   //     _selectedCompany = widget.companies.firstWhere((c) => c.id == widget.selectedCompanyId);
    //   //   } catch (_) {
    //   //     if (widget.companies.isNotEmpty) _selectedCompany = widget.companies.first;
    //   //   }
    //   // } else if (widget.companies.isNotEmpty) {
    //   //   _selectedCompany = widget.companies.first;
    //   // }
    // }
    //
    // if (_isView && widget.fetchDetail != null) {
    //   _loadingDetail = true;
    //   WidgetsBinding.instance.addPostFrameCallback((_) async {
    //     final detail = await widget.fetchDetail!();
    //     if (!mounted) return;
    //     setState(() {
    //       _detail = detail;
    //       _loadingDetail = false;
    //     });
    //   });
    // }
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  // Future<void> _onCompanyChanged(BoqCompany? company) async {
  //   if (company == null) return;
  //   setState(() {
  //     _selectedCompany = company;
  //     _selectedProject = null;
  //     _selectedProjectWork = null;
  //     _availableProjects = const [];
  //     _availableProjectWorks = const [];
  //     _loadingProjects = true;
  //   });
  //
  //   final projects = await widget.fetchProjectsForCompany(company.id);
  //   if (!mounted) return;
  //   setState(() {
  //     _availableProjects = projects;
  //     _loadingProjects = false;
  //   });
  // }

  Future<void> _onProjectChanged(
    BoqUtilsProjectModel? project,
    String companyId,
  ) async {
    if (project == null) return;
    setState(() {
      _selectedProject = project;
      _selectedProjectWork = null;
      _availableProjectWorks = const [];
      _loadingProjectWorks = true;
    });
    //
    // if (_selectedCompany != null) {
    final works = await widget.fetchProjectWorksForProject(
      companyId,
      project.projectCode,
    );
    if (!mounted) return;
    setState(() {
      _availableProjectWorks = works;
      _loadingProjectWorks = false;
    });
    // }
  }

  Future<void> _fetchPreviewCode() async {
    if (widget.mode == BoqFormMode.createFromWorkItem) {
      if (widget.projectFromWorkItem == null ||
          widget.projectWorkFromWorkItem == null) {
        return;
      }
    } else if (_isCreate &&
        (_selectedProject == null ||
            _selectedProjectWork == null ||
            _titleController.text.trim().isEmpty)) {
      return;
    }

    setState(() => _loadingPreview = true);
    final code = await widget.previewCode(
      data: {
        'project': widget.mode == BoqFormMode.createFromWorkItem
            ? widget.projectFromWorkItem?.split('(').last.replaceAll(')', '')
            : _selectedProject!.projectCode,
        'project_work': widget.mode == BoqFormMode.createFromWorkItem
            ? widget.projectWorkFromWorkItem
                  ?.split('(')
                  .last
                  .replaceAll(')', '')
            : _selectedProjectWork!.projectWorkId,
        'title': _titleController.text.trim(),
      },
    );
    if (!mounted) return;
    setState(() {
      _previewedCode = code;
      _loadingPreview = false;
    });
  }

  String _modalTitle() => switch (widget.mode) {
    BoqFormMode.create => 'Create BOQ Header',
    BoqFormMode.createFromWorkItem => 'Create BOQ Header',
    BoqFormMode.edit => 'Edit BOQ Header',
    BoqFormMode.view => 'BOQ Header Details',
  };

  IconData _modalIcon() => switch (widget.mode) {
    BoqFormMode.create => Icons.add_circle_outline,
    BoqFormMode.createFromWorkItem => Icons.add_circle_outline,
    BoqFormMode.edit => Icons.edit_outlined,
    BoqFormMode.view => Icons.visibility_outlined,
  };

  bool get _canSubmit {
    if (_isCreate) {
      return
      // _selectedCompany != null &&
      _selectedProject != null &&
          _selectedProjectWork != null &&
          _titleController.text.trim().isNotEmpty;
    }
    if (_isEdit || widget.mode == BoqFormMode.createFromWorkItem) {
      return _titleController.text.trim().isNotEmpty;
    }
    return false;
  }

  Color _statusColor(String status) {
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
    // final companyLabels = widget.companies.map((e) => e.companyName).where((e) => e.isNotEmpty).toList()..sort();
    // final projectLabels = _availableProjects.map((e) => '${e.projectName} (${e.projectCode})').toList();
    // final projectWorkLabels = _availableProjectWorks.map((e) => '${e.projectWorkName} (${e.projectWorkId})').toList();
    // final statusLabels = widget.statuses.map((s) => _capitalise(s)).toList();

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
                    // Company
                    // SearchFilterDropdown(
                    //   isDense: false,
                    //   enabled: _isCreate,
                    //   label: 'Company',
                    //   isRequired: _isCreate,
                    //   icon: Icons.apartment_rounded,
                    //   defaultValue: _selectedCompany?.companyName ??
                    //       (widget.existingItem != null ? 'N/A' : 'Select Company'),
                    //   selectedValue: _isCreate ? _selectedCompany?.companyName : null,
                    //   values: _isCreate ? companyLabels : const [],
                    //   onChanged: (value) {
                    //     if (!_isCreate || value == null) return;
                    //     final matches = widget.companies.where((c) => c.companyName == value).toList();
                    //     if (matches.isEmpty) return;
                    //     _onCompanyChanged(matches.first);
                    //   },
                    // ),
                    //
                    // const SizedBox(height: 16),

                    // Project
                    if (_isView || _isEdit) ...[
                      SearchableDropdown(
                        isDense: false,
                        enabled: false,
                        label: 'Project',
                        icon: Icons.folder_outlined,
                        defaultValue: widget.existingItem != null
                            ? '${widget.existingItem!.projectName} (${widget.existingItem!.projectCode})'
                            : 'N/A',
                        selectedValue: null,
                        values: const [],
                        onChanged: (_) {},
                      ),
                    ] else if (widget.mode ==
                        BoqFormMode.createFromWorkItem) ...[
                      SearchableDropdown(
                        isDense: false,
                        enabled: false,
                        label: 'Project',
                        icon: Icons.folder_outlined,
                        defaultValue: widget.projectFromWorkItem != null
                            ? '${widget.projectFromWorkItem}'
                            : 'N/A',
                        selectedValue: null,
                        values: const [],
                        onChanged: (_) {},
                      ),
                    ] else ...[
                      SearchableDropdown(
                        isDense: false,
                        autoValidateMode:
                            AutovalidateMode.onUserInteractionIfError,
                        // enabled: _selectedCompany != null,
                        isLoading: _loadingProjects,
                        label: 'Project',
                        isRequired: true,
                        icon: Icons.folder_outlined,
                        defaultValue: 'Select Project',
                        selectedValue: _selectedProject != null
                            ? '${_selectedProject!.projectName} (${_selectedProject!.projectCode})'
                            : null,
                        values: _availableProjects
                            .map((e) => '${e.projectName} (${e.projectCode})')
                            .toList(),
                        validator: (value) => _selectedProject == null
                            ? 'This field is required'
                            : null,
                        onChanged: (value) {
                          if (value == null) {
                            setState(() {
                              _selectedProject = null;
                              _selectedProjectWork = null;
                            });
                            return;
                          }
                          final matches = _availableProjects
                              .where(
                                (p) =>
                                    '${p.projectName} (${p.projectCode})' ==
                                    value,
                              )
                              .toList();
                          if (matches.isEmpty) return;
                          _onProjectChanged(
                            matches.first,
                            widget.selectedCompanyId,
                          );
                        },
                      ),
                    ],

                    const SizedBox(height: 16),

                    // Project Work
                    if (_isView || _isEdit) ...[
                      SearchableDropdown(
                        isDense: false,
                        enabled: false,
                        label: 'Project Work',
                        icon: Icons.work_outline_rounded,
                        defaultValue: widget.existingItem != null
                            ? '${widget.existingItem!.projectWorkName} (${widget.existingItem!.projectWorkId})'
                            : 'N/A',
                        selectedValue: null,
                        values: const [],
                        onChanged: (_) {},
                      ),
                    ] else if (widget.mode ==
                        BoqFormMode.createFromWorkItem) ...[
                      SearchableDropdown(
                        isDense: false,
                        enabled: false,
                        label: 'Project Work',
                        icon: Icons.work_outline_rounded,
                        defaultValue: widget.projectWorkFromWorkItem != null
                            ? '${widget.projectWorkFromWorkItem}'
                            : 'N/A',
                        selectedValue: null,
                        values: const [],
                        onChanged: (_) {},
                      ),
                    ] else ...[
                      SearchableDropdown(
                        isDense: false,
                        autoValidateMode:
                            AutovalidateMode.onUserInteractionIfError,
                        isLoading: _loadingProjectWorks,
                        enabled: _selectedProject != null,
                        disabledHint: 'Select a project first',
                        label: 'Project Work',
                        isRequired: true,
                        icon: Icons.work_outline_rounded,
                        defaultValue: 'Select Project Work',
                        selectedValue: _selectedProjectWork != null
                            ? '${_selectedProjectWork!.projectWorkName} (${_selectedProjectWork!.projectWorkId})'
                            : null,
                        values: _availableProjectWorks
                            .map(
                              (e) =>
                                  '${e.projectWorkName} (${e.projectWorkId})',
                            )
                            .toList(),
                        validator: (value) => _selectedProjectWork == null
                            ? 'This field is required'
                            : null,
                        onChanged: (value) {
                          if (value == null) {
                            setState(() => _selectedProjectWork = null);
                            return;
                          }
                          final matches = _availableProjectWorks
                              .where(
                                (w) =>
                                    '${w.projectWorkName} (${w.projectWorkId})' ==
                                    value,
                              )
                              .toList();
                          if (matches.isEmpty) return;
                          setState(() => _selectedProjectWork = matches.first);
                          _fetchPreviewCode();
                        },
                      ),
                    ],

                    const SizedBox(height: 16),

                    // Title
                    CustomTextFormField(
                      controller: _titleController,
                      label: 'Title',
                      enabled: !_isView,
                      isRequired: !_isView,
                      hint: 'Enter BOQ header title',
                      onChanged: (_) => setState(() {}),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'This field is required';
                        }
                        return null;
                      },
                    ),

                    // Status (edit only)
                    if (_isEdit && widget.statuses != null) ...[
                      const SizedBox(height: 16),
                      SearchableDropdown(
                        isDense: false,
                        label: 'Status',
                        icon: Icons.flag_outlined,
                        isRequired: true,
                        defaultValue: _selectedStatus != null
                            ? (_selectedStatus!).capitalize()
                            : 'Select Status',
                        selectedValue: _selectedStatus != null
                            ? (_selectedStatus!).capitalize()
                            : null,
                        values: widget.statuses
                            ?.map((s) => (s).capitalize())
                            .toList(),
                        validator: (value) => _selectedStatus == null
                            ? 'This field is required'
                            : null,
                        onChanged: (value) {
                          if (value == null) return;
                          final raw = widget.statuses?.firstWhere(
                            (s) => (s).capitalize() == value,
                            orElse: () => '',
                          );
                          setState(
                            () => _selectedStatus = raw!.isEmpty ? null : raw,
                          );
                        },
                      ),
                    ],

                    // View: detail info
                    if (_isView) ...[
                      if (widget.existingItem != null) ...[
                        const SizedBox(height: 30),
                        TitleValueText(
                          title: 'Status: ',
                          widgetValue: SolidColorChip(
                            label: widget.existingItem!.statusDisplay,
                            color: _statusColor(widget.existingItem!.status),
                            labelStyle: Theme.of(context).textTheme.labelLarge
                                ?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      if (_loadingDetail) ...[
                        const Center(child: CircularProgressIndicator()),
                      ] else if (_detail != null) ...[
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(8),
                          decoration: ShapeDecoration(
                            shape: RoundedSuperellipseBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            color: Colors.blueGrey.withAlpha(40),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: 8,
                            children: [
                              if (_detail!.project != null) ...[
                                TitleValueText(
                                  title: 'Project Type:',
                                  value: _detail!.project!.projectType,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                                if (_detail!.project!.projectValue != null &&
                                    _detail!.project!.projectValue !=
                                        'None') ...[
                                  TitleValueText(
                                    title: 'Project Value:',
                                    value: _detail!.project!.projectValue!,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodySmall,
                                  ),
                                ],
                              ],
                              if (_detail!.projectWork != null) ...[
                                TitleValueText(
                                  title: 'Work Status:',
                                  value: _detail!.projectWork!.statusDisplay,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                                if (_detail!
                                        .projectWork!
                                        .expectedDeliveryDate !=
                                    null) ...[
                                  TitleValueText(
                                    title: 'Delivery Date:',
                                    value: _date(
                                      _detail!
                                          .projectWork!
                                          .expectedDeliveryDate!,
                                      'dd MMM yy, hh:mm a',
                                    ),
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodySmall,
                                  ),
                                ],
                              ],

                              TitleValueText(
                                title: 'Created:',
                                value: _date(
                                  _detail!.createdAt,
                                  'dd MMM yy, hh:mm a',
                                  local: true,
                                ),
                                style: Theme.of(context).textTheme.bodySmall,
                              ),

                              TitleValueText(
                                title: 'Updated:',
                                value: _date(
                                  _detail!.updatedAt,
                                  'dd MMM yy, hh:mm a',
                                  local: true,
                                ),
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],

                    // Note & preview code (create)
                    if (_isCreate ||
                        widget.mode == BoqFormMode.createFromWorkItem) ...[
                      const SizedBox(height: 16),
                      const InfoCard(
                        info:
                            'BOQ code is auto-generated by the system. Project and project work cannot be changed after creation.',
                      ),
                      const SizedBox(height: 16),
                      OutlinedButton(
                        onPressed: () {
                          if (_formKey.currentState?.validate() == true) {
                            _fetchPreviewCode();
                          }
                        },
                        child: const Text('Preview Code'),
                      ),
                      if (_loadingPreview) ...[
                        const SizedBox(height: 8),
                        const Center(child: CircularProgressIndicator()),
                      ] else if (_previewedCode != null) ...[
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: ShapeDecoration(
                            shape: RoundedSuperellipseBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            color: Colors.blueGrey.withAlpha(40),
                          ),
                          child: TitleValueText(
                            title: 'Preview Code:',
                            value: _previewedCode!,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ],

                    // Note (edit)
                    if (_isEdit) ...[
                      const SizedBox(height: 16),
                      const InfoCard(
                        info:
                            'BOQ code is auto-generated by the system. Project and project work cannot be changed after creation.',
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
                                  if (_isCreate)
                                    'project': _selectedProject!.projectCode,
                                  if (widget.mode ==
                                      BoqFormMode.createFromWorkItem)
                                    'project': widget.projectFromWorkItem
                                        ?.split('(')
                                        .last
                                        .replaceAll(')', ''),
                                  if (_isCreate)
                                    'project_work':
                                        _selectedProjectWork!.projectWorkId,
                                  if (widget.mode ==
                                      BoqFormMode.createFromWorkItem)
                                    'project_work': widget
                                        .projectWorkFromWorkItem
                                        ?.split('(')
                                        .last
                                        .replaceAll(')', ''),
                                  'title': _titleController.text.trim(),
                                  if (_isEdit && _selectedStatus != null)
                                    'status': _selectedStatus,
                                };
                                Navigator.pop(context, payload);
                              },
                        icon: const Icon(Icons.save_outlined),
                        label: Text(
                          _isEdit ? 'Save Changes' : 'Create BOQ Header',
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

/// [raw] in [format], or [raw] itself when it is not a date.
String _date(String raw, String format, {bool local = false}) {
  final parsed = DateTime.tryParse(raw);
  if (parsed == null) return raw.isEmpty ? '—' : raw;
  return dateFormat(format).format(local ? parsed.toLocal() : parsed);
}
