import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nexora/modals/accounting/audit_history_by_id_modal.dart';
import 'package:nexora/modals/accounting/audit_history_modal.dart';
import 'package:nexora/providers/projectManagementProviders/project_works_provider.dart';
import 'package:nexora/repositories/projectManagementRepositories/project_types_and_works_repository.dart' show ProjectWorkListItem, ProjectListItem;
import 'package:nexora/screens/projectManagement/projects_screen.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/widgets/dialogs/confirmation_dialogs.dart';
import 'package:nexora/widgets/filters/search_filter_dropdown.dart';
import 'package:nexora/widgets/general/chips.dart';
import 'package:nexora/widgets/general/custom_sliver_app_bar.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:nexora/widgets/general/pagination_navigation_widget.dart';
import 'package:nexora/widgets/general/text_item_display_widgets.dart';
import 'package:nexora/widgets/forms/text_form_field.dart';
import 'package:nexora/widgets/loaders/skeleton/accounting_configuration_skeleton_loaders.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../../models/permission_models.dart';
import '../../routes/app_routes.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/outlined_cards.dart';

class ProjectWorksScreen extends StatefulWidget {
  final String projectCode;
  final String companyId;

  const ProjectWorksScreen({
    super.key,
    required this.projectCode,
    required this.companyId,
  });

  @override
  State<ProjectWorksScreen> createState() => _ProjectWorksScreenState();
}

