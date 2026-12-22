import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:nexora/providers/projectManagementProviders/projects_provider.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/app_shell.dart';
import 'package:nexora/utils/input_formatting.dart';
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
import '../../models/projectManagement/project/project_models.dart';
import '../../models/projectManagement/project/project_types_models.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/color_utils.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/info_cards.dart';
import '../../widgets/cards/outlined_cards.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';

class ProjectsScreen extends StatefulWidget {
  const ProjectsScreen({super.key});

  @override
  State<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends State<ProjectsScreen> {
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _companyFilterSearchController =
      TextEditingController();
  final TextEditingController _projectTypeFilterSearchController =
      TextEditingController();
  final TextEditingController _locationFilterSearchController =
      TextEditingController();
  final TextEditingController _managerFilterSearchController =
      TextEditingController();
  Timer? _searchDebounce;

  Future<void> _refresh(ProjectsProvider provider) async {
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted) return;
    if (!provider.hasViewPermission) return;
    await provider.fetchUtils(force: true);
    if (!mounted) return;
    if (provider.selectedCompanyId == null) return;
    await Future.wait([
      provider.fetchFilterUtilsForCompany(provider.selectedCompanyId!),
      provider.fetchProjects(),
    ]);
  }

  Future<void> _openFormModal(
    BuildContext context, {
    required ProjectFormMode mode,
    String? projectTypeId,
    ProjectListItem? existing,
  }) async {
    final provider = context.read<ProjectsProvider>();
    ProjectDetail? detail;

    if (mode == ProjectFormMode.edit && existing != null) {
      detail = await provider.fetchProjectById(
        projectCode: existing.projectCode,
      );
    }

    if (!context.mounted) return;
    final result = await showAppSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => ProjectFormModal(
        mode: mode,
        companies: provider.companies,
        existingItem: existing,
        existingDetail: detail,
        projectTypeId: projectTypeId,
        selectedCompanyId: provider.selectedCompanyId,
        fetchUtilsForCompanyAndLocation:
            provider.fetchUtilsForCompanyAndLocation,
      ),
    );

    if (result == null || !context.mounted) return;

