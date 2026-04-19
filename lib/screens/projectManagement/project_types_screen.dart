import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nexora/providers/projectManagementProviders/project_types_provider.dart';
import 'package:nexora/repositories/projectManagementRepositories/project_types_and_works_repository.dart';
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

import '../../modals/accounting/audit_history_by_id_modal.dart';
import '../../modals/accounting/audit_history_modal.dart';
import '../../models/permission_models.dart';
import '../../theme/app_theme.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/outlined_cards.dart';
import '../../widgets/forms/text_form_field.dart';
import '../../widgets/loaders/skeleton/accounting_configuration_skeleton_loaders.dart';
import '../../widgets/loaders/skeleton/filters_list_skeleton_loader.dart';

class ProjectTypesScreen extends StatefulWidget {
  const ProjectTypesScreen({super.key});

  @override
  State<ProjectTypesScreen> createState() => _ProjectTypesScreenState();
}

class _ProjectTypesScreenState extends State<ProjectTypesScreen> {

  final TextEditingController _jumpController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();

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

  Future<void> _openFormModal(BuildContext context, {required ProjectTypeFormMode mode, ProjectTypeListItem? existing}) async {
    final provider = context.read<ProjectTypesProvider>();

    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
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
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) => const AuditHistoryModal(
        feature: HistoryFeature.projectType,
      ),
    );
  }

  void _openHistoryByIdModal(BuildContext context, {required String id}) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) => AuditHistoryByIdModal(
        feature: HistoryFeature.projectType,
        id: id,
      ),
    );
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
    _jumpController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ProjectTypesProvider>();

    final searchQuery = _searchController.text.toLowerCase();
    final filteredProjectTypes = provider.projectTypes.where((item) {
      return item.typeName.toLowerCase().contains(searchQuery) ||
             item.companyName.toLowerCase().contains(searchQuery);
    }).toList();

    return AppShell(
      currentRoute: AppRoutes.projectTypes,
      endDrawer: _buildFilters(),
      bottomNavBar: provider.projectTypes.isNotEmpty ?
      PaginationNavigationWidget(
        currentPage: provider.currentPage ?? 1,
        totalPages: provider.totalPages ?? 1,
        canGoPrevious: provider.canGoPrevious,
        canGoNext: provider.canGoNext,
        onPrevious: provider.goToPreviousPage,
        onNext: provider.goToNextPage,
        onFirst: provider.goToFirstPage,
        onLast: provider.goToLastPage,
        jumpToPage: provider.jumpToPage,
        isLoading: provider.projectTypesStatus == ProjectTypesStatus.loading,
        jumpController: _jumpController
      ) : null,
      floatingActionButton: provider.projectTypesStatus == ProjectTypesStatus.loading
          ? null
          : provider.projectTypes.isNotEmpty && provider.projectTypesStatus == ProjectTypesStatus.loaded
              ? provider.hasCreatePermission || provider.hasAuditViewModelPermission
                  ? ExpandableFab(
                      distance: 112,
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
                            onPressed: () => _openFormModal(context, mode: ProjectTypeFormMode.create),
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
                      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
                      onPressed: () => _openFormModal(context, mode: ProjectTypeFormMode.create),
                      tooltip: 'Create Project Type',
                      child: const Icon(Icons.add_rounded),
                    )
                  : null,
      child: Builder(
        builder: (context) {
          return RefreshIndicator(
            onRefresh: () => _refresh(),
            child: CustomScrollView(
              slivers: [
                CustomSliverAppBar(
                  floating: true,
                  pinned: true,
                  title: 'Project Types',
                  appBarBottomWidget: PreferredSize(
                    preferredSize: const Size.fromHeight(kToolbarHeight),
                    child: Padding(
                      padding: const EdgeInsets.only(left: 16, right: 16, bottom: 8),
                      child: textFormField(
                        context: context,
                        controller: _searchController,
                        hint: "Search project type name...",
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffix: _searchController.text.isNotEmpty ? IconButton(
                          onPressed: () {
                            _searchController.clear();
                            setState(() {});
                          },
                          icon: const Icon(Icons.close_rounded),
                        ) : null,
                        onChanged: (value) {
                          setState(() {});
                        },
                        maxLines: 1
                      ),
                    ),
                  ),
                  actions: [
                    IconButton(
                      tooltip: 'Project Type Filters',
                      onPressed: () => Scaffold.of(context).openEndDrawer(),
                      icon: const Icon(Icons.filter_alt_rounded),
                    ),
                  ],
                ),
                if (!provider.hasViewPermission)...[
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: NoPermissionDialog(
                      requiredPermission: PermissionCheckRequest(
                        PermissionFeature.projectTypes,
                        PermissionAction.view,
                      ),
                    ),
                  ),
                ]
                else if (provider.projectTypesStatus == ProjectTypesStatus.loading || provider.utilsStatus == ProjectTypesStatus.loading)...[
                  const SliverFillRemaining(child: AccountingConfigSkeletonLoader(itemCount: 7, itemHeight: 80)),
                ]
                else if (provider.projectTypesStatus == ProjectTypesStatus.error)...[
                  SliverFillRemaining(
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(provider.listError ?? 'Failed to load project types'),
                      ),
                    ),
                  ),
                ]
                else if (provider.selectedCompanyId == null)...[
                  _noCompanySelectedView(),
                ]
                else if (provider.projectTypesStatus == ProjectTypesStatus.empty || provider.projectTypes.isEmpty)...[
                  _noProjectTypesView(),
                ]
                else if (provider.projectTypesStatus == ProjectTypesStatus.initial)...[
                  const SizedBox.shrink(),
                ]
                else if (filteredProjectTypes.isEmpty)...[
                  _noSearchResultsView(),
                ]
                else...[
                  _buildListView(filteredProjectTypes),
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
            'No Company Selected.\nSelect Company to load Project Types.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }

  Widget _noSearchResultsView() {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.search_off_rounded, size: 60),
              const SizedBox(height: 12),
              Text(
                'No results found for "${_searchController.text}"',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'Try adjusting your search terms.',
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _noProjectTypesView() {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.category_rounded, size: 60),
              const SizedBox(height: 12),
              Text(
                'No Project Types Found',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'No types found for the selected company. Create the first one.',
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              if (context.read<ProjectTypesProvider>().hasCreatePermission)
                ElevatedButton.icon(
                  onPressed: () => _openFormModal(context, mode: ProjectTypeFormMode.create),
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
    return SliverPadding(
      padding: const EdgeInsetsGeometry.only(bottom: 64),
      sliver: SliverList.builder(
        itemBuilder: (context, index) {
          final item = items[index];
          return _ProjectTypeListTile(
            item: item,
            onView: () => _openFormModal(context, mode: ProjectTypeFormMode.view, existing: item),
            onEdit: () => _openFormModal(context, mode: ProjectTypeFormMode.edit, existing: item),
            onDelete: () {
              showDialog(
                context: context,
                builder: (context) => DeleteDialog(
                  title: 'Delete Project Type',
                  subtitle: 'Are you sure you want to delete this project type?',
                  content: Text(
                    item.typeName,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  isIrreversible: true,
                  onDelete: () {
                    context.read<ProjectTypesProvider>().deleteProjectType(id: item.id);
                    if (!context.mounted) return;
                    Navigator.pop(context);
                  },
                ),
              );
            },
            onAuditHistory: () => _openHistoryByIdModal(context, id: item.id),
          );
        },
        itemCount: items.length,
      ),
    );
  }

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        double filterWidth = constraints.maxWidth > 600 ? 300 : constraints.maxWidth;
        return Consumer<ProjectTypesProvider>(
          builder: (context, provider, _) {
            final companyValues = provider.companies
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

                  if (provider.utilsStatus == ProjectTypesStatus.loading) ...[
                    const FiltersListSkeletonLoader(itemCount: 1),
                  ] else if (provider.utilsStatus == ProjectTypesStatus.error) ...[
                    OutlinedErrorCard(
                      title: 'Filter Data Error',
                      message: provider.utilsError ?? 'Failed to load company filter data',
                      isExpanded: true,
                    ),
                  ] else if (provider.utilsStatus == ProjectTypesStatus.loaded) ...[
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
                  ],

                  const Divider(height: 40),

                  if (provider.selectedCompanyId != null) ...[
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: ElevatedButton(
                        onPressed: () {
                          provider.selectCompany(provider.companies.firstOrNull?.id);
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

enum ProjectTypeFormMode { create, edit, view }

class ProjectTypeFormModal extends StatefulWidget {
  final ProjectTypeFormMode mode;
  final List<ProjectTypeCompanyModel> companies;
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
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  ProjectTypeCompanyModel? _selectedCompany;
  bool _isLoading = false;
  ProjectTypeDetail? _detail;

  bool get _isView => widget.mode == ProjectTypeFormMode.view;
  bool get _isEdit => widget.mode == ProjectTypeFormMode.edit;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.existingItem?.typeName ?? '');

    if (widget.existingItem != null) {
      try {
        _selectedCompany = widget.companies.firstWhere((c) => c.name == widget.existingItem!.companyName);
      } catch (_) {}
    } else if (widget.selectedCompanyId != null) {
      try {
        _selectedCompany = widget.companies.firstWhere((c) => c.id == widget.selectedCompanyId);
      } catch (_) {}
    }

    if (_isView && widget.fetchDetail != null) {
      _loadDetail();
    }
  }

  Future<void> _loadDetail() async {
    setState(() => _isLoading = true);
    final detail = await widget.fetchDetail!();
    if (mounted) {
      setState(() {
        _detail = detail;
        _isLoading = false;
      });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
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
            shrinkWrap: true,
            slivers: [
              ModalHeaderSliverAppBar(
                icon: _isView ? Icons.visibility_outlined : _isEdit ? Icons.edit_outlined : Icons.add_circle_outline,
                title: _isView ? 'View Project Type' : _isEdit ? 'Edit Project Type' : 'Create Project Type',
                onClose: () => Navigator.pop(context),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                sliver: SliverList.list(
                  children: [
                    SearchFilterDropdown(
                      isDense: false,
                      enabled: !_isView && !_isEdit,
                      label: 'Company',
                      isRequired: true,
                      icon: Icons.apartment_rounded,
                      defaultValue: 'Select Company',
                      selectedValue: _selectedCompany?.name,
                      values: widget.companies.map((e) => e.name).toList()..sort(),
                      onChanged: (value) {
                        if (value == null) return;
                        setState(() {
                          _selectedCompany = widget.companies.firstWhere((c) => c.name == value);
                        });
                      },
                      validator: (value) => _selectedCompany == null ? 'This field is required' : null,
                    ),
                    const SizedBox(height: 16),
                    textFormField(
                      context: context,
                      controller: _nameController,
                      label: 'Type Name',
                      isRequired: true,
                      isReadOnly: _isView,
                      hint: 'e.g. Building Construction',
                      validator: (value) => (value == null || value.trim().isEmpty) ? 'This field is required' : null,
                    ),
                    if (_isView) ...[
                      const SizedBox(height: 24),
                      Text(
                        'Associated Projects',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const Divider(),
                      if (_isLoading)
                        const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()))
                      else if (_detail == null || _detail!.projects.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text('No projects associated with this type.', style: Theme.of(context).textTheme.bodySmall),
                        )
                      else
                        ..._detail!.projects.map((p) => ListTile(
                              dense: true,
                              title: Text(p.projectName, style: Theme.of(context).textTheme.bodySmall),
                              subtitle: Text(p.projectCode, style: Theme.of(context).textTheme.labelSmall),
                              trailing: p.projectValue != null ? Text(p.projectValue!) : null,
                            )),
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
                        onPressed: () {
                          if (_formKey.currentState?.validate() ?? false) {
                            final data = {
                              'company': _selectedCompany?.id,
                              'type_name': _nameController.text.trim(),
                            };
                            Navigator.pop(context, data);
                          }
                        },
                        icon: const Icon(Icons.save_outlined),
                        label: Text(_isEdit ? 'Update Project Type' : 'Save Project Type'),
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
    final provider = context.watch<ProjectTypesProvider>();

    return InkWell(
      onTap: onView,
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.typeName,
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const Icon(Icons.apartment_rounded, size: 14, color: Colors.grey),
                            const SizedBox(width: 4),
                            Text(
                              item.companyName,
                              style: Theme.of(context).textTheme.labelLarge,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    padding: EdgeInsets.zero,
                    onSelected: (value) {
                      if (value == 'edit') onEdit();
                      if (value == 'delete') onDelete();
                      if (value == 'audit') onAuditHistory();
                    },
                    itemBuilder: (context) => [
                      if (provider.hasEditPermission)
                        const PopupMenuItem(value: 'edit', child: Text('Edit')),
                      if (provider.hasDeletePermission)
                        const PopupMenuItem(value: 'delete', child: Text('Delete')),
                      if (provider.hasAuditViewPermission)
                        const PopupMenuItem(value: 'audit', child: Text('Audit History')),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  GenericChip(
                    label: "ID: ${item.companyReferenceId}",
                    color: Colors.blueGrey,
                  ),
                  Text(
                    '${item.projectCount} Projects',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(color: AppTheme.primaryColor, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
