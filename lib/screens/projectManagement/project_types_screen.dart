import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:nexora/providers/projectManagementProviders/project_types_provider.dart';
import 'package:nexora/routes/app_navigation.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/app_shell.dart';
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
import '../../widgets/loaders/skeleton/filters_list_skeleton_loader.dart';

class ProjectTypesScreen extends StatefulWidget {
  const ProjectTypesScreen({super.key});

  @override
  State<ProjectTypesScreen> createState() => _ProjectTypesScreenState();
}

class _ProjectTypesScreenState extends State<ProjectTypesScreen> {
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;

  Future<void> _refresh() async {
    final provider = context.read<ProjectTypesProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted) return;
    if (!provider.hasViewPermission) return;
    await provider.fetchUtils(force: true);
    if (!mounted) return;
    if (provider.selectedCompanyId == null) return;
    await provider.fetchProjectTypes();
  }

  Future<void> _openFormModal(
    BuildContext context, {
    required ProjectTypeFormMode mode,
    ProjectTypeListItem? existing,
  }) async {
    final provider = context.read<ProjectTypesProvider>();

    final result = await showAppSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => ProjectTypeFormModal(
        mode: mode,
        companies: provider.companies,
        existingItem: existing,
        selectedCompanyId: provider.selectedCompanyId,
        fetchDetail: mode == ProjectTypeFormMode.view && existing != null
            ? () => provider.fetchProjectTypeById(id: existing.id)
            : null,
      ),
    );

    if (result == null || !context.mounted) return;

    if (mode == ProjectTypeFormMode.create) {
      await provider.createProjectType(data: result);
    } else if (mode == ProjectTypeFormMode.edit && existing != null) {
      await provider.updateProjectType(
        id: existing.id,
        typeName: result['type_name'] as String,
        originalTypeName: existing.typeName,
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
        baseEndpoint: ApiEndpoints.projectTypesHistory,
        fallbackModelName: 'Project Type',
      ),
    );
  }

  void _openHistoryByIdModal(BuildContext context, {required String id}) {
    showAppSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<ProjectTypesProvider>(
        builder: (context, provider, _) {
          return AuditHistoryByIdModal(
            fetchAuditHistory: () =>
                provider.fetchHistoryById(id: id, force: true),
            title: 'Project Type History',
            moduleHeaderWidget: _projectTypeHeader(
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

  Widget _projectTypeHeader(ProjectTypeHistoryByIdData? response) {
    return Column(
      spacing: 4,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          response?.typeName ?? 'N/A',
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        Text(
          response?.companyName ?? 'N/A',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<ProjectTypesProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<ProjectTypesProvider>().clearSearch();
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
    final provider = context.watch<ProjectTypesProvider>();

    return AppShell(
      currentRoute: AppRoutes.projectTypes,
      endDrawer: _buildFilters(),
      floatingActionButton: provider.projectTypesStatus == DataUiStatus.loading
          ? null
          : provider.projectTypes.isNotEmpty &&
                provider.projectTypesStatus == DataUiStatus.loaded
          ? provider.hasCreatePermission || provider.hasAuditViewModelPermission
                ? ExpandableFab(
                    children: [
                      if (provider.hasAuditViewModelPermission) ...[
                        ActionButton(
                          onPressed: () => _openModelHistoryModal(context),
                          icon: Icons.history_rounded,
                          color: AppTheme.secondaryColor,
                          tooltip: 'View Project Type History',
                        ),
                      ],
                      if (provider.hasCreatePermission) ...[
                        ActionButton(
                          onPressed: () => _openFormModal(
                            context,
                            mode: ProjectTypeFormMode.create,
                          ),
                          icon: Icons.add_rounded,
                          color: AppTheme.primaryColor,
                          tooltip: 'Create Project Type',
                        ),
                      ],
                    ],
                  )
                : null
          : provider.hasCreatePermission
          ? FloatingActionButton(
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              onPressed: () =>
                  _openFormModal(context, mode: ProjectTypeFormMode.create),
              tooltip: 'Create Project Type',
              child: const Icon(Icons.add_rounded),
            )
          : null,
      child: Builder(
        builder: (context) {
          return RefreshIndicator(
            onRefresh: () => _refresh(),
            child: InfiniteScroll(
              list: provider.list,
              child: CustomScrollView(
                slivers: [
                  CustomSliverAppBar(
                    floating: true,
                    pinned: true,
                    title: 'Project Types',
                    subtitle: provider.selectedCompany?.name,
                    appBarBottomWidget: PreferredSize(
                      preferredSize: const Size.fromHeight(kToolbarHeight + 4),
                      child: Padding(
                        padding: const EdgeInsets.only(
                          left: 16,
                          right: 16,
                          bottom: 8,
                          top: 4,
                        ),
                        child: CustomTextFormField(
                          controller: _searchController,
                          hint: "Search by name or company...",
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffix: _searchController.text.isNotEmpty
                              ? IconButton(
                                  tooltip: 'Clear',
                                  onPressed: _clearSearch,
                                  icon: const Icon(Icons.close_rounded),
                                )
                              : null,
                          suffixIcon: IconButton(
                            tooltip: 'Project Type Filters',
                            onPressed: () =>
                                Scaffold.of(context).openEndDrawer(),
                            icon: const Icon(Icons.filter_alt_rounded),
                          ),
                          onChanged: (value) => _onSearchChanged(value ?? ''),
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
                          PermissionFeature.projectTypes,
                          PermissionAction.view,
                        ),
                      ),
                    ),
                  ] else if (provider.projectTypesStatus ==
                          DataUiStatus.loading ||
                      provider.utilsStatus == DataUiStatus.loading) ...[
                    const SliverFillRemaining(
                      child: GenericSkeletonLoader(
                        itemCount: 7,
                        itemHeight: 80,
                      ),
                    ),
                  ] else if (provider.projectTypesStatus ==
                      DataUiStatus.error) ...[
                    SliverFillRemaining(
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            provider.listError ??
                                'Failed to load project types',
                          ),
                        ),
                      ),
                    ),
                  ] else if (provider.selectedCompanyId == null) ...[
                    _noCompanySelectedView(),
                  ] else if (provider.projectTypesStatus ==
                          DataUiStatus.empty ||
                      provider.projectTypes.isEmpty) ...[
                    _noProjectTypesView(),
                  ] else if (provider.projectTypesStatus ==
                      DataUiStatus.initial) ...[
                    const SizedBox.shrink(),
                  ] else ...[
                    _buildListView(provider.projectTypes),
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
            'No Company Selected.\nSelect Company to load Project Types.',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }

  Widget _noProjectTypesView() {
    final provider = context.read<ProjectTypesProvider>();
    final isFiltered = _searchController.text.isNotEmpty;

    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                isFiltered ? Icons.search_off_rounded : Icons.category_rounded,
                size: 60,
              ),
              const SizedBox(height: 12),
              Text(
                isFiltered ? 'No Results Found' : 'No Project Types Found',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                isFiltered
                    ? 'Try adjusting your search terms.'
                    : 'No types found for the selected company. Create the first one.',
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              if (!isFiltered && provider.hasCreatePermission)
                ElevatedButton.icon(
                  onPressed: () =>
                      _openFormModal(context, mode: ProjectTypeFormMode.create),
                  icon: const Icon(Icons.add),
                  label: const Text('Create Project Type'),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildListView(List<ProjectTypeListItem> items) {
    return SliverMainAxisGroup(
      slivers: [
        SliverPadding(
          padding: const EdgeInsetsGeometry.only(bottom: 0),
          sliver: SliverList.builder(
            itemBuilder: (context, index) {
              final item = items[index];
              return _ProjectTypeListTile(
                item: item,
                onView: () => _openFormModal(
                  context,
                  mode: ProjectTypeFormMode.view,
                  existing: item,
                ),
                onEdit: () => _openFormModal(
                  context,
                  mode: ProjectTypeFormMode.edit,
                  existing: item,
                ),
                onDelete: () {
                  showAppDialog(
                    context: context,
                    builder: (context) => DeleteDialog(
                      title: 'Delete Project Type',
                      subtitle:
                          'Are you sure you want to delete this project type?',
                      content: Text(
                        item.typeName,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      isIrreversible: true,
                      onDelete: () {
                        context.read<ProjectTypesProvider>().deleteProjectType(
                          id: item.id,
                        );
                        if (!context.mounted) return;
                        Navigator.pop(context);
                      },
                    ),
                  );
                },
                onAuditHistory: () =>
                    _openHistoryByIdModal(context, id: item.id),
              );
            },
            itemCount: items.length,
          ),
        ),
        PagedListFooter(list: context.read<ProjectTypesProvider>().list),
      ],
    );
  }

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        double filterWidth = constraints.maxWidth > 600
            ? 300
            : constraints.maxWidth;
        return Consumer<ProjectTypesProvider>(
          builder: (context, provider, _) {
            final companyValues =
                provider.companies
                    .map((e) => e.name)
                    .where((e) => e.isNotEmpty)
                    .toList()
                  ..sort();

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
                              const Expanded(child: Text("Filters")),
                              IconButton(
                                tooltip: 'Close',
                                onPressed: () {
                                  Scaffold.of(context).closeEndDrawer();
                                },
                                icon: const Icon(Icons.close),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  if (provider.utilsStatus == DataUiStatus.loading) ...[
                    const FiltersListSkeletonLoader(itemCount: 1),
                  ] else if (provider.utilsStatus == DataUiStatus.error) ...[
                    OutlinedErrorCard(
                      title: 'Filter Data Error',
                      message:
                          provider.utilsError ??
                          'Failed to load company filter data',
                      isExpanded: true,
                    ),
                  ] else if (provider.utilsStatus == DataUiStatus.loaded) ...[
                    SearchableDropdown(
                      isDense: false,
                      label: 'Company',
                      icon: Icons.apartment_rounded,
                      width: filterWidth,
                      defaultValue: 'Select Company',
                      selectedValue: provider.selectedCompany?.name,
                      values: companyValues,
                      onChanged: (value) {
                        if (value == null) return;

                        final matches = provider.companies
                            .where((c) => c.name == value)
                            .toList();
                        provider.selectCompany(
                          matches.isEmpty ? null : matches.first.id,
                        );
                      },
                    ),
                  ],

                  const Divider(height: 40),

                  if (provider.selectedCompanyId != null) ...[
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: ElevatedButton(
                        onPressed: () {
                          provider.selectCompany(
                            provider.companies.firstOrNull?.id,
                          );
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
}

class _ProjectTypeListTile extends StatelessWidget {
  final ProjectTypeListItem item;
  final VoidCallback onView;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onAuditHistory;

  const _ProjectTypeListTile({
    required this.item,
    required this.onView,
    required this.onEdit,
    required this.onDelete,
    required this.onAuditHistory,
  });

  @override
  Widget build(BuildContext context) {
    final provider = context.read<ProjectTypesProvider>();

    return InkWell(
      onTap: onView,
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: ListTile(
          contentPadding: const EdgeInsets.fromLTRB(12, 8, 0, 8),
          title: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  item.typeName,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(width: 8),
              GenericChip(
                label: "${item.projectCount.toString()} Projects",
                color: AppTheme.primaryColor.toMaterialColor.shade700,
              ),
            ],
          ),
          // subtitle: Container(
          //   margin: const EdgeInsets.only(top: 2),
          //   child: IconLeadingRow(
          //     icon: Icons.apartment_rounded,
          //     textChild: item.companyName,
          //   ),
          // ),
          trailing: PopupMenuButton(
            padding: EdgeInsets.zero,
            itemBuilder: (context) {
              final items = <PopupMenuEntry<dynamic>>[];

              if (provider.hasViewPermission) {
                items.add(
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

// Form modal shared between create, edit, and view modes
enum ProjectTypeFormMode { create, edit, view }

class ProjectTypeFormModal extends StatefulWidget {
  final ProjectTypeFormMode mode;
  final List<ProjectTypeUtilsCompanyModel> companies;
  final ProjectTypeListItem? existingItem;
  final String? selectedCompanyId;
  final Future<ProjectTypeDetail?> Function()? fetchDetail;

  const ProjectTypeFormModal({
    super.key,
    required this.mode,
    required this.companies,
    this.existingItem,
    this.selectedCompanyId,
    this.fetchDetail,
  });

  @override
  State<ProjectTypeFormModal> createState() => _ProjectTypeFormModalState();
}

class _ProjectTypeFormModalState extends State<ProjectTypeFormModal> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _typeNameController = TextEditingController();

  final TextEditingController _companySearchController =
      TextEditingController();

  ProjectTypeUtilsCompanyModel? _selectedCompany;
  ProjectTypeDetail? _detail;
  bool _loadingDetail = false;

  bool get _isCreate => widget.mode == ProjectTypeFormMode.create;
  bool get _isEdit => widget.mode == ProjectTypeFormMode.edit;
  bool get _isView => widget.mode == ProjectTypeFormMode.view;

  @override
  void initState() {
    super.initState();

    if (widget.existingItem != null) {
      _typeNameController.text = widget.existingItem!.typeName;
      // Find matching company
      try {
        _selectedCompany = widget.companies.firstWhere(
          (c) => c.name == widget.existingItem!.companyName,
        );
      } catch (_) {}
    } else if (_isCreate && widget.selectedCompanyId != null) {
      try {
        _selectedCompany = widget.companies.firstWhere(
          (c) => c.id == widget.selectedCompanyId,
        );
      } catch (_) {
        if (widget.companies.isNotEmpty) {
          _selectedCompany = widget.companies.first;
        }
      }
    } else if (_isCreate && widget.companies.isNotEmpty) {
      _selectedCompany = widget.companies.first;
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
    _typeNameController.dispose();
    _companySearchController.dispose();
    super.dispose();
  }

  String _modalTitle() {
    return switch (widget.mode) {
      ProjectTypeFormMode.create => 'Create Project Type',
      ProjectTypeFormMode.edit => 'Edit Project Type',
      ProjectTypeFormMode.view => 'Project Type Details',
    };
  }

  IconData _modalIcon() {
    return switch (widget.mode) {
      ProjectTypeFormMode.create => Icons.add_circle_outline,
      ProjectTypeFormMode.edit => Icons.edit_outlined,
      ProjectTypeFormMode.view => Icons.visibility_outlined,
    };
  }

  @override
  Widget build(BuildContext context) {
    final companyLabels =
        widget.companies.map((e) => e.name).where((e) => e.isNotEmpty).toList()
          ..sort();

    final canSubmit =
        _selectedCompany != null && _typeNameController.text.trim().isNotEmpty;

    return SafeArea(
      child: Padding(
        padding: EdgeInsetsGeometry.only(
          left: 16,
          right: 16,
          top: 8,
          bottom: MediaQuery.viewInsetsOf(context).bottom + 16,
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
                      isRequired: !_isView,
                      icon: Icons.apartment_rounded,
                      defaultValue: 'Select Company',
                      selectedValue: _isCreate ? _selectedCompany?.name : null,
                      values: _isCreate ? companyLabels : const [],
                      validator: _isView
                          ? null
                          : (value) => _selectedCompany == null
                                ? 'This field is required'
                                : null,
                      onChanged: (value) {
                        if (!_isCreate) return;
                        if (value == null || value.isEmpty) {
                          setState(() {
                            _selectedCompany = null;
                            _companySearchController.clear();
                          });
                          return;
                        }
                        final matches = widget.companies
                            .where((c) => c.name == value)
                            .toList();
                        if (matches.isEmpty) return;
                        setState(() {
                          _selectedCompany = matches.first;
                          _companySearchController.clear();
                        });
                      },
                    ),

                    if (_isEdit || _isCreate) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Company assignment cannot be changed after creation.',
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                    ],

                    const SizedBox(height: 16),

                    // Type Name
                    CustomTextFormField(
                      controller: _typeNameController,
                      label: 'Type Name',
                      enabled: !_isView,
                      isRequired: true,
                      hint: 'Enter project type name',
                      onChanged: (_) => setState(() {}),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'This field is required';
                        }
                        return null;
                      },
                    ),

                    if (!_isView) ...[
                      const SizedBox(height: 36),

                      const InfoCard(
                        info: "Note: The company assignment cannot be changed.",
                      ),
                    ],

                    // View mode: Assigned Projects
                    if (_isView) ...[
                      const SizedBox(height: 24),
                      Row(
                        spacing: 16,
                        children: [
                          Expanded(
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                RichText(
                                  text: TextSpan(
                                    children: [
                                      TextSpan(
                                        text: 'Assigned Projects',
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleSmall
                                            ?.copyWith(
                                              fontWeight: FontWeight.bold,
                                            ),
                                      ),
                                      if (_detail != null &&
                                          _detail!.projects.isNotEmpty) ...[
                                        WidgetSpan(
                                          alignment:
                                              PlaceholderAlignment.middle,
                                          child: Padding(
                                            padding: const EdgeInsets.only(
                                              left: 8,
                                            ),
                                            child: GenericChip(
                                              label: _detail!.projects.length
                                                  .toString(),
                                              color: AppTheme
                                                  .primaryColor
                                                  .toMaterialColor
                                                  .shade700,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),

                                IconButton(
                                  tooltip: 'Open projects of this type',
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () {
                                    Navigator.pop(context);
                                    AppNavigation.switchTo(
                                      AppRoutes.project,
                                      args: {'projectTypeId': _detail?.id},
                                    );
                                  },
                                  icon: const Icon(Icons.open_in_new_rounded),
                                ),

                                // InkWell(
                                //   borderRadius: BorderRadius.circular(16),
                                //   onTap: () {
                                //     if (_detail != null) {
                                //       Navigator.pop(context);
                                //       Navigator.pushNamed(context, AppRoutes.project, arguments: {
                                //         'actions': {
                                //           'create': _detail?.id
                                //         }
                                //       });
                                //     }
                                //   },
                                //   child: Container(
                                //     padding: const EdgeInsets.all(1),
                                //     decoration: BoxDecoration(
                                //       borderRadius: BorderRadius.circular(16),
                                //       border: Border.all(color: AppTheme.primaryColor)
                                //     ),
                                //     child: Row(
                                //       mainAxisSize: MainAxisSize.min,
                                //       spacing: 4,
                                //       children: [
                                //         const Icon(Icons.add_rounded, color: AppTheme.primaryColor,),
                                //         Text(
                                //           'Add Project',
                                //           style: Theme.of(context).textTheme.labelLarge?.copyWith(color: AppTheme.primaryColor),
                                //         ),
                                //         const SizedBox(width: 1),
                                //       ],
                                //     )
                                //   ),
                                // ),
                              ],
                            ),
                          ),

                          TextButton(
                            onPressed: () {
                              if (_detail != null) {
                                Navigator.pop(context);
                                Navigator.pushNamed(
                                  context,
                                  AppRoutes.project,
                                  arguments: {
                                    'actions': {'create': _detail?.id},
                                  },
                                );
                              }
                            },
                            child: const Text('Add New'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (_loadingDetail) ...[
                        const Center(
                          child: Padding(
                            padding: EdgeInsets.all(16),
                            child: CircularProgressIndicator(),
                          ),
                        ),
                      ] else if (_detail != null &&
                          _detail!.projects.isNotEmpty) ...[
                        ..._detail!.projects.map((project) {
                          return Card(
                            elevation: 0,
                            shape: RoundedSuperellipseBorder(
                              borderRadius: BorderRadius.circular(12),
                              side: BorderSide(
                                color: Theme.of(
                                  context,
                                ).colorScheme.outlineVariant,
                              ),
                            ),
                            margin: const EdgeInsets.only(bottom: 8),
                            child: InkWell(
                              onTap: () {
                                // Navigator.pop(context);
                                AppRoutes.navigatorKey.currentState?.pushNamed(
                                  AppRoutes.projectWorks,
                                  arguments: {
                                    'projectCode': project.projectCode,
                                    'companyId': _detail?.company?.id,
                                  },
                                );
                              },
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    TitleValueText(
                                      title: 'Code:',
                                      value: project.projectCode,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.bodySmall,
                                    ),
                                    const SizedBox(height: 4),
                                    TitleValueText(
                                      title: 'Name:',
                                      value: project.projectName,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.bodySmall,
                                    ),
                                    if (project.projectValue != null) ...[
                                      const SizedBox(height: 4),
                                      TitleValueText(
                                        title: 'Value:',
                                        value: project.projectValue!,
                                        style: Theme.of(
                                          context,
                                        ).textTheme.bodySmall,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          );
                        }),
                      ] else ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 24,
                          ),
                          decoration: ShapeDecoration(
                            shape: RoundedSuperellipseBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            color: Colors.grey.withAlpha(
                              Theme.of(context).brightness == Brightness.light
                                  ? 80
                                  : 30,
                            ),
                          ),
                          child: Column(
                            children: [
                              const Icon(Icons.upcoming_outlined, size: 48),
                              const SizedBox(height: 12),
                              Text(
                                'No projects assigned to this type. yet',
                                style: Theme.of(context).textTheme.bodySmall,
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      ],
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
                        onPressed: !canSubmit
                            ? null
                            : () {
                                final ok =
                                    _formKey.currentState?.validate() ?? true;
                                if (!ok) return;

                                final payload = <String, dynamic>{
                                  if (_isCreate)
                                    'company': _selectedCompany!.id,
                                  'type_name': _typeNameController.text.trim(),
                                };
                                Navigator.pop(context, payload);
                              },
                        icon: const Icon(Icons.save_outlined),
                        label: Text(
                          _isEdit ? 'Save Changes' : 'Create Project Type',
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
