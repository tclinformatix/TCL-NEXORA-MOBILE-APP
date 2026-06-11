import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nexora/providers/projectManagementProviders/projects_provider.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/app_shell.dart';
import 'package:nexora/widgets/dialogs/confirmation_dialogs.dart';
import 'package:nexora/widgets/filters/search_filter_dropdown.dart';
import 'package:nexora/widgets/general/chips.dart';
import 'package:nexora/widgets/general/custom_sliver_app_bar.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:nexora/widgets/general/modal_header_sliver_app_bar.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:nexora/widgets/general/pagination_navigation_widget.dart';
import 'package:nexora/widgets/general/text_item_display_widgets.dart';
import 'package:provider/provider.dart';

import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../models/permission_models.dart';
import '../../models/projectManagement/project/project_models.dart';
import '../../models/projectManagement/project/project_types_models.dart';
import '../../theme/app_theme.dart';
import '../../utils/color_utils.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/info_cards.dart';
import '../../widgets/cards/outlined_cards.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../../widgets/loaders/skeleton/filters_list_skeleton_loader.dart';

class ProjectsScreen extends StatefulWidget {
  const ProjectsScreen({super.key});

  @override
  State<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends State<ProjectsScreen> {
  final TextEditingController _jumpController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;

  Future<void> _refresh(ProjectsProvider provider) async {
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted) return;
    if (!provider.hasViewPermission) return;
    await provider.fetchUtils(force: true);
    if (!mounted) return;
    if (provider.selectedCompanyId == null) return;
    await Future.wait([
      provider.fetchUtilsForCompany(provider.selectedCompanyId!),
      provider.fetchProjects(),
    ]);
  }

  Future<void> _openFormModal(
    BuildContext context, {
    required ProjectFormMode mode,
    ProjectListItem? existing,
    String? projectCode,
  }) async {
    final provider = context.read<ProjectsProvider>();

    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => ProjectFormModal(
        mode: mode,
        companies: provider.companies,
        existingItem: existing,
        selectedCompanyId: provider.selectedCompanyId,
        initialProjectTypes: provider.filterProjectTypes,
        fetchDetail: mode == ProjectFormMode.view && projectCode != null
            ? () => provider.fetchProjectById(projectCode: projectCode)
            : null,
        fetchProjectTypesForCompany: provider.fetchProjectTypesForCompany,
      ),
    );

    if (result == null || !context.mounted) return;