class _ProjectWorksScreenState extends State<ProjectWorksScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _jumpController = TextEditingController();
  Timer? _searchDebounce;
  bool _filtersExpanded = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<ProjectWorksProvider>().initialize(
            projectCode: widget.projectCode,
            companyId: widget.companyId,
            context: context,
          );
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    _jumpController.dispose();
    _searchDebounce?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    final provider = context.read<ProjectWorksProvider>();
    await provider.initialize(
      projectCode: widget.projectCode,
      companyId: widget.companyId,
      context: context,
    );
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<ProjectWorksProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<ProjectWorksProvider>().clearSearch();
  }

  void _openModelHistoryModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) => const AuditHistoryModal(
        feature: HistoryFeature.projectWork,
      ),
    );
  }

  void _openHistoryByIdModal(BuildContext context, {required String id}) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) => AuditHistoryByIdModal(
        feature: HistoryFeature.projectWork,
        id: id,
      ),
    );
  }

  Future<void> _openWorkFormModal(BuildContext context, {ProjectWorkListItem? existing}) async {
    final provider = context.read<ProjectWorksProvider>();
    final projectCode = widget.projectCode;

    if (existing == null) {
      // Create
      final result = await showModalBottomSheet<Map<String, dynamic>>(
        context: context,
        useSafeArea: true,
        isScrollControlled: true,
        builder: (context) => _ProjectWorkFormModal(
          mode: _WorkFormMode.create,
          projectCode: projectCode,
        ),
      );
      if (result == null || !context.mounted) return;
      await provider.createWork(data: result);
    } else {
      // Edit
      final result = await showModalBottomSheet<Map<String, dynamic>>(
        context: context,
        useSafeArea: true,
        isScrollControlled: true,
        builder: (context) => _ProjectWorkFormModal(
          mode: _WorkFormMode.edit,
          projectCode: projectCode,
          existing: existing,
        ),
      );
      if (result == null || !context.mounted) return;
      await provider.updateWork(
        projectWorkId: existing.projectWorkId,
        projectWorkName: result['project_work_name'] as String,
        originalName: existing.projectWorkName,
        status: result['project_work_status'] as String?,
        originalStatus: existing.projectWorkStatus,
      );
    }
  }

  Future<void> _openEditProjectModal(BuildContext context) async {
    final provider = context.read<ProjectWorksProvider>();
    final detail = provider.projectDetail;
    if (detail == null) return;

    final existingListItem = ProjectListItem(
      projectCode: detail.projectCode,
      projectName: detail.projectName,
      shortName: detail.shortName,
      projectTypeName: detail.projectTypeName ?? '',
      companyName: detail.projectTypeCompanyName ?? '',
      locationName: detail.projectLocationName,
      managerName: detail.managerName,
      projectValue: detail.projectValue,
      worksCount: detail.statistics?.totalWorks ?? 0,
      createdAt: detail.createdAt ?? '',
    );

    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) => ProjectFormModal(
        mode: ProjectFormMode.edit,
        companies: const [],
        existingItem: existingListItem,
        selectedCompanyId: null,
        initialProjectTypes: const [],
        fetchProjectTypesForCompany: (_) async => const [],
      ),
    );

    if (result == null || !context.mounted) return;
    await provider.updateProject(
      projectCode: detail.projectCode,
      projectName: result['project_name'] as String,
      originalProjectName: detail.projectName,
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ProjectWorksProvider>();

    return Scaffold(
      body: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) => [
          CustomSliverAppBar(
            floating: true,
            pinned: true,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new_rounded),
              onPressed: () => AppRoutes.navigatorKey.currentState?.pop(),
            ),
            title: 'Project Works',
            subtitle: widget.projectCode,
            appBarBottomWidget: PreferredSize(
              preferredSize: const Size.fromHeight(kToolbarHeight - 14),
              child: TabBar(
                controller: _tabController,
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                tabs: const [
                  TabHeader(title: 'Project Details', icon: Icons.info_outline_rounded),
                  TabHeader(title: 'Project Works', icon: Icons.work_outline_rounded),
                  TabHeader(title: 'Statistics', icon: Icons.bar_chart_rounded),
                ],
              ),
            ),
          ),
        ],
        body: TabBarView(
          controller: _tabController,
          children: [
            _buildProjectDetailsTab(provider),
            _buildProjectWorksTab(provider),
            _buildStatisticsTab(provider),
          ],
        ),
      ),
    );
  }

  // ── Tab 0: Project Details ─────────────────────────────────────────────────

  Widget _buildProjectDetailsTab(ProjectWorksProvider provider) {
    if (!provider.hasProjectViewPermission &&
        provider.projectDetailStatus != ProjectWorksStatus.loading) {
      return NoPermissionDialog(
        requiredPermission: PermissionCheckRequest(
          PermissionFeature.project,
          PermissionAction.view,
        ),
      );
    }

    if (provider.projectDetailStatus == ProjectWorksStatus.loading ||
        provider.projectDetailStatus == ProjectWorksStatus.initial) {
      return const Center(child: CircularProgressIndicator());
    }

    if (provider.projectDetailStatus == ProjectWorksStatus.error) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(provider.projectDetailError ?? 'Failed to load project details'),
        ),
      );
    }

    final detail = provider.projectDetail;
    if (detail == null) return const SizedBox.shrink();

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      GenericChip(
                        label: detail.projectCode,
                        color: AppTheme.secondaryColor.toMaterialColor.shade700,
                      ),
                      Text(
                        detail.projectName,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _detailRow(Icons.category_rounded, 'Type', detail.projectTypeName),
                  _detailRow(Icons.apartment_rounded, 'Company', detail.projectTypeCompanyName),
                  if (detail.projectLocationName != null)
                    _detailRow(Icons.location_on_rounded, 'Location', detail.projectLocationName),
                  if (detail.managerName != null)
                    _detailRow(Icons.person_rounded, 'Manager', detail.managerName),
                  if (detail.projectValue != null && detail.projectValue!.isNotEmpty)
                    _detailRow(Icons.attach_money_rounded, 'Value', detail.projectValue),
                  if (detail.createdAt != null)
                    _detailRow(Icons.calendar_today_rounded, 'Created', detail.createdAt),
                ],
              ),
            ),
          ),
          if (provider.hasProjectUpdatePermission) ...[
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () => _openEditProjectModal(context),
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Edit Project'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _detailRow(IconData icon, String title, String? value) {
    if (value == null || value.isEmpty || value == 'None') return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: IconLeadingRow(
        icon: icon,
        child: TitleValueText(
          title: '$title: ',
          value: value,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ),
    );
  }

  // ── Tab 1: Project Works ───────────────────────────────────────────────────

  Widget _buildProjectWorksTab(ProjectWorksProvider provider) {
    final displayedWorks = provider.works;

    return Scaffold(
      bottomNavigationBar: displayedWorks.isNotEmpty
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
              isLoading: provider.worksStatus == ProjectWorksStatus.loading,
              jumpController: _jumpController,
            )
          : null,
      floatingActionButton: provider.worksStatus == ProjectWorksStatus.loading
          ? null
          : displayedWorks.isNotEmpty && provider.worksStatus == ProjectWorksStatus.loaded
              ? provider.hasCreatePermission || provider.hasAuditViewModelPermission
                  ? ExpandableFab(
                      distance: 112,
                      children: [
                        if (provider.hasAuditViewModelPermission)
                          ActionButton(
                            onPressed: () => _openModelHistoryModal(context),
                            icon: Icons.history_rounded,
                            color: AppTheme.secondaryColor,
                            tooltip: 'View Works History',
                          ),
                        if (provider.hasCreatePermission)
                          ActionButton(
                            onPressed: () => _openWorkFormModal(context),
                            icon: Icons.add_rounded,
                            color: AppTheme.primaryColor,
                            tooltip: 'Create Project Work',
                          ),
                      ],
                    )
                  : null
              : provider.hasCreatePermission
                  ? FloatingActionButton(
                      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
                      onPressed: () => _openWorkFormModal(context),
                      tooltip: 'Create Project Work',
                      child: const Icon(Icons.add_rounded),
                    )
                  : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Column(
              children: [
                textFormField(
                  context: context,
                  controller: _searchController,
                  hint: 'Search works...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffix: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_searchController.text.isNotEmpty)
                        IconButton(
                          onPressed: _clearSearch,
                          icon: const Icon(Icons.close_rounded),
                        ),
                      IconButton(
                        onPressed: () => setState(() => _filtersExpanded = !_filtersExpanded),
                        icon: Icon(
                          _filtersExpanded ? Icons.filter_alt_rounded : Icons.filter_alt_outlined,
                          color: provider.selectedStatus != null
                              ? AppTheme.primaryColor
                              : null,
                        ),
                        tooltip: 'Toggle Filters',
                      ),
                    ],
                  ),
                  onChanged: (v) => _onSearchChanged(v ?? ''),
                  maxLines: 1,
                ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOut,
                  child: _filtersExpanded
                      ? Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: SearchFilterDropdown(
                            isDense: false,
                            label: 'Status',
                            icon: Icons.flag_outlined,
                            width: double.infinity,
                            defaultValue: 'All Statuses',
                            selectedValue: provider.selectedStatus != null
                                ? _statusLabel(provider.selectedStatus!)
                                : null,
                            values: _statusOptions.map((s) => _statusLabel(s)).toList(),
                            onChanged: (value) {
                              if (value == null || value == 'All Statuses') {
                                provider.selectStatus(null);
                              } else {
                                final key = _statusOptions.firstWhere(
                                  (s) => _statusLabel(s) == value,
                                  orElse: () => '',
                                );
                                if (key.isNotEmpty) provider.selectStatus(key);
                              }
                            },
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Expanded(
            child: _buildWorksList(provider, displayedWorks),
          ),
        ],
      ),
    );
  }

  static const List<String> _statusOptions = [
    'pending', 'planned', 'in_progress', 'paused', 'delayed', 'cancelled', 'completed', 'closed',
  ];

  String _statusLabel(String key) {
    return key.replaceAll('_', ' ').split(' ').map((w) {
      if (w.isEmpty) return w;
      return '${w[0].toUpperCase()}${w.substring(1)}';
    }).join(' ');
  }

  Widget _buildWorksList(ProjectWorksProvider provider, List<ProjectWorkListItem> items) {
    if (!provider.hasViewPermission && provider.worksStatus != ProjectWorksStatus.loading) {
      return NoPermissionDialog(
        requiredPermission: PermissionCheckRequest(
          PermissionFeature.projectWorks,
          PermissionAction.view,
        ),
      );
    }

    if (provider.worksStatus == ProjectWorksStatus.loading ||
        provider.worksStatus == ProjectWorksStatus.initial) {
      return const AccountingConfigSkeletonLoader(itemCount: 6, itemHeight: 80);
    }

    if (provider.worksStatus == ProjectWorksStatus.error) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(provider.worksError ?? 'Failed to load project works'),
        ),
      );
    }

    if (items.isEmpty) {
      final isFiltered =
          _searchController.text.isNotEmpty || provider.selectedStatus != null;
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                isFiltered ? Icons.search_off_rounded : Icons.work_off_outlined,
                size: 60,
              ),
              const SizedBox(height: 12),
              Text(
                isFiltered ? 'No Results Found' : 'No Project Works Found',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                isFiltered
                    ? 'Try adjusting your search or filters.'
                    : 'No works assigned to this project yet.',
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              if (!isFiltered && provider.hasCreatePermission) ...[
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => _openWorkFormModal(context),
                  icon: const Icon(Icons.add),
                  label: const Text('Create Project Work'),
                ),
              ],
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView.builder(
        padding: const EdgeInsetsGeometry.only(bottom: 80),
        itemCount: items.length,
        itemBuilder: (context, index) {
          final item = items[index];
          return _WorkListTile(
            item: item,
            onEdit: provider.hasEditPermission
                ? () => _openWorkFormModal(context, existing: item)
                : null,
            onDelete: provider.hasDeletePermission
                ? () => showDialog(
                      context: context,
                      builder: (context) => DeleteDialog(
                        title: 'Delete Project Work',
                        subtitle: 'Are you sure you want to delete this work?',
                        content: Text(
                          '${item.projectWorkName} (${item.projectWorkId})',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        isIrreversible: true,
                        onDelete: () {
                          context.read<ProjectWorksProvider>().deleteWork(projectWorkId: item.projectWorkId);
                          if (!context.mounted) return;
                          Navigator.pop(context);
                        },
                      ),
                    )
                : null,
            onAuditHistory: provider.hasAuditViewPermission
                ? () => _openHistoryByIdModal(context, id: item.projectWorkId)
                : null,
          );
        },
      ),
    );
  }

  // ── Tab 2: Statistics ──────────────────────────────────────────────────────

  Widget _buildStatisticsTab(ProjectWorksProvider provider) {
    if (!provider.hasProjectViewPermission &&
        provider.projectDetailStatus != ProjectWorksStatus.loading) {
      return NoPermissionDialog(
        requiredPermission: PermissionCheckRequest(
          PermissionFeature.project,
          PermissionAction.view,
        ),
      );
    }

    if (provider.projectDetailStatus == ProjectWorksStatus.loading ||
        provider.projectDetailStatus == ProjectWorksStatus.initial) {
      return const Center(child: CircularProgressIndicator());
    }

    final stats = provider.projectDetail?.statistics;
    if (stats == null) {
      return const Center(child: Text('No statistics available.'));
    }

    final total = stats.totalWorks;
    final breakdown = stats.statusBreakdown;

    final completed = (breakdown['completed'] ?? 0) + (breakdown['closed'] ?? 0);
    final overallRatio = total > 0 ? completed / total : 0.0;

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Work Status Breakdown',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            'Total Works: $total',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          ...breakdown.entries.map((entry) {
            final count = entry.value;
            final ratio = total > 0 ? count / total : 0.0;
            final color = _workStatusColor(entry.key);
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _statusLabel(entry.key),
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ),
                      Text(
                        '$count / $total',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: ratio,
                      minHeight: 8,
                      backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                      valueColor: AlwaysStoppedAnimation<Color>(color),
                    ),
                  ),
                ],
              ),
            );
          }),

          const Divider(height: 32),

          Text(
            'Overall Completion',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${(overallRatio * 100).toStringAsFixed(1)}% (Completed + Closed)',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              Text(
                '$completed / $total',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: overallRatio,
              minHeight: 12,
              backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
              valueColor: AlwaysStoppedAnimation<Color>(Colors.green),
            ),
          ),
        ],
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

