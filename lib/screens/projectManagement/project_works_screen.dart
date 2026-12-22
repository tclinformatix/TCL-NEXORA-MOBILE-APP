import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:nexora/modals/audit_history_by_id_modal.dart';
import 'package:nexora/modals/audit_history_modal.dart';
import 'package:nexora/providers/projectManagementProviders/project_works_provider.dart';
import 'package:nexora/screens/projectManagement/boq_management_screen.dart';
import 'package:nexora/screens/projectManagement/projects_screen.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/widgets/dialogs/confirmation_dialogs.dart';
import 'package:nexora/widgets/filters/searchable_dropdown.dart';
import 'package:nexora/widgets/general/chips.dart';
import 'package:nexora/widgets/general/custom_sliver_app_bar.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:nexora/widgets/general/infinite_scroll.dart';
import 'package:nexora/widgets/general/text_item_display_widgets.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import 'package:nexora/widgets/general/app_pickers.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../models/permission_models.dart';
import '../../models/projectManagement/project/project_models.dart';
import '../../models/projectManagement/project/project_works_models.dart';
import '../../routes/app_routes.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/color_utils.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../utils/date_formats.dart';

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
  Timer? _searchDebounce;
  bool _filtersExpanded = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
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
    showAppSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => const AuditHistoryModal(
        baseEndpoint: ApiEndpoints.projectWorksModelHistory,
        fallbackModelName: 'Project Work',
      ),
    );
  }

  void _openHistoryByIdModal(
    BuildContext context, {
    required ProjectWorkListItem projectWork,
  }) {
    showAppSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<ProjectWorksProvider>(
        builder: (context, provider, child) {
          return AuditHistoryByIdModal(
            fetchAuditHistory: () =>
                provider.fetchHistoryById(id: projectWork.projectWorkId),
            title: 'Project Work History',
            moduleHeaderWidget: _projectWorkHeader(projectWork),
            data: provider.historyById,
            status: provider.historyByIdStatus,
            error: provider.historyByIdError,
          );
        },
      ),
    );
  }

  Widget _projectWorkHeader(ProjectWorkListItem response) {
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
              response.projectWorkName,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            if (response.projectWorkId.isNotEmpty)
              GenericChip(
                label: response.projectWorkId,
                color: AppTheme.primaryColor,
              ),
          ],
        ),
        if (response.projectName.isNotEmpty)
          Text(
            '${response.projectName} (${response.projectCode})',
            style: Theme.of(context).textTheme.bodySmall,
          ),
      ],
    );
  }

  Future<void> _openWorkFormModal(
    BuildContext context, {
    ProjectWorkListItem? existing,
  }) async {
    final provider = context.read<ProjectWorksProvider>();
    final projectCode = widget.projectCode;

    if (existing == null) {
      // Create
      final result = await showAppSheet<Map<String, dynamic>>(
        context: context,
        useSafeArea: true,
        isScrollControlled: true,
        requestFocus: false,
        builder: (context) => _ProjectWorkFormModal(
          mode: _WorkFormMode.create,
          projectCode: projectCode,
        ),
      );
      if (result == null || !context.mounted) return;
      await provider.createWork(data: result);
    } else {
      // Edit
      final result = await showAppSheet<Map<String, dynamic>>(
        context: context,
        useSafeArea: true,
        isScrollControlled: true,
        requestFocus: false,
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
      projectTypeName: detail.projectType.typeName,
      companyName: detail.projectType.company.name,
      locationName: detail.projectLocation?.locationName ?? '',
      managerName: detail.manager?.employeeFullName ?? '',
      projectValue: detail.projectValue,
      worksCount: detail.statistics?.totalWorks ?? 0,
      createdAt: detail.createdAt ?? '',
    );

    final result = await showAppSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => ProjectFormModal(
        mode: ProjectFormMode.edit,
        companies: provider.companies,
        existingItem: existingListItem,
        existingDetail: detail,
        projectTypeId: detail.projectType.id,
        selectedCompanyId: detail.projectType.company.id,
        fetchUtilsForCompanyAndLocation:
            provider.fetchUtilsForCompanyAndLocation,
      ),
    );

    if (result == null || !context.mounted) return;
    await provider.updateProject(
      projectCode: detail.projectCode,
      projectName: result['project_name'] as String,
      originalProjectName: detail.projectName,
    );
  }

  Future<void> _openCreateBoqHeaderModal(
    BuildContext context,
    String projectName,
    String projectCode,
    String projectWorkName,
    String projectWorkId,
  ) async {
    final provider = context.read<ProjectWorksProvider>();

    final result = await showAppSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => BoqFormModal(
        mode: BoqFormMode.createFromWorkItem,
        selectedCompanyId: provider.companyId!,
        projectFromWorkItem: "$projectName ($projectCode)",
        projectWorkFromWorkItem: "$projectWorkName ($projectWorkId)",
        fetchProjectsForCompany: (_) async => const [],
        fetchProjectWorksForProject: (_, __) async => const [],
        previewCode: provider.previewBoqHeaderCode,
      ),
    );

    if (result == null || !context.mounted) return;
    await provider.createBoqHeader(data: result);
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
              tooltip: 'Back',
              icon: const Icon(Icons.arrow_back_ios_new_rounded),
              onPressed: () => AppRoutes.navigatorKey.currentState?.pop(),
            ),
            title: 'Project Works',
            subtitle: "Project: ${widget.projectCode}",
            appBarBottomWidget: PreferredSize(
              preferredSize: const Size.fromHeight(kToolbarHeight - 14),
              child: TabBar(
                controller: _tabController,
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                tabs: const [
                  TabHeader(
                    title: 'Project Works',
                    icon: Icons.work_outline_rounded,
                  ),
                  TabHeader(
                    title: 'Statistics',
                    icon: Icons.insert_chart_outlined_rounded,
                  ),
                ],
              ),
            ),
            actions: [
              IconButton(
                tooltip: 'Project Details',
                onPressed: () {
                  showDialog(
                    context: context,
                    builder: (context) {
                      return ProjectDetailsDialog(
                        onOpenEditModal: () => _openEditProjectModal(context),
                      );
                    },
                  );
                },
                icon: const Icon(Icons.info_outline_rounded),
              ),
            ],
          ),
        ],
        body: TabBarView(
          controller: _tabController,
          children: [
            _buildProjectWorksTab(provider),
            _buildStatisticsTab(provider),
          ],
        ),
      ),
    );
  }

  // ── Tab 1: Project Works ───────────────────────────────────────────────────

  Widget _buildProjectWorksTab(ProjectWorksProvider provider) {
    final displayedWorks = provider.works;

    return Scaffold(
      floatingActionButton: provider.worksStatus == DataUiStatus.loading
          ? null
          : displayedWorks.isNotEmpty &&
                provider.worksStatus == DataUiStatus.loaded
          ? provider.hasCreatePermission || provider.hasAuditViewModelPermission
                ? ExpandableFab(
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
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(16),
              ),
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
                CustomTextFormField(
                  controller: _searchController,
                  hint: 'Search works...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffix: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_searchController.text.isNotEmpty)
                        IconButton(
                          tooltip: 'Clear',
                          onPressed: _clearSearch,
                          icon: const Icon(Icons.close_rounded),
                        ),
                      IconButton(
                        onPressed: () => setState(
                          () => _filtersExpanded = !_filtersExpanded,
                        ),
                        icon: Badge(
                          isLabelVisible: provider.activeFilterCount > 0,
                          label: Text('${provider.activeFilterCount}'),
                          child: Icon(
                            _filtersExpanded
                                ? Icons.filter_alt_rounded
                                : Icons.filter_alt_outlined,
                          ),
                        ),
                        tooltip: _filtersExpanded
                            ? 'Hide Filters'
                            : 'Open Filters',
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
                          child: SearchableDropdown(
                            isDense: false,
                            label: 'Status',
                            icon: Icons.flag_outlined,
                            width: double.infinity,
                            defaultValue: 'All Statuses',
                            selectedValue: provider.selectedStatus != null
                                ? _statusLabel(provider.selectedStatus!)
                                : null,
                            values: _statusOptions
                                .map((s) => _statusLabel(s))
                                .toList(),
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
          Expanded(child: _buildWorksList(provider, displayedWorks)),
        ],
      ),
    );
  }

  static const List<String> _statusOptions = [
    'pending',
    'planned',
    'in_progress',
    'paused',
    'delayed',
    'cancelled',
    'completed',
    'closed',
  ];

  String _statusLabel(String key) {
    return key
        .replaceAll('_', ' ')
        .split(' ')
        .map((w) {
          if (w.isEmpty) return w;
          return '${w[0].toUpperCase()}${w.substring(1)}';
        })
        .join(' ');
  }

  Widget _buildRefreshableState({required Widget child}) {
    return RefreshIndicator(
      onRefresh: _refresh,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverFillRemaining(
            hasScrollBody: false,
            child: Center(child: child),
          ),
        ],
      ),
    );
  }

  Widget _buildWorksList(
    ProjectWorksProvider provider,
    List<ProjectWorkListItem> items,
  ) {
    if (provider.worksStatus == DataUiStatus.loading ||
        provider.worksStatus == DataUiStatus.initial) {
      return const GenericSkeletonLoader(itemCount: 6, itemHeight: 80);
    }

    if (!provider.hasViewPermission) {
      return _buildRefreshableState(
        child: NoPermissionDialog(
          requiredPermission: PermissionCheckRequest(
            PermissionFeature.projectWorks,
            PermissionAction.view,
          ),
        ),
      );
    }

    if (provider.worksStatus == DataUiStatus.error) {
      return _buildRefreshableState(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(provider.worksError ?? 'Failed to load project works'),
        ),
      );
    }

    if (items.isEmpty) {
      final isFiltered =
          _searchController.text.isNotEmpty || provider.selectedStatus != null;
      return _buildRefreshableState(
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
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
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
      child: InfiniteScroll(
        list: provider.list,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverList.builder(
              itemCount: items.length,
              itemBuilder: (context, index) {
                final item = items[index];
                return _WorkListTile(
                  item: item,
                  onViewBoqItems:
                      provider.hasBoqItemsViewPermission &&
                          item.boqHeaderPk != null
                      ? () => AppRoutes.navigatorKey.currentState?.pushNamed(
                          AppRoutes.boqItems,
                          arguments: {
                            'boqHeaderId': item.boqHeaderPk,
                            'companyId': provider.companyId,
                          },
                        )
                      : null,
                  onCreateBoq: provider.hasBoqHeaderCreatePermission
                      ? () => _openCreateBoqHeaderModal(
                          context,
                          item.projectName,
                          item.projectCode,
                          item.projectWorkName,
                          item.projectWorkId,
                        )
                      : null,
                  onEdit: provider.hasEditPermission
                      ? () => _openWorkFormModal(context, existing: item)
                      : null,
                  onDelete: provider.hasDeletePermission
                      ? () => showAppDialog(
                          context: context,
                          builder: (context) => DeleteDialog(
                            title: 'Delete Project Work',
                            subtitle:
                                'Are you sure you want to delete this work?',
                            content: Text(
                              '${item.projectWorkName} (${item.projectWorkId})',
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(fontWeight: FontWeight.bold),
                            ),
                            isIrreversible: true,
                            onDelete: () {
                              context.read<ProjectWorksProvider>().deleteWork(
                                projectWorkId: item.projectWorkId,
                              );
                              if (!context.mounted) return;
                              Navigator.pop(context);
                            },
                          ),
                        )
                      : null,
                  onAuditHistory: provider.hasAuditViewPermission
                      ? () => _openHistoryByIdModal(context, projectWork: item)
                      : null,
                );
              },
            ),
            PagedListFooter(list: provider.list),
          ],
        ),
      ),
    );
  }

  // ── Tab 2: Statistics ──────────────────────────────────────────────────────

  Widget _buildStatisticsTab(ProjectWorksProvider provider) {
    if (provider.projectDetailStatus == DataUiStatus.loading ||
        provider.projectDetailStatus == DataUiStatus.initial) {
      return const Center(child: CircularProgressIndicator());
    }

    if (!provider.hasProjectViewPermission) {
      return _buildRefreshableState(
        child: NoPermissionDialog(
          requiredPermission: PermissionCheckRequest(
            PermissionFeature.project,
            PermissionAction.view,
          ),
        ),
      );
    }

    final stats = provider.projectDetail?.statistics;
    if (stats == null) {
      return _buildRefreshableState(
        child: const Text('No statistics available.'),
      );
    }

    final total = stats.totalWorks;
    final breakdown = stats.statusBreakdown;

    final totalCompletedOrClosed =
        (breakdown['completed'] ?? 0) + (breakdown['closed'] ?? 0);
    final overallRatio = total > 0 ? totalCompletedOrClosed / total : 0.0;

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        padding: const EdgeInsets.all(16),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          Text(
            'Statistics',
            style: Theme.of(
              context,
            ).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.bold),
          ),

          const SizedBox(height: 16),

          Builder(
            builder: (context) {
              final currentScale = MediaQuery.textScalerOf(context).scale(1.0);
              final count = currentScale > 1.4 ? 2 : 3;
              final double aspectRatio = currentScale > 1.4 ? 2 : 1.2;
              return GridView.count(
                padding: EdgeInsets.zero,
                crossAxisCount: count,
                shrinkWrap: true,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
                physics: const NeverScrollableScrollPhysics(),
                childAspectRatio: aspectRatio,
                children: [
                  _statsKpiTile('Total', 'total', total),
                  _statsKpiTile(
                    'Pending',
                    'pending',
                    breakdown['pending'] ?? 0,
                  ),
                  _statsKpiTile(
                    'In Progress',
                    'in_progress',
                    breakdown['in_progress'] ?? 0,
                  ),
                  _statsKpiTile(
                    'Delayed',
                    'delayed',
                    breakdown['delayed'] ?? 0,
                  ),
                  _statsKpiTile(
                    'Completed',
                    'completed',
                    breakdown['completed'] ?? 0,
                  ),
                  _statsKpiTile(
                    'Cancelled',
                    'cancelled',
                    breakdown['cancelled'] ?? 0,
                  ),
                ],
              );
            },
          ),

          const SizedBox(height: 24),

          ...breakdown.entries.map((entry) {
            final count = entry.value;
            final ratio = total > 0 ? count / total : 0.0;
            final color = _workStatusColor(entry.key);
            final percentage = (ratio * 100).toStringAsFixed(1);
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
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ),
                      Text(
                        '$count / $total ($percentage%)',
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
                      backgroundColor: Theme.of(
                        context,
                      ).colorScheme.surfaceContainerHighest,
                      color: color,
                    ),
                  ),
                ],
              ),
            );
          }),

          const Divider(height: 32),

          Row(
            children: [
              Expanded(
                child: Text(
                  'Overall Completion',
                  style: Theme.of(
                    context,
                  ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${(overallRatio * 100).toStringAsFixed(1)}%',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: overallRatio,
              minHeight: 12,
              backgroundColor: Theme.of(
                context,
              ).colorScheme.surfaceContainerHighest,
              color: Colors.green,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${(breakdown['completed'] ?? 0) + (breakdown['closed'] ?? 0)} works completed or closed',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${total - totalCompletedOrClosed} Remaining',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statsKpiTile(String title, String statusKey, int value) {
    return Container(
      constraints: const BoxConstraints(minHeight: 90),
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(8),
        ),
        color: Colors.blueGrey.withAlpha(40),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(title, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 4),
            Text(
              value.toString(),
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: _workStatusColor(statusKey),
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _workStatusColor(String statusKey) {
    return switch (statusKey) {
      'total' => Colors.blue,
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

// ── Tab 0: Project Details ─────────────────────────────────────────────────

class ProjectDetailsDialog extends StatelessWidget {
  final VoidCallback onOpenEditModal;

  const ProjectDetailsDialog({super.key, required this.onOpenEditModal});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ProjectWorksProvider>();

    if (!provider.hasProjectViewPermission &&
        provider.projectDetailStatus != DataUiStatus.loading &&
        provider.projectDetailStatus != DataUiStatus.initial) {
      return NoPermissionDialog(
        requiredPermission: PermissionCheckRequest(
          PermissionFeature.project,
          PermissionAction.view,
        ),
      );
    }

    final detail = provider.projectDetail;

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
                      'Project Details',
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),

                  IconButton(
                    tooltip: 'Refresh',
                    onPressed: provider.fetchProjectDetail,
                    icon: const Icon(Icons.refresh_rounded),
                  ),

                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),

              const SizedBox(height: 8),

              if (provider.projectDetailStatus == DataUiStatus.loading ||
                  provider.projectDetailStatus == DataUiStatus.initial) ...[
                const SizedBox(
                  height: 200,
                  child: Center(child: CircularProgressIndicator()),
                ),
              ] else if (provider.projectDetailStatus ==
                  DataUiStatus.error) ...[
                SizedBox(
                  height: 200,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        provider.projectDetailError ??
                            'Failed to load project details',
                      ),
                    ),
                  ),
                ),
              ] else if (detail != null) ...[
                GenericChip(
                  label: detail.projectCode,
                  color: AppTheme.secondaryColor.toMaterialColor.shade700,
                ),
                Text(
                  detail.projectName,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                ),

                const SizedBox(height: 6),

                TitleValueText(
                  title: 'Short Name:',
                  value: detail.shortName ?? 'N/A',
                ),

                TitleValueText(
                  title: 'Type:',
                  value: detail.projectType.typeName,
                ),

                TitleValueText(
                  title: 'Company:',
                  value: detail.projectType.company.name,
                ),

                TitleValueText(
                  title: 'Location:',
                  value: detail.projectLocation?.locationName ?? 'N/A',
                ),

                TitleValueText(
                  title: 'Manager:',
                  value: detail.manager?.employeeFullName ?? 'N/A',
                ),

                TitleValueText(
                  title: 'Value:',
                  value: detail.projectValue ?? 'N/A',
                ),

                TitleValueText(
                  title: 'Created:',
                  value: detail.createdAt != null
                      ? _date(
                          detail.createdAt!,
                          'dd MMM yyyy, hh:mm a',
                          local: true,
                        )
                      : 'N/A',
                ),

                TitleValueText(
                  title: 'Updated:',
                  value: detail.updatedAt != null
                      ? _date(
                          detail.updatedAt!,
                          'dd MMM yyyy, hh:mm a',
                          local: true,
                        )
                      : 'N/A',
                ),

                if (provider.hasProjectUpdatePermission) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.only(top: 16),
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        onOpenEditModal();
                      },
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Edit Project'),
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

// ─── Work List Tile ────────────────────────────────────────────────────────

class _WorkListTile extends StatelessWidget {
  final ProjectWorkListItem item;
  final VoidCallback? onViewBoqItems;
  final VoidCallback? onCreateBoq;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onAuditHistory;

  const _WorkListTile({
    required this.item,
    this.onViewBoqItems,
    this.onCreateBoq,
    this.onEdit,
    this.onDelete,
    this.onAuditHistory,
  });

  @override
  Widget build(BuildContext context) {
    final statusColor = _workStatusColor(item.projectWorkStatus);

    return InkWell(
      onTap: () {
        if (onViewBoqItems != null) {
          onViewBoqItems!();
        } else if (onCreateBoq != null) {
          onCreateBoq!();
        }
      },
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: ListTile(
          contentPadding: const EdgeInsets.fromLTRB(10, 4, 0, 4),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 4,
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

              const SizedBox(height: 4),

              Text(
                item.projectWorkName,
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
            ],
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 6),

              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: ShapeDecoration(
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  color: Colors.blueGrey.withAlpha(40),
                ),
                child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.start,
                  spacing: 24,
                  runSpacing: 4,
                  children: [
                    TitleValueText(
                      title: 'Due: ',
                      value: item.expectedDeliveryDate ?? 'N/A',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    TitleValueText(
                      title: 'Created: ',
                      value: item.createdAt,
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                  ],
                ),
              ),

              if (item.isOverdue) ...[
                const SizedBox(height: 6),
                const GenericChip(
                  label: 'Overdue',
                  color: AppTheme.dangerColor,
                ),
              ],
            ],
          ),
          trailing:
              (onEdit != null || onDelete != null || onAuditHistory != null)
              ? PopupMenuButton(
                  padding: EdgeInsets.zero,
                  itemBuilder: (context) {
                    final menuItems = <PopupMenuEntry<dynamic>>[];

                    if (onViewBoqItems != null) {
                      menuItems.add(
                        PopupMenuItem(
                          onTap: () =>
                              WidgetsBinding.instance.addPostFrameCallback((_) {
                                if (!context.mounted) return;
                                onViewBoqItems!();
                              }),
                          child: const Text('BOQ Items'),
                        ),
                      );
                    } else if (onCreateBoq != null) {
                      menuItems.add(
                        PopupMenuItem(
                          onTap: () =>
                              WidgetsBinding.instance.addPostFrameCallback((_) {
                                if (!context.mounted) return;
                                onCreateBoq!();
                              }),
                          child: const Text('Create BOQ'),
                        ),
                      );
                    }

                    if (onEdit != null) {
                      menuItems.add(
                        PopupMenuItem(
                          onTap: () =>
                              WidgetsBinding.instance.addPostFrameCallback((_) {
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
                          onTap: () =>
                              WidgetsBinding.instance.addPostFrameCallback((_) {
                                if (!context.mounted) return;
                                onDelete!();
                              }),
                          child: const Text('Delete'),
                        ),
                      );
                    }

                    if (onAuditHistory != null) {
                      menuItems.add(
                        PopupMenuItem(
                          onTap: () =>
                              WidgetsBinding.instance.addPostFrameCallback((_) {
                                if (!context.mounted) return;
                                onAuditHistory!();
                              }),
                          child: const Text('View Audit History'),
                        ),
                      );
                    }

                    return menuItems;
                  },
                )
              : null,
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
  final TextEditingController _expectedDeliveryDateController =
      TextEditingController();
  DateTime? _expectedDeliveryDate;
  String? _selectedStatus;

  bool get _isCreate => widget.mode == _WorkFormMode.create;

  @override
  void initState() {
    super.initState();
    if (widget.existing != null) {
      _nameController.text = widget.existing!.projectWorkName;
      _expectedDeliveryDate = DateTime.tryParse(
        widget.existing!.expectedDeliveryDate ?? '',
      );
      if (_expectedDeliveryDate != null) {
        _expectedDeliveryDateController.text = DateFormat(
          'dd-MM-yyyy',
        ).format(_expectedDeliveryDate!);
      }
      _selectedStatus = widget.existing!.projectWorkStatus;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _expectedDeliveryDateController.dispose();
    super.dispose();
  }

  bool get _canSubmit {
    if (_isCreate) {
      return _nameController.text.trim().isNotEmpty;
    }
    return _nameController.text.trim().isNotEmpty && _selectedStatus != null;
  }

  static const List<String> _statusOptions = [
    'pending',
    'planned',
    'in_progress',
    'paused',
    'delayed',
    'cancelled',
    'completed',
    'closed',
  ];

  String _statusLabel(String key) => key
      .replaceAll('_', ' ')
      .split(' ')
      .map((w) {
        if (w.isEmpty) return w;
        return '${w[0].toUpperCase()}${w.substring(1)}';
      })
      .join(' ');

  @override
  Widget build(BuildContext context) {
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
              SliverToBoxAdapter(
                child: Row(
                  children: [
                    Icon(
                      _isCreate
                          ? Icons.add_circle_outline
                          : Icons.edit_outlined,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _isCreate ? 'Create Project Work' : 'Edit Project Work',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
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
                    Text(
                      'Project',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    const SizedBox(height: 8),
                    InputDecorator(
                      decoration: const InputDecoration(
                        isDense: true,
                        enabled: false,
                      ),
                      child: Text(
                        widget.projectCode,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),

                    const SizedBox(height: 2),

                    Text(
                      'Work will be added under this project.',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),

                    const SizedBox(height: 16),

                    CustomTextFormField(
                      controller: _nameController,
                      label: 'Work Name',
                      isRequired: true,
                      hint: 'Enter work name',
                      onChanged: (_) => setState(() {}),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'This field is required';
                        }
                        return null;
                      },
                    ),

                    const SizedBox(height: 16),

                    CustomTextFormField(
                      controller: _expectedDeliveryDateController,
                      label: 'Expected Delivery Date',
                      hint: 'dd-mm-yyyy',
                      onTap: () async {
                        final date = await showAppDatePicker(
                          context: context,
                          initialDate: DateTime.now(),
                          firstDate: DateTime.now(),
                          lastDate: DateTime(2100),
                        );
                        if (date != null) {
                          setState(() {
                            _expectedDeliveryDate = date;
                            _expectedDeliveryDateController.text = dateFormat(
                              'dd-MM-yyyy',
                            ).format(date);
                          });
                        }
                      },
                    ),

                    if (!_isCreate) ...[
                      const SizedBox(height: 16),
                      SearchableDropdown(
                        isDense: false,
                        label: 'Status',
                        isRequired: true,
                        icon: Icons.flag_outlined,
                        defaultValue: _selectedStatus != null
                            ? _statusLabel(_selectedStatus!)
                            : 'Select Status',
                        selectedValue: _selectedStatus != null
                            ? _statusLabel(_selectedStatus!)
                            : null,
                        values: _statusOptions.map(_statusLabel).toList(),
                        onChanged: (value) {
                          if (value == null) return;
                          final key = _statusOptions.firstWhere(
                            (s) => _statusLabel(s) == value,
                            orElse: () => '',
                          );
                          if (key.isNotEmpty) {
                            setState(() => _selectedStatus = key);
                          }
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
                              final ok =
                                  _formKey.currentState?.validate() ?? true;
                              if (!ok) return;
                              final payload = <String, dynamic>{
                                'project_work_name': _nameController.text
                                    .trim(),
                              };
                              if (_isCreate) {
                                payload['project'] = widget.projectCode;
                              }
                              if (_expectedDeliveryDate != null) {
                                payload['expected_delivery_date'] = dateFormat(
                                  'yyyy-MM-dd',
                                ).format(_expectedDeliveryDate!);
                              }
                              if (!_isCreate && _selectedStatus != null) {
                                payload['project_work_status'] =
                                    _selectedStatus;
                              }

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

/// [raw] in [format], or [raw] itself when it is not a date.
String _date(String raw, String format, {bool local = false}) {
  final parsed = DateTime.tryParse(raw);
  if (parsed == null) return raw.isEmpty ? '—' : raw;
  return dateFormat(format).format(local ? parsed.toLocal() : parsed);
}