    if (mode == ProjectFormMode.create) {
      await provider.createProject(data: result);
    } else if (mode == ProjectFormMode.edit && existing != null) {
      await provider.updateProject(
        projectCode: existing.projectCode,
        projectName: result['project_name'] as String,
        originalProjectName: existing.projectName,
      );
    }
  }

  void _openModelHistoryModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<ProjectsProvider>(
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

  void _openHistoryByIdModal(BuildContext context, {required String id}) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<ProjectsProvider>(
        builder: (context, provider, _) {
          return AuditHistoryByIdModal(
            fetchAuditHistory: () => provider.fetchHistoryById(id: id),
            title: 'Projects History',
            moduleHeaderWidget: _projectHeader(provider.historyById?.moduleData),
            data: provider.historyById,
            status: provider.historyByIdStatus,
            error: provider.historyByIdError,
          );
        }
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
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            if (response?.projectCode != null && response!.projectCode.isNotEmpty)
              GenericChip(label: response.projectCode, color: AppTheme.primaryColor),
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
      final args = ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
      if (args != null) {
        if (args.containsKey('projectTypeId')) {
          provider.setSelectedProjectTypeId(args['projectTypeId'] as String);
        }
        if (args.containsKey('actions')) {
          final actions = args['actions'] as Map<String, dynamic>;
          for (var entry in actions.entries) {
            switch (entry.key) {
              case 'open-create-modal':
                _openFormModal(context, mode: ProjectFormMode.create);
                break;
              case 'open-view-modal':
                _openFormModal(context, mode: ProjectFormMode.view, projectCode: entry.value);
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
    _jumpController.dispose();
    _searchController.dispose();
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
      bottomNavBar: displayedProjects.isNotEmpty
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
              isLoading: provider.projectsStatus == DataUiStatus.loading,
              jumpController: _jumpController,
            )
          : null,
      floatingActionButton: provider.projectsStatus == DataUiStatus.loading
          ? null
          : displayedProjects.isNotEmpty && provider.projectsStatus == DataUiStatus.loaded
              ? provider.hasCreatePermission || provider.hasAuditViewModelPermission
                  ? ExpandableFab(
                      distance: 112,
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
                            onPressed: () => _openFormModal(context, mode: ProjectFormMode.create),
                            icon: Icons.add_rounded,
                            color: AppTheme.primaryColor,
                            tooltip: 'Create Project',
                          ),
                      ],
                    )
                  : null
              : provider.hasCreatePermission
                  ? FloatingActionButton(
                      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
                      onPressed: () => _openFormModal(context, mode: ProjectFormMode.create),
                      tooltip: 'Create Project',
                      child: const Icon(Icons.add_rounded),
                    )
                  : null,
      child: Builder(
        builder: (context) {
          return RefreshIndicator(
            onRefresh: () => _refresh(provider),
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
                      padding: const EdgeInsets.only(left: 16, right: 16, bottom: 8, top: 6),
                      child: CustomTextFormField(
                        controller: _searchController,
                        hint: 'Search projects...',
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
                      tooltip: 'Project Filters',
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
                        PermissionFeature.project,
                        PermissionAction.view,
                      ),
                    ),
                  ),
                ] else if (provider.projectsStatus == DataUiStatus.loading || provider.utilsStatus == DataUiStatus.loading) ...[
                  const SliverFillRemaining(child: GenericSkeletonLoader(itemCount: 7, itemHeight: 90)),
                ] else if (provider.projectsStatus == DataUiStatus.error) ...[
                  SliverFillRemaining(
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(provider.listError ?? 'Failed to load projects'),
                      ),
                    ),
                  ),
                ] else if (provider.selectedCompanyId == null) ...[
                  _noCompanySelectedView(),
                ] else if (provider.projectsStatus == DataUiStatus.empty || displayedProjects.isEmpty) ...[
                  _noProjectsView(),
                ] else if (provider.projectsStatus == DataUiStatus.initial) ...[
                  const SliverToBoxAdapter(child: SizedBox.shrink()),
                ] else ...[
                  _buildListView(displayedProjects),
                ],
              ],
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
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }

  Widget _noProjectsView() {
    final provider = context.read<ProjectsProvider>();
    final isFiltered = _searchController.text.isNotEmpty ||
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
              Icon(isFiltered ? Icons.search_off_rounded : Icons.folder_open_rounded, size: 60),
              const SizedBox(height: 12),
              Text(
                isFiltered ? 'No Results Found' : 'No Projects Found',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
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
                  onPressed: () => _openFormModal(context, mode: ProjectFormMode.create),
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
    return SliverPadding(
      padding: const EdgeInsetsGeometry.only(bottom: 64),
      sliver: SliverList.builder(
        itemCount: items.length,
        itemBuilder: (context, index) {
          final item = items[index];
          return _ProjectListTile(
            item: item,
            onProjectWorks: () => AppRoutes.navigatorKey.currentState?.pushNamed(
              AppRoutes.projectWorks,
              arguments: {
                'projectCode': item.projectCode,
                'companyId': context.read<ProjectsProvider>().selectedCompanyId ?? '',
              },
            ),
            onView: () => _openFormModal(context, mode: ProjectFormMode.view, projectCode: item.projectCode),
            onEdit: () => _openFormModal(context, mode: ProjectFormMode.edit, existing: item),
            onDelete: () {
              showDialog(
                context: context,
                builder: (context) => DeleteDialog(
                  title: 'Delete Project',
                  subtitle: 'Are you sure you want to delete this project?',
                  content: Text(
                    '${item.projectName} (${item.projectCode})',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  isIrreversible: true,
                  onDelete: () {
                    context.read<ProjectsProvider>().deleteProject(projectCode: item.projectCode);
                    if (!context.mounted) return;
                    Navigator.pop(context);
                  },
                ),
              );
            },
            onAuditHistory: () => _openHistoryByIdModal(context, id: item.projectCode),
          );
        },
      ),
    );
  }

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final filterWidth = constraints.maxWidth > 600 ? 300.0 : constraints.maxWidth;
        return Consumer<ProjectsProvider>(
          builder: (context, provider, _) {
            final companyValues = provider.companies.map((e) => e.name).where((e) => e.isNotEmpty).toList()..sort();
            final projectTypeValues = provider.filterProjectTypes.map((e) => e.typeName).where((e) => e.isNotEmpty).toList()..sort();
            final locationValues = provider.filterLocations.map((e) => e.locationName).where((e) => e.isNotEmpty).toList()..sort();
            final managerValues = provider.filterEmployees.map((e) => e.employeeFullName).where((e) => e.isNotEmpty).toList()..sort();

            final hasActiveFilters = provider.selectedProjectTypeId != null ||
                provider.selectedLocationId != null ||
                provider.selectedManagerId != null;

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
                    const FiltersListSkeletonLoader(itemCount: 4),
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
                      selectedValue: provider.selectedCompany?.name,
                      values: companyValues,
                      onChanged: (value) {
                        if (value == null) return;
                        final matches = provider.companies.where((c) => c.name == value).toList();
                        provider.selectCompany(matches.isEmpty ? null : matches.first.id);
                      },
                    ),
                    if (provider.selectedCompanyId != null) ...[
                      const SizedBox(height: 12),

                      SearchFilterDropdown(
                        isDense: false,
                        label: 'Project Type',
                        icon: Icons.category_rounded,
                        width: filterWidth,
                        defaultValue: 'All Types',
                        selectedValue: provider.selectedProjectType?.typeName,
                        values: projectTypeValues,
                        onChanged: (value) {
                          if (value == null) {
                            provider.selectProjectType(null);
                            return;
                          }
                          final matches = provider.filterProjectTypes.where((t) => t.typeName == value).toList();
                          provider.selectProjectType(matches.isEmpty ? null : matches.first.id);
                        },
                      ),

                      const SizedBox(height: 12),

                      SearchFilterDropdown(
                        isDense: false,
                        label: 'Location',
                        icon: Icons.location_on_rounded,
                        width: filterWidth,
                        defaultValue: 'All Locations',
                        selectedValue: provider.selectedLocation?.locationName,
                        values: locationValues,
                        onChanged: (value) {
                          if (value == null) {
                            provider.selectLocation(null);
                            return;
                          }
                          final matches = provider.filterLocations.where((l) => l.locationName == value).toList();
                          provider.selectLocation(matches.isEmpty ? null : matches.first.id);
                        },
                      ),
                      // if (provider.selectedLocationId != null)
                      const SizedBox(height: 12),

                      SearchFilterDropdown(
                          isDense: false,
                          label: 'Manager',
                          icon: Icons.person_rounded,
                          width: filterWidth,
                          defaultValue: 'All Managers',
                          enabled: provider.selectedLocationId != null,
                          disabledHint: "Select a location first",
                          selectedValue: provider.selectedManager?.employeeFullName,
                          values: managerValues,
                          onChanged: (value) {
                            if (value == null) {
                              provider.selectManager(null);
                              return;
                            }
                            final matches = provider.filterEmployees.where((e) => e.employeeFullName == value).toList();
                            provider.selectManager(matches.isEmpty ? null : matches.first.employeeId);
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
  final VoidCallback onView;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onAuditHistory;
  final VoidCallback onProjectWorks;

  const _ProjectListTile({
    required this.item,
    required this.onView,
    required this.onEdit,
    required this.onDelete,
    required this.onAuditHistory,
    required this.onProjectWorks,
  });

  @override
  Widget build(BuildContext context) {
    final provider = context.read<ProjectsProvider>();

    return InkWell(
      onTap: onView,
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: ListTile(
          contentPadding: const EdgeInsets.fromLTRB(12, 8, 0, 8),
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
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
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
                    shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(8)),
                    color: Theme.of(context).colorScheme.surfaceContainerHighest.withAlpha(127)
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TitleValueText(
                      title: 'Type:',
                      value: item.projectTypeName,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),

                    if (item.locationName != null)...[
                      TitleValueText(
                        title: 'Location:',
                        value: item.locationName,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                    if (item.managerName != null)...[
                      TitleValueText(
                        title: 'Manager:',
                        value: item.managerName,
                        style: Theme.of(context).textTheme.bodySmall,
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

              items.add(PopupMenuItem(
                onTap: () => WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (!context.mounted) return;
                  onProjectWorks();
                }),
                child: const Text('Project Works'),
              ));

              if (provider.hasViewPermission) {
                items.add(PopupMenuItem(
                  onTap: () => WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (!context.mounted) return;
                    onView();
                  }),
                  child: const Text('View Details'),
                ));
              }

              if (provider.hasAuditViewPermission) {
                items.add(PopupMenuItem(
                  onTap: () => WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (!context.mounted) return;
                    onAuditHistory();
                  }),
                  child: const Text('View Edit History'),
                ));
              }

              if (provider.hasEditPermission) {
                items.add(PopupMenuItem(
                  onTap: () => WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (!context.mounted) return;
                    onEdit();
                  }),
                  child: const Text('Edit'),
                ));
              }

              if (provider.hasDeletePermission) {
                items.add(PopupMenuItem(
                  onTap: () => WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (!context.mounted) return;
                    onDelete();
                  }),
                  child: const Text('Delete'),
                ));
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

enum ProjectFormMode { create, edit, view }

class ProjectFormModal extends StatefulWidget {
  final ProjectFormMode mode;
  final List<ProjectTypeUtilsCompanyModel> companies;
  final ProjectListItem? existingItem;
  final String? selectedCompanyId;
  final List<ProjectUtilsProjectType> initialProjectTypes;
  final Future<ProjectDetail?> Function()? fetchDetail;
  final Future<List<ProjectUtilsProjectType>> Function(String companyId) fetchProjectTypesForCompany;

  const ProjectFormModal({
    super.key,
    required this.mode,
    required this.companies,
    this.existingItem,
    this.selectedCompanyId,
    required this.initialProjectTypes,
    this.fetchDetail,
    required this.fetchProjectTypesForCompany,
  });

  @override
  State<ProjectFormModal> createState() => _ProjectFormModalState();
}

class _ProjectFormModalState extends State<ProjectFormModal> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _projectNameController = TextEditingController();

  ProjectTypeUtilsCompanyModel? _selectedCompany;
  ProjectUtilsProjectType? _selectedProjectType;
  List<ProjectUtilsProjectType> _availableProjectTypes = const [];
  bool _loadingProjectTypes = false;

  ProjectDetail? _detail;
  bool _loadingDetail = false;

  bool get _isCreate => widget.mode == ProjectFormMode.create;
  bool get _isEdit => widget.mode == ProjectFormMode.edit;
  bool get _isView => widget.mode == ProjectFormMode.view;

  @override
  void initState() {
    super.initState();

    if (widget.existingItem != null) {
      _projectNameController.text = widget.existingItem!.projectName;
    }

    if (_isCreate) {
      _availableProjectTypes = widget.initialProjectTypes;

      // Pre-select company from filter selection
      if (widget.selectedCompanyId != null) {
        try {
          _selectedCompany = widget.companies.firstWhere((c) => c.id == widget.selectedCompanyId);
        } catch (_) {
          if (widget.companies.isNotEmpty) _selectedCompany = widget.companies.first;
        }
      } else if (widget.companies.isNotEmpty) {
        _selectedCompany = widget.companies.first;
      }

      // Pre-select first project type if available
      if (_availableProjectTypes.isNotEmpty) {
        _selectedProjectType = _availableProjectTypes.first;
      }
    }

    if (_isView && widget.fetchDetail != null) {
      _loadingDetail = true;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        final detail = await widget.fetchDetail!();
        if (!mounted) return;
        setState(() {
          _detail = detail;
          _loadingDetail = false;
        });
      });
    }
  }

  @override
  void dispose() {
    _projectNameController.dispose();
    super.dispose();
  }

  Future<void> _onCompanyChanged(ProjectTypeUtilsCompanyModel? company) async {
    if (company == null) return;
    setState(() {
      _selectedCompany = company;
      _selectedProjectType = null;
      _availableProjectTypes = const [];
      _loadingProjectTypes = true;
    });

    final types = await widget.fetchProjectTypesForCompany(company.id);
    if (!mounted) return;
    setState(() {
      _availableProjectTypes = types;
      _selectedProjectType = types.isNotEmpty ? types.first : null;
      _loadingProjectTypes = false;
    });
  }

  String _modalTitle() {
    return switch (widget.mode) {
      ProjectFormMode.create => 'Create Project',
      ProjectFormMode.edit => 'Edit Project',
      ProjectFormMode.view => 'Project Details',
    };
  }

  IconData _modalIcon() {
    return switch (widget.mode) {
      ProjectFormMode.create => Icons.add_circle_outline,
      ProjectFormMode.edit => Icons.edit_outlined,
      ProjectFormMode.view => Icons.visibility_outlined,
    };
  }

  bool get _canSubmit {
    if (_isCreate) return _selectedCompany != null && _selectedProjectType != null && _projectNameController.text.trim().isNotEmpty;
    if (_isEdit) return _projectNameController.text.trim().isNotEmpty;
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final companyLabels = widget.companies.map((e) => e.name).where((e) => e.isNotEmpty).toList()..sort();
    final projectTypeLabels = _availableProjectTypes.map((e) => e.typeName).where((e) => e.isNotEmpty).toList()..sort();

    return SafeArea(
      child: Padding(
        padding: const EdgeInsetsGeometry.symmetric(horizontal: 16, vertical: 8),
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
                    SearchFilterDropdown(
                      isDense: false,
                      enabled: _isCreate,
                      label: 'Company',
                      isRequired: !_isView,
                      icon: Icons.apartment_rounded,
                      defaultValue: _selectedCompany?.name ?? (widget.existingItem?.companyName ?? 'Select Company'),
                      selectedValue: _isCreate ? _selectedCompany?.name : null,
                      values: _isCreate ? companyLabels : const [],
                      validator: !_isCreate ? null : (value) => _selectedCompany == null ? 'This field is required' : null,
                      onChanged: (value) {
                        if (!_isCreate || value == null || value.isEmpty) return;
                        final matches = widget.companies.where((c) => c.name == value).toList();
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

                    const SizedBox(height: 16),

                    // Project Type selector
                    if (_isView) ...[
                      SearchFilterDropdown(
                        isDense: false,
                        enabled: false,
                        label: 'Project Type',
                        icon: Icons.category_rounded,
                        defaultValue: widget.existingItem?.projectTypeName ?? 'N/A',
                        selectedValue: null,
                        values: const [],
                        onChanged: (_) {},
                      ),
                    ] else if (_isCreate) ...[
                      if (_loadingProjectTypes)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 12),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      else
                        SearchFilterDropdown(
                          isDense: false,
                          enabled: _selectedCompany != null,
                          label: 'Project Type',
                          isRequired: true,
                          icon: Icons.category_rounded,
                          defaultValue: _selectedProjectType?.typeName ?? 'Select Project Type',
                          selectedValue: _selectedProjectType?.typeName,
                          values: projectTypeLabels,
                          validator: (value) => _selectedProjectType == null ? 'This field is required' : null,
                          onChanged: (value) {
                            if (value == null || value.isEmpty) return;
                            final matches = _availableProjectTypes.where((t) => t.typeName == value).toList();
                            if (matches.isEmpty) return;
                            setState(() => _selectedProjectType = matches.first);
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
                      enabled: !_isView,
                      isRequired: true,
                      hint: 'Enter project name',
                      onChanged: (_) => setState(() {}),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) return 'This field is required';
                        return null;
                      },
                    ),

                    if (!_isView) ...[
                      const SizedBox(height: 16),
                      const InfoCard(
                        info: 'Note: Project code is auto-generated by the system.',
                      ),
                    ],

                    // View mode — project details
                    if (_isView) ...[
                      const SizedBox(height: 16),
                      if (widget.existingItem?.projectValue != null && widget.existingItem!.projectValue!.isNotEmpty)...[
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: TitleValueText(
                            title: 'Project Value:',
                            value: widget.existingItem!.projectValue!,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                      ],
                      if (widget.existingItem?.locationName != null)...[
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: IconLeadingRow(
                            icon: Icons.location_on_rounded,
                            textChild: widget.existingItem!.locationName!,
                          ),
                        ),
                      ],
                      if (widget.existingItem?.managerName != null)...[
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: IconLeadingRow(
                            icon: Icons.person_rounded,
                            textChild: widget.existingItem!.managerName!,
                          ),
                        ),
                      ],

                      const SizedBox(height: 12),

                      // Works section
                      Row(
                        children: [
                          Expanded(
                            child: RichText(
                              text: TextSpan(
                                children: [
                                  TextSpan(
                                    text: 'Works',
                                    style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                                  ),
                                  if (_detail != null && _detail!.works.isNotEmpty)
                                    WidgetSpan(
                                      alignment: PlaceholderAlignment.middle,
                                      child: Padding(
                                        padding: const EdgeInsets.only(left: 8),
                                        child: GenericChip(
                                          label: _detail!.works.length.toString(),
                                          color: AppTheme.primaryColor.toMaterialColor.shade700,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),

                          if (_detail != null && _detail!.works.isNotEmpty)...[
                            TextButton(
                              onPressed: () {
                                AppRoutes.navigatorKey.currentState?.pushNamed(
                                  AppRoutes.projectWorks,
                                  arguments: {
                                    'projectCode': _detail?.projectCode,
                                    'companyId': context.read<ProjectsProvider>().selectedCompanyId ?? '',
                                  },
                                );
                              },
                              style: TextButton.styleFrom(
                                visualDensity: VisualDensity.standard,
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                              ),
                              child: const Text('View Works'),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 8),

                      if (_loadingDetail)
                        const Center(
                          child: Padding(
                            padding: EdgeInsets.all(16),
                            child: CircularProgressIndicator(),
                          ),
                        )
                      else if (_detail != null && _detail!.works.isNotEmpty) ...[
                        // Statistics row
                        if (_detail!.statistics != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: _detail!.statistics!.statusBreakdown.entries
                                  .where((e) => e.value > 0)
                                  .map((e) => GenericChip(
                                        label: '${e.key.replaceAll('_', ' ').toUpperCase()}: ${e.value}',
                                        color: _workStatusColor(e.key),
                                      ))
                                  .toList(),
                            ),
                          ),

                        ..._detail!.works.map((work) => Card(
                              elevation: 0,
                              shape: RoundedSuperellipseBorder(
                                borderRadius: BorderRadius.circular(12),
                                side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
                              ),
                              margin: const EdgeInsets.only(bottom: 8),
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            work.projectWorkName,
                                            style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
                                          ),
                                        ),
                                        GenericChip(
                                          label: work.projectWorkStatus.replaceAll('_', ' '),
                                          color: _workStatusColor(work.projectWorkStatus),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    TitleValueText(
                                      title: 'ID:',
                                      value: work.projectWorkId,
                                      style: Theme.of(context).textTheme.bodySmall,
                                    ),
                                    if (work.expectedDeliveryDate != null) ...[
                                      const SizedBox(height: 2),
                                      TitleValueText(
                                        title: 'Due:',
                                        value: work.expectedDeliveryDate!,
                                        style: Theme.of(context).textTheme.bodySmall,
                                      ),
                                    ],

                                    const SizedBox(height: 2),
                                    Align(
                                      alignment: AlignmentGeometry.centerRight,
                                      child: TitleValueText(
                                        title: 'Created:',
                                        value: work.createdAt,
                                        style: Theme.of(context).textTheme.bodySmall,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )),
                      ] else
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
                          decoration: ShapeDecoration(
                            shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(12)),
                            color: Colors.grey.withAlpha(Theme.of(context).brightness == Brightness.light ? 80 : 30),
                          ),
                          child: Column(
                            children: [
                              const Icon(Icons.upcoming_outlined, size: 48),
                              const SizedBox(height: 12),
                              Text(
                                'No works assigned to this project yet.',
                                style: Theme.of(context).textTheme.bodySmall,
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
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
                                final ok = _formKey.currentState?.validate() ?? true;
                                if (!ok) return;
                                final payload = <String, dynamic>{
                                  if (_isCreate) 'project_type': _selectedProjectType!.id,
                                  'project_name': _projectNameController.text.trim(),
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

  Color _workStatusColor(String status) {
    return switch (status.toLowerCase()) {
      'completed' || 'closed' => Colors.green,
      'in_progress' => AppTheme.primaryColor.toMaterialColor.shade700,
      'delayed' => AppTheme.secondaryColor.toMaterialColor.shade700,
      'cancelled' => AppTheme.dangerColor,
      'paused' => Colors.purple,
      'planned' => Colors.teal,
      _ => Colors.orange,
    };
  }
}