// ─── Work List Tile ────────────────────────────────────────────────────────

class _WorkListTile extends StatelessWidget {
  final ProjectWorkListItem item;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onAuditHistory;

  const _WorkListTile({
    required this.item,
    this.onEdit,
    this.onDelete,
    this.onAuditHistory,
  });

  @override
  Widget build(BuildContext context) {
    final statusColor = _workStatusColor(item.projectWorkStatus);

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(12, 8, 0, 8),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: [
                GenericChip(
                  label: item.projectWorkId,
                  color: AppTheme.secondaryColor.toMaterialColor.shade700,
                ),

                GenericChip(label: item.statusDisplay, color: statusColor),
              ],
            ),

            Text(
              item.projectWorkName,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 6),

            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: ShapeDecoration(
                shape: RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                color: Theme.of(context).colorScheme.surfaceDim
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 4),
                  TitleValueText(
                    title: 'Due: ',
                    value: item.expectedDeliveryDate ?? 'N/A',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 2),
                  TitleValueText(
                    title: 'Created: ',
                    value: item.createdAt,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),

            if (item.isOverdue)...[
              const SizedBox(height: 6),
              const GenericChip(label: 'Overdue', color: AppTheme.dangerColor),
            ],

          ],
        ),
        trailing: (onEdit != null || onDelete != null || onAuditHistory != null)
            ? PopupMenuButton(
                padding: EdgeInsets.zero,
                itemBuilder: (context) {
                  final menuItems = <PopupMenuEntry<dynamic>>[];

                  if (onAuditHistory != null) {
                    menuItems.add(PopupMenuItem(
                      onTap: () => WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (!context.mounted) return;
                        onAuditHistory!();
                      }),
                      child: const Text('View Audit History'),
                    ));
                  }

                  if (onEdit != null) {
                    menuItems.add(PopupMenuItem(
                      onTap: () => WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (!context.mounted) return;
                        onEdit!();
                      }),
                      child: const Text('Edit'),
                    ));
                  }

                  if (onDelete != null) {
                    menuItems.add(PopupMenuItem(
                      onTap: () => WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (!context.mounted) return;
                        onDelete!();
                      }),
                      child: const Text('Delete'),
                    ));
                  }

                  return menuItems;
                },
              )
            : null,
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