    if (mode == ProjectFormMode.create) {
      await provider.createProject(data: result);
    } else if (mode == ProjectFormMode.edit && existing != null) {
      await provider.updateProject(
        projectCode: existing.projectCode,
        data: result,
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
        baseEndpoint: ApiEndpoints.projectsModelHistory,
        fallbackModelName: 'Project',
      ),
    );
  }

  void _openHistoryByIdModal(BuildContext context, {required String id}) {
    showAppSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<ProjectsProvider>(
        builder: (context, provider, _) {
          return AuditHistoryByIdModal(
            fetchAuditHistory: () => provider.fetchHistoryById(id: id),
            title: 'Projects History',
            moduleHeaderWidget: _projectHeader(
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

  Widget _projectHeader(ProjectHistoryByIdData? response) {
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
              response?.projectName ?? 'N/A',
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            if (response?.projectCode != null &&
                response!.projectCode.isNotEmpty)
              GenericChip(
                label: response.projectCode,
                color: AppTheme.primaryColor,
              ),
          ],
        ),
        if (response?.projectCode != null && response!.projectCode.isNotEmpty)
          Text(
            response.companyName,
            style: Theme.of(context).textTheme.bodySmall,
          ),
      ],
    );
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<ProjectsProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<ProjectsProvider>().clearSearch();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = context.read<ProjectsProvider>();
      final args =
          ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
      if (args != null) {
        if (args.containsKey('projectTypeId')) {
          provider.setSelectedProjectTypeId(args['projectTypeId'] as String);
        }
        if (args.containsKey('actions')) {
          final actions = args['actions'] as Map<String, dynamic>;
          for (var entry in actions.entries) {
            switch (entry.key) {
              case 'create':
                _openFormModal(
                  context,
                  mode: ProjectFormMode.create,
                  projectTypeId: entry.value,
                );
                break;
            }
          }
        }
      }
      _refresh(provider);
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _companyFilterSearchController.dispose();
    _projectTypeFilterSearchController.dispose();
    _locationFilterSearchController.dispose();
    _managerFilterSearchController.dispose();
    _searchDebounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ProjectsProvider>();
    final displayedProjects = provider.projects;

    return AppShell(
      currentRoute: AppRoutes.project,
      endDrawer: _buildFilters(),
      floatingActionButton: provider.projectsStatus == DataUiStatus.loading
          ? null
          : displayedProjects.isNotEmpty &&
                provider.projectsStatus == DataUiStatus.loaded
          ? provider.hasCreatePermission || provider.hasAuditViewModelPermission
                ? ExpandableFab(
                    children: [
                      if (provider.hasAuditViewModelPermission)
                        ActionButton(
                          onPressed: () => _openModelHistoryModal(context),
                          icon: Icons.history_rounded,
                          color: AppTheme.secondaryColor,
                          tooltip: 'View Project History',
                        ),
                      if (provider.hasCreatePermission)
                        ActionButton(
                          onPressed: () => _openFormModal(
                            context,
                            mode: ProjectFormMode.create,
                          ),
                          icon: Icons.add_rounded,
                          color: AppTheme.primaryColor,
                          tooltip: 'Create Project',
                        ),
                    ],
                  )
                : null
          : provider.hasCreatePermission
          ? FloatingActionButton(
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              onPressed: () =>
                  _openFormModal(context, mode: ProjectFormMode.create),
              tooltip: 'Create Project',
              child: const Icon(Icons.add_rounded),
            )
          : null,
      child: Builder(
        builder: (context) {
          return RefreshIndicator(
            onRefresh: () => _refresh(provider),
            child: InfiniteScroll(
              list: provider.list,
              child: CustomScrollView(
                slivers: [
                  CustomSliverAppBar(
                    floating: true,
                    pinned: true,
                    title: 'Projects',
                    subtitle: provider.selectedCompany?.name,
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
                          hint: 'Search projects...',
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffix: _searchController.text.isNotEmpty
                              ? IconButton(
                                  tooltip: 'Clear',
                                  onPressed: _clearSearch,
                                  icon: const Icon(Icons.close_rounded),
                                )
                              : null,
                          suffixIcon: IconButton(
                            tooltip: 'Project Filters',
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
                          PermissionFeature.project,
                          PermissionAction.view,
                        ),
                      ),
                    ),
                  ] else if (provider.projectsStatus == DataUiStatus.loading ||
                      provider.utilsStatus == DataUiStatus.loading) ...[
                    const SliverFillRemaining(
                      child: GenericSkeletonLoader(
                        itemCount: 7,
                        itemHeight: 90,
                      ),
                    ),
                  ] else if (provider.projectsStatus == DataUiStatus.error) ...[
                    SliverFillRemaining(
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            provider.listError ?? 'Failed to load projects',
                          ),
                        ),
                      ),
                    ),
                  ] else if (provider.selectedCompanyId == null) ...[
                    _noCompanySelectedView(),
                  ] else if (provider.projectsStatus == DataUiStatus.empty ||
                      displayedProjects.isEmpty) ...[
                    _noProjectsView(),
                  ] else if (provider.projectsStatus ==
                      DataUiStatus.initial) ...[
                    const SliverToBoxAdapter(child: SizedBox.shrink()),
                  ] else ...[
                    _buildListView(displayedProjects),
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
            'No Company Selected.\nSelect a company from filters to load projects.',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }

  Widget _noProjectsView() {
    final provider = context.read<ProjectsProvider>();
    final isFiltered =
        _searchController.text.isNotEmpty ||
        provider.selectedProjectTypeId != null ||
        provider.selectedLocationId != null ||
        provider.selectedManagerId != null;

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
                    : Icons.folder_open_rounded,
                size: 60,
              ),
              const SizedBox(height: 12),
              Text(
                isFiltered ? 'No Results Found' : 'No Projects Found',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                isFiltered
                    ? 'Try adjusting your search or filters.'
                    : 'No projects for the selected company. Create the first one.',
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              if (!isFiltered && provider.hasCreatePermission) ...[
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () =>
                      _openFormModal(context, mode: ProjectFormMode.create),
                  icon: const Icon(Icons.add),
                  label: const Text('Create Project'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildListView(List<ProjectListItem> items) {
    return SliverMainAxisGroup(
      slivers: [
        SliverPadding(
          padding: const EdgeInsetsGeometry.only(bottom: 0),
          sliver: SliverList.builder(
            itemCount: items.length,
            itemBuilder: (context, index) {
              final item = items[index];
              return _ProjectListTile(
                item: item,
                onProjectWorks: () =>
                    AppRoutes.navigatorKey.currentState?.pushNamed(
                      AppRoutes.projectWorks,
                      arguments: {
                        'projectCode': item.projectCode,
                        'companyId':
                            context
                                .read<ProjectsProvider>()
                                .selectedCompanyId ??
                            '',
                      },
                    ),
                onEdit: () => _openFormModal(
                  context,
                  mode: ProjectFormMode.edit,
                  existing: item,
                ),
                onDelete: () {
                  showAppDialog(
                    context: context,
                    builder: (context) => DeleteDialog(
                      title: 'Delete Project',
                      subtitle: 'Are you sure you want to delete this project?',
                      content: Text(
                        '${item.projectName} (${item.projectCode})',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      isIrreversible: true,
                      onDelete: () {
                        context.read<ProjectsProvider>().deleteProject(
                          projectCode: item.projectCode,
                        );
                        if (!context.mounted) return;
                        Navigator.pop(context);
                      },
                    ),
                  );
                },
                onAuditHistory: () =>
                    _openHistoryByIdModal(context, id: item.projectCode),
              );
            },
          ),
        ),
        PagedListFooter(list: context.read<ProjectsProvider>().list),
      ],
    );
  }

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final filterWidth = constraints.maxWidth > 600
            ? 300.0
            : constraints.maxWidth;
        return Consumer<ProjectsProvider>(
          builder: (context, provider, _) {
            final companyValues = provider.companies
                .map((e) => e.name)
                .where((e) => e.isNotEmpty)
                .toList(growable: false);
            final projectTypeValues = provider.filterProjectTypes
                .map((e) => e.typeName)
                .where((e) => e.isNotEmpty)
                .toList(growable: false);
            final locationValues = provider.filterLocations
                .map((e) => e.locationName)
                .where((e) => e.isNotEmpty)
                .toList(growable: false);
            final managerValues = provider.filterEmployees
                .map((e) => "${e.employeeFullName} (${e.employeeId})")
                .where((e) => e.isNotEmpty)
                .toList(growable: false);

            final hasActiveFilters =
                provider.selectedProjectTypeId != null ||
                provider.selectedLocationId != null ||
                provider.selectedManagerId != null;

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
                      isLoading:
                          provider.utilsStatus == DataUiStatus.loading &&
                          provider.companies.isEmpty,
                      label: 'Company',
                      icon: Icons.apartment_rounded,
                      width: filterWidth,
                      searchController: _companyFilterSearchController,
                      defaultValue: 'Select Company',
                      selectedValue: provider.selectedCompany?.name,
                      values: companyValues,
                      onChanged: (value) {
                        if (value == null) {
                          provider.selectCompany(null);
                          _companyFilterSearchController.clear();
                          return;
                        }
                        final matches = provider.companies
                            .where((c) => c.name == value)
                            .toList(growable: false);
                        provider.selectCompany(
                          matches.isEmpty ? null : matches.first.id,
                        );
                        _companyFilterSearchController.clear();
                      },
                    ),

                    if (provider.selectedCompanyId != null) ...[
                      const SizedBox(height: 12),

                      SearchableDropdown(
                        isDense: false,
                        isLoading:
                            provider.utilsStatus == DataUiStatus.loading &&
                            provider.filterProjectTypes.isEmpty,
                        label: 'Project Type',
                        icon: Icons.category_rounded,
                        width: filterWidth,
                        searchController: _projectTypeFilterSearchController,
                        defaultValue: 'All Types',
                        selectedValue: provider.selectedProjectType?.typeName,
                        values: projectTypeValues,
                        onChanged: (value) {
                          if (value == null) {
                            provider.selectProjectType(null);
                            _projectTypeFilterSearchController.clear();
                            return;
                          }
                          final matches = provider.filterProjectTypes
                              .where((t) => t.typeName == value)
                              .toList(growable: false);
                          provider.selectProjectType(
                            matches.isEmpty ? null : matches.first.id,
                          );
                          _projectTypeFilterSearchController.clear();
                        },
                      ),

                      const SizedBox(height: 12),

                      SearchableDropdown(
                        isDense: false,
                        isLoading:
                            provider.utilsStatus == DataUiStatus.loading &&
                            provider.filterLocations.isEmpty,
                        label: 'Location',
                        icon: Icons.location_on_rounded,
                        width: filterWidth,
                        searchController: _locationFilterSearchController,
                        defaultValue: 'All Locations',
                        selectedValue: provider.selectedLocation?.locationName,
                        values: locationValues,
                        onChanged: (value) {
                          if (value == null) {
                            provider.selectLocation(null);
                            _locationFilterSearchController.clear();
                            return;
                          }
                          final matches = provider.filterLocations
                              .where((l) => l.locationName == value)
                              .toList(growable: false);
                          provider.selectLocation(
                            matches.isEmpty ? null : matches.first.id,
                          );
                          _locationFilterSearchController.clear();
                        },
                      ),
                      // if (provider.selectedLocationId != null)
                      const SizedBox(height: 12),

                      SearchableDropdown(
                        isDense: false,
                        isLoading:
                            provider.utilsStatus == DataUiStatus.loading &&
                            provider.filterEmployees.isEmpty,
                        label: 'Manager',
                        icon: Icons.person_rounded,
                        width: filterWidth,
                        searchController: _managerFilterSearchController,
                        defaultValue: 'All Managers',
                        enabled: provider.selectedLocationId != null,
                        disabledHint: "Select a location first",
                        selectedValue: provider.selectedManager == null
                            ? null
                            : "${provider.selectedManager?.employeeFullName} (${provider.selectedManager?.employeeId})",
                        values: managerValues,
                        onChanged: (value) {
                          if (value == null) {
                            provider.selectManager(null);
                            _managerFilterSearchController.clear();
                            return;
                          }
                          final matches = provider.filterEmployees
                              .where(
                                (e) =>
                                    "${e.employeeFullName} (${e.employeeId})" ==
                                    value,
                              )
                              .toList(growable: false);
                          provider.selectManager(
                            matches.isEmpty ? null : matches.first.employeeId,
                          );
                          _managerFilterSearchController.clear();
                        },
                      ),
                    ],
                  ],

                  const Divider(height: 40),

                  if (hasActiveFilters)
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: ElevatedButton(
                        onPressed: () {
                          provider.resetFilters();
                          _projectTypeFilterSearchController.clear();
                          _locationFilterSearchController.clear();
                          _managerFilterSearchController.clear();
                        },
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

class _ProjectListTile extends StatelessWidget {
  final ProjectListItem item;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onAuditHistory;
  final VoidCallback onProjectWorks;

  const _ProjectListTile({
    required this.item,
    required this.onEdit,
    required this.onDelete,
    required this.onAuditHistory,
    required this.onProjectWorks,
  });

  @override
  Widget build(BuildContext context) {
    final provider = context.read<ProjectsProvider>();

    return InkWell(
      onTap: onProjectWorks,
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: ListTile(
          contentPadding: const EdgeInsets.fromLTRB(10, 4, 0, 4),
          title: Wrap(
            crossAxisAlignment: WrapCrossAlignment.start,
            spacing: 12,
            children: [
              GenericChip(
                label: item.projectCode,
                color: AppTheme.secondaryColor.toMaterialColor.shade700,
              ),

              Text(
                item.projectName,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
              ),
            ],
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 8),

              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: ShapeDecoration(
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  color: Theme.of(
                    context,
                  ).colorScheme.surfaceContainerHighest.withAlpha(127),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TitleValueText(
                      title: 'Type:',
                      value: item.projectTypeName,
                      style: Theme.of(context).textTheme.labelLarge,
                    ),

                    if (item.locationName != null) ...[
                      TitleValueText(
                        title: 'Location:',
                        value: item.locationName,
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                    ],
                    if (item.managerName != null) ...[
                      TitleValueText(
                        title: 'Manager:',
                        value: item.managerName,
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          trailing: PopupMenuButton(
            padding: EdgeInsets.zero,
            itemBuilder: (context) {
              final items = <PopupMenuEntry<dynamic>>[];

              items.add(
                PopupMenuItem(
                  onTap: () =>
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (!context.mounted) return;
                        onProjectWorks();
                      }),
                  child: const Text('Project Works'),
                ),
              );

              if (provider.hasAuditViewPermission) {
                items.add(
                  PopupMenuItem(
                    onTap: () =>
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (!context.mounted) return;
                          onAuditHistory();
                        }),
                    child: const Text('View Edit History'),
                  ),
                );
              }

              if (provider.hasEditPermission) {
                items.add(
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

              if (provider.hasDeletePermission) {
                items.add(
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

              return items;
            },
          ),
        ),
      ),
    );
  }
}

// ─── Form Modal ─────────────────────────────────────────────────────────────

enum ProjectFormMode { create, edit }

class ProjectFormModal extends StatefulWidget {
  final ProjectFormMode mode;
  final List<ProjectTypeUtilsCompanyModel> companies;
  final ProjectListItem? existingItem;
  final ProjectDetail? existingDetail;
  final String? selectedCompanyId;
  final String? projectTypeId;
  final Future<ProjectsUtilsModel?> Function({
    required String companyId,
    String? locationId,
  })
  fetchUtilsForCompanyAndLocation;

  const ProjectFormModal({
    super.key,
    required this.mode,
    required this.companies,
    this.existingItem,
    this.existingDetail,
    this.selectedCompanyId,
    this.projectTypeId,
    required this.fetchUtilsForCompanyAndLocation,
  });

  @override
  State<ProjectFormModal> createState() => _ProjectFormModalState();
}

class _ProjectFormModalState extends State<ProjectFormModal> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _projectNameController = TextEditingController();
  final TextEditingController _shortNameController = TextEditingController();
  final TextEditingController _projectValueController = TextEditingController();
  final TextEditingController _companySearchController =
      TextEditingController();
  final TextEditingController _projectTypeSearchController =
      TextEditingController();
  final TextEditingController _locationSearchController =
      TextEditingController();
  final TextEditingController _managerSearchController =
      TextEditingController();

  ProjectTypeUtilsCompanyModel? _selectedCompany;
  ProjectUtilsProjectType? _selectedProjectType;
  ProjectUtilsLocation? _selectedLocation;
  ProjectUtilsEmployee? _selectedManager;

  List<ProjectUtilsProjectType> _availableProjectTypes = const [];
  List<ProjectUtilsLocation> _availableLocations = const [];
  List<ProjectUtilsEmployee> _availableManagers = const [];

  bool _loadingUtils = false;

  bool get _isCreate => widget.mode == ProjectFormMode.create;
  bool get _isEdit => widget.mode == ProjectFormMode.edit;

  @override
  void initState() {
    super.initState();

    if (widget.existingDetail != null) {
      final detail = widget.existingDetail!;
      _projectNameController.text = detail.projectName;
      _shortNameController.text = detail.shortName ?? '';
      _projectValueController.text = detail.projectValue ?? '';
      // _selectedCompany = widget.companies.where((c) => c.id == detail.projectType.company.id).firstOrNull;
      _selectedCompany = detail.projectType.company;

      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        await _onCompanyChanged(_selectedCompany, isInitial: true);
        if (!mounted) return;

        setState(() {
          _selectedProjectType = _availableProjectTypes
              .where((t) => t.id == detail.projectType.id)
              .firstOrNull;
          _selectedLocation = _availableLocations
              .where((l) => l.id == detail.projectLocation?.id)
              .firstOrNull;
        });

        if (_selectedLocation != null) {
          await _onLocationChanged(_selectedLocation, isInitial: true);
          if (!mounted) return;
          setState(() {
            _selectedManager = _availableManagers
                .where((m) => m.employeeId == detail.manager?.employeeId)
                .firstOrNull;
          });
        }
      });
    } else if (widget.existingItem != null) {
      _projectNameController.text = widget.existingItem!.projectName;
      _shortNameController.text = widget.existingItem!.shortName ?? '';
      _projectValueController.text = widget.existingItem!.projectValue ?? '';
    }

    if (_isCreate) {
      // Pre-select company from filter selection
      if (widget.selectedCompanyId != null) {
        try {
          _selectedCompany = widget.companies.firstWhere(
            (c) => c.id == widget.selectedCompanyId,
          );
        } catch (_) {
          if (widget.companies.isNotEmpty) {
            _selectedCompany = widget.companies.first;
          }
        }
      } else if (widget.companies.isNotEmpty) {
        _selectedCompany = widget.companies.first;
      }

      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        await _onCompanyChanged(_selectedCompany);

        // Pre-select first project type if available
        if (widget.projectTypeId != null) {
          _selectedProjectType = _availableProjectTypes
              .where((t) => t.id == widget.projectTypeId)
              .firstOrNull;
        }
      });
    }
  }

  @override
  void dispose() {
    _projectNameController.dispose();
    _shortNameController.dispose();
    _projectValueController.dispose();
    _companySearchController.dispose();
    _projectTypeSearchController.dispose();
    _locationSearchController.dispose();
    _managerSearchController.dispose();
    super.dispose();
  }

  Future<void> _onCompanyChanged(
    ProjectTypeUtilsCompanyModel? company, {
    bool isInitial = false,
  }) async {
    if (company == null) return;
    setState(() {
      _selectedCompany = company;
      if (!isInitial) {
        _selectedProjectType = null;
        _selectedLocation = null;
        _selectedManager = null;
        _availableProjectTypes = const [];
        _availableLocations = const [];
        _availableManagers = const [];
      }
      _loadingUtils = true;
      _companySearchController.clear();
      _projectTypeSearchController.clear();
      _locationSearchController.clear();
      _managerSearchController.clear();
    });

    final utils = await widget.fetchUtilsForCompanyAndLocation(
      companyId: company.id,
    );
    if (!mounted) return;
    setState(() {
      _availableProjectTypes = utils?.projectTypes ?? [];
      _availableLocations = utils?.locations ?? [];
      _loadingUtils = false;
    });
  }

  Future<void> _onLocationChanged(
    ProjectUtilsLocation? location, {
    bool isInitial = false,
  }) async {
    if (_selectedCompany == null) return;
    setState(() {
      _selectedLocation = location;
      if (!isInitial) {
        _selectedManager = null;
        _availableManagers = const [];
      }
      _loadingUtils = true;
      _locationSearchController.clear();
      _managerSearchController.clear();
    });

    final utils = await widget.fetchUtilsForCompanyAndLocation(
      companyId: _selectedCompany!.id,
      locationId: location?.id,
    );
    if (!mounted) return;
    setState(() {
      _availableManagers = utils?.employees ?? [];
      _loadingUtils = false;
    });
  }

  String _modalTitle() {
    return switch (widget.mode) {
      ProjectFormMode.create => 'Create Project',
      ProjectFormMode.edit => 'Edit Project',
    };
  }

  IconData _modalIcon() {
    return switch (widget.mode) {
      ProjectFormMode.create => Icons.add_circle_outline,
      ProjectFormMode.edit => Icons.edit_outlined,
    };
  }

  bool get _canSubmit {
    if (_isCreate) {
      return _selectedCompany != null &&
          _selectedProjectType != null &&
          _projectNameController.text.trim().isNotEmpty;
    }
    if (_isEdit) return _projectNameController.text.trim().isNotEmpty;
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final companyLabels = widget.companies
        .map((e) => e.name)
        .where((e) => e.isNotEmpty)
        .toList(growable: false);
    final projectTypeLabels = _availableProjectTypes
        .map((e) => e.typeName)
        .where((e) => e.isNotEmpty)
        .toList(growable: false);
    final locationLabels = _availableLocations
        .map((e) => e.locationName)
        .where((e) => e.isNotEmpty)
        .toList(growable: false);
    final managerLabels = _availableManagers
        .map((e) => "${e.employeeFullName} (${e.employeeId})")
        .where((e) => e.isNotEmpty)
        .toList(growable: false);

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
                    // Company selector
                    SearchableDropdown(
                      isDense: false,
                      enabled: _isCreate,
                      searchController: _companySearchController,
                      label: 'Company',
                      isRequired: true,
                      icon: Icons.apartment_rounded,
                      defaultValue:
                          _selectedCompany?.name ??
                          (widget.existingItem?.companyName ??
                              'Select Company'),
                      selectedValue: _selectedCompany?.name,
                      values: companyLabels,
                      validator: (value) => _selectedCompany == null
                          ? 'This field is required'
                          : null,
                      onChanged: (value) {
                        if (!_isCreate || value == null || value.isEmpty) {
                          return;
                        }
                        final matches = widget.companies
                            .where((c) => c.name == value)
                            .toList(growable: false);
                        if (matches.isEmpty) return;
                        _onCompanyChanged(matches.first);
                      },
                    ),

                    if (_isCreate || _isEdit) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Company assignment cannot be changed after creation.',
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                    ],

                    // Project Type selector
                    if (_isCreate || _isEdit) ...[
                      const SizedBox(height: 16),

                      SearchableDropdown(
                        isDense: false,
                        enabled: _isCreate && _selectedCompany != null,
                        isLoading:
                            _loadingUtils && _availableProjectTypes.isEmpty,
                        searchController: _projectTypeSearchController,
                        label: 'Project Type',
                        isRequired: true,
                        icon: Icons.category_rounded,
                        defaultValue: 'Select Project Type',
                        selectedValue: _selectedProjectType?.typeName,
                        values: projectTypeLabels,
                        validator: (value) => _selectedProjectType == null
                            ? 'This field is required'
                            : null,
                        onChanged: (value) {
                          if (!_isCreate || value == null || value.isEmpty) {
                            setState(() {
                              _selectedProjectType = null;
                              _projectTypeSearchController.clear();
                            });
                            return;
                          }
                          final matches = _availableProjectTypes
                              .where((t) => t.typeName == value)
                              .toList(growable: false);
                          if (matches.isEmpty) return;
                          setState(() {
                            _selectedProjectType = matches.first;
                            _projectTypeSearchController.clear();
                          });
                        },
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Project type cannot be changed after creation.',
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                    ],

                    const SizedBox(height: 16),

                    // Project Name
                    CustomTextFormField(
                      controller: _projectNameController,
                      label: 'Project Name',
                      enabled: true,
                      isRequired: true,
                      hint: 'e.g: Dhaka Ring Road Phase 2',
                      onChanged: (_) => setState(() {}),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'This field is required';
                        }
                        return null;
                      },
                    ),

                    const SizedBox(height: 16),

                    // Short Name
                    CustomTextFormField(
                      controller: _shortNameController,
                      label: 'Short Name',
                      hint: 'e.g: DPR-P2',
                      onChanged: (_) => setState(() {}),
                    ),

                    const SizedBox(height: 16),

                    // Project Value
                    CustomTextFormField(
                      controller: _projectValueController,
                      label: 'Project Value',
                      hint: 'e.g: 5000000.00',
                      textInputType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: [
                        InputFormatting.toDecimalPlaces(decimalPlaces: 3),
                      ],
                      onChanged: (_) => setState(() {}),
                    ),

                    const SizedBox(height: 16),

                    // Location Selector
                    SearchableDropdown(
                      isDense: false,
                      enabled: _selectedCompany != null,
                      isLoading: _loadingUtils && _availableLocations.isEmpty,
                      searchController: _locationSearchController,
                      label: 'Location',
                      icon: Icons.location_on_rounded,
                      defaultValue: 'Select Location',
                      selectedValue: _selectedLocation?.locationName,
                      values: locationLabels,
                      onChanged: (value) {
                        if (value == null || value.isEmpty) {
                          _onLocationChanged(null);
                          return;
                        }
                        final matches = _availableLocations
                            .where((l) => l.locationName == value)
                            .toList(growable: false);
                        if (matches.isEmpty) return;
                        _onLocationChanged(matches.first);
                      },
                    ),

                    const SizedBox(height: 16),

                    // Manager Selector
                    SearchableDropdown(
                      isDense: false,
                      enabled: _selectedLocation != null,
                      isLoading: _loadingUtils && _availableManagers.isEmpty,
                      disabledHint: 'Select a location first',
                      searchController: _managerSearchController,
                      label: 'Manager',
                      icon: Icons.person_rounded,
                      defaultValue: 'Select Manager',
                      selectedValue: _selectedManager == null
                          ? null
                          : "${_selectedManager?.employeeFullName} (${_selectedManager?.employeeId})",
                      values: managerLabels,
                      onChanged: (value) {
                        if (value == null || value.isEmpty) {
                          setState(() {
                            _selectedManager = null;
                            _managerSearchController.clear();
                          });
                          return;
                        }
                        final matches = _availableManagers
                            .where(
                              (e) =>
                                  "${e.employeeFullName} (${e.employeeId})" ==
                                  value,
                            )
                            .toList(growable: false);
                        if (matches.isEmpty) return;
                        setState(() {
                          _selectedManager = matches.first;
                          _managerSearchController.clear();
                        });
                      },
                    ),

                    const SizedBox(height: 16),
                    const InfoCard(
                      info:
                          'Note: Project code is auto-generated by the system.',
                    ),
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
                      onPressed: !_canSubmit
                          ? null
                          : () {
                              final ok =
                                  _formKey.currentState?.validate() ?? true;
                              if (!ok) return;
                              final payload = <String, dynamic>{
                                if (_isCreate)
                                  'project_type': _selectedProjectType!.id,
                                'project_name': _projectNameController.text
                                    .trim(),
                                'short_name': _shortNameController.text.trim(),
                                'project_value': double.tryParse(
                                  _projectValueController.text.trim(),
                                ),
                                'project_location': _selectedLocation?.id,
                                'manager': _selectedManager?.employeeId,
                              };
                              Navigator.pop(context, payload);
                            },
                      icon: const Icon(Icons.save_outlined),
                      label: Text(_isEdit ? 'Save Changes' : 'Create Project'),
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