// ─── Project Work Form Modal ───────────────────────────────────────────────

enum _WorkFormMode { create, edit }

class _ProjectWorkFormModal extends StatefulWidget {
  final _WorkFormMode mode;
  final String projectCode;
  final ProjectWorkListItem? existing;

  const _ProjectWorkFormModal({
    required this.mode,
    required this.projectCode,
    this.existing,
  });

  @override
  State<_ProjectWorkFormModal> createState() => _ProjectWorkFormModalState();
}

class _ProjectWorkFormModalState extends State<_ProjectWorkFormModal> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  String? _selectedStatus;

  bool get _isCreate => widget.mode == _WorkFormMode.create;

  @override
  void initState() {
    super.initState();
    if (widget.existing != null) {
      _nameController.text = widget.existing!.projectWorkName;
      _selectedStatus = widget.existing!.projectWorkStatus;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  bool get _canSubmit {
    if (_isCreate) return _nameController.text.trim().isNotEmpty;
    return _nameController.text.trim().isNotEmpty;
  }

  static const List<String> _statusOptions = [
    'pending', 'planned', 'in_progress', 'paused', 'delayed', 'cancelled', 'completed', 'closed',
  ];

  String _statusLabel(String key) => key.replaceAll('_', ' ').split(' ').map((w) {
        if (w.isEmpty) return w;
        return '${w[0].toUpperCase()}${w.substring(1)}';
      }).join(' ');

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsetsGeometry.symmetric(horizontal: 16, vertical: 8),
        child: Form(
          key: _formKey,
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Row(
                  children: [
                    Icon(_isCreate ? Icons.add_circle_outline : Icons.edit_outlined),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _isCreate ? 'Create Project Work' : 'Edit Project Work',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              const SliverToBoxAdapter(child: Divider()),
              SliverPadding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                sliver: SliverList.list(
                  children: [
                    textFormField(
                      context: context,
                      controller: _nameController,
                      label: 'Work Name',
                      isRequired: true,
                      hint: 'Enter work name',
                      onChanged: (_) => setState(() {}),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) return 'This field is required';
                        return null;
                      },
                    ),
                    if (!_isCreate) ...[
                      const SizedBox(height: 16),
                      SearchFilterDropdown(
                        isDense: false,
                        label: 'Status',
                        isRequired: true,
                        icon: Icons.flag_outlined,
                        defaultValue: _selectedStatus != null ? _statusLabel(_selectedStatus!) : 'Select Status',
                        selectedValue: _selectedStatus != null ? _statusLabel(_selectedStatus!) : null,
                        values: _statusOptions.map(_statusLabel).toList(),
                        onChanged: (value) {
                          if (value == null) return;
                          final key = _statusOptions.firstWhere(
                            (s) => _statusLabel(s) == value,
                            orElse: () => '',
                          );
                          if (key.isNotEmpty) setState(() => _selectedStatus = key);
                        },
                      ),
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
                      onPressed: !_canSubmit
                          ? null
                          : () {
                              final ok = _formKey.currentState?.validate() ?? true;
                              if (!ok) return;
                              final payload = <String, dynamic>{
                                if (_isCreate) 'project': widget.projectCode,
                                'project_work_name': _nameController.text.trim(),
                                if (!_isCreate && _selectedStatus != null)
                                  'project_work_status': _selectedStatus,
                              };
                              Navigator.pop(context, payload);
                            },
                      icon: const Icon(Icons.save_outlined),
                      label: Text(_isCreate ? 'Create Work' : 'Save Changes'),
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
