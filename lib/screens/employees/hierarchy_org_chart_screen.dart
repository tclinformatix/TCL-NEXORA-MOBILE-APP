import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/employee/employee_common_models.dart';
import '../../models/employee/employee_hierarchy_models.dart';
import '../../models/employee/employee_list_models.dart';
import '../../models/permission_models.dart';
import '../../providers/employeeProviders/hierarchy_org_chart_provider.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/filters/company_filter_dropdown.dart';
import '../../widgets/filters/entity_filter_dropdown.dart';
import '../../widgets/filters/feature_filter_drawer.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import 'utils/hierarchy_navigation.dart';
import 'utils/hierarchy_widgets.dart';
import 'utils/org_chart_canvas.dart';
import 'utils/org_chart_panel.dart';

/// Org Chart: the company's reporting graph (or one employee's managers and
/// reports) on a canvas that fills the page. Location, department, the focused
/// employee and the options that shape the chart are in the filter drawer; the
/// button over the canvas opens it full screen with every control.
///
/// The page does not scroll: the canvas is what pans and zooms.
class HierarchyOrgChartScreen extends StatefulWidget {
  const HierarchyOrgChartScreen({super.key});

  @override
  State<HierarchyOrgChartScreen> createState() =>
      _HierarchyOrgChartScreenState();
}

class _HierarchyOrgChartScreenState extends State<HierarchyOrgChartScreen> {
  final _controller = OrgChartViewportController();

  // Owned here rather than in the filter drawer, so EntityFilterDropdown keeps
  // showing a server-searched pick when the drawer is reopened.
  final _companySearchController = TextEditingController();
  final _locationSearchController = TextEditingController();
  final _departmentSearchController = TextEditingController();
  final _employeeSearchController = TextEditingController();

  final Map<TextEditingController, Timer?> _debounce = {};

  @override
  void initState() {
    super.initState();
    _listenToSearch(
      _locationSearchController,
      (provider, text) => provider.searchLocations(text),
    );
    _listenToSearch(
      _departmentSearchController,
      (provider, text) => provider.searchDepartments(text),
    );
    _listenToSearch(
      _employeeSearchController,
      (provider, text) => provider.searchEmployees(text),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<HierarchyOrgChartProvider>();
      provider.resetDataAndState();
      await provider.checkActionPermissions(
        context: context,
        forceRefresh: true,
      );
      if (!mounted || !provider.hasViewPermission) return;
      await provider.fetchUtils();
    });
  }

  /// SearchableDropdown's search box has no onChanged of its own, so the
  /// server-side search is driven by listening on the controller.
  void _listenToSearch(
    TextEditingController controller,
    Future<void> Function(HierarchyOrgChartProvider provider, String text)
    search,
  ) {
    controller.addListener(() {
      _debounce[controller]?.cancel();
      _debounce[controller] = Timer(const Duration(milliseconds: 500), () {
        if (!mounted) return;
        search(context.read<HierarchyOrgChartProvider>(), controller.text);
      });
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _companySearchController.dispose();
    _locationSearchController.dispose();
    _departmentSearchController.dispose();
    _employeeSearchController.dispose();
    for (final timer in _debounce.values) {
      timer?.cancel();
    }
    super.dispose();
  }

  Future<void> _reload() async {
    final provider = context.read<HierarchyOrgChartProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.fetchUtils(force: true);
    await provider.loadGraph();
  }

  /// What a card on this page offers: centre the chart on the person, or go to
  /// their page.
  List<OrgChartNodeAction> _nodeActions(
    HierarchyOrgChartProvider provider,
    HierarchyGraphNode node,
  ) {
    return [
      if (node.id != provider.focusId)
        OrgChartNodeAction(
          label: 'Focus on this employee',
          icon: Icons.center_focus_strong_outlined,
          onPressed: () => provider.focusOn(node.id, name: node.name),
        ),
      openProfileAction(node),
    ];
  }

  void _openFullScreen(HierarchyOrgChartProvider provider) {
    OrgChartFullScreenPage.open(
      context,
      chart: provider,
      title: 'Org Chart',
      subtitle: provider.scopeLabel,
      emptyText: _emptyText(provider),
      nodeActions: (node) => _nodeActions(provider, node),
    );
  }

  String _emptyText(HierarchyOrgChartProvider provider) => provider.isFocused
      ? 'This employee has no reporting lines yet.'
      : 'No reporting lines have been set up for this scope yet.';

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<HierarchyOrgChartProvider>();

    return AppShell(
      currentRoute: AppRoutes.employeeHierarchy,
      endDrawer: _buildFilters(),
      child: Builder(
        // The chart pans and zooms itself, so the page never scrolls: the app bar
        // is pinned and the body fills what is left under it.
        builder: (scaffoldContext) => CustomScrollView(
          physics: const NeverScrollableScrollPhysics(),
          slivers: [
            CustomSliverAppBar(
              floating: true,
              pinned: true,
              leading: IconButton(
                tooltip: 'Back',
                onPressed: () => AppRoutes.navigatorKey.currentState?.pop(),
                icon: const Icon(Icons.arrow_back_ios_new_rounded),
              ),
              title: 'Org Chart',
              subtitle: provider.selectedCompany?.name,
              actions: [
                if (provider.hasViewPermission &&
                    provider.selectedCompany != null)
                  IconButton(
                    tooltip: 'Refresh',
                    onPressed: provider.loadGraph,
                    icon: const Icon(Icons.refresh_rounded),
                  ),
                if (provider.hasViewPermission)
                  IconButton(
                    tooltip: 'Org Chart Filters',
                    color: provider.hasActiveFilters
                        ? AppTheme.dangerColor
                        : null,
                    onPressed: () =>
                        Scaffold.of(scaffoldContext).openEndDrawer(),
                    icon: Badge(
                      isLabelVisible: provider.activeFilterCount > 0,
                      label: Text('${provider.activeFilterCount}'),
                      child: const Icon(Icons.filter_alt_rounded),
                    ),
                  ),
              ],
            ),
            SliverFillRemaining(
              child: SafeArea(top: false, child: _body(provider)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _body(HierarchyOrgChartProvider provider) {
    if (provider.permissionStatus == DataUiStatus.initial ||
        provider.permissionStatus == DataUiStatus.loading ||
        provider.utilsStatus == DataUiStatus.loading) {
      return const GenericSkeletonLoader(itemCount: 5, itemHeight: 110);
    }
    if (!provider.hasViewPermission) {
      return Center(
        child: NoPermissionDialog(
          requiredPermission: PermissionCheckRequest(
            PermissionFeature.employeeHierarchy,
            PermissionAction.view,
          ),
        ),
      );
    }
    if (provider.utilsStatus == DataUiStatus.error) {
      return _message(
        provider.utilsError ?? 'Failed to load filters',
        onRetry: _reload,
      );
    }
    if (provider.selectedCompany == null) {
      return _message(
        'No Company Selected.\nSelect a company from filters to draw its '
        'org chart.',
      );
    }

    return Column(
      children: [
        OrgChartScopeBar(
          scopeLabel: provider.scopeLabel,
          graph: provider.graph,
          onClearFocus: provider.isFocused
              ? () => provider.focusOn(null)
              : null,
        ),
        Expanded(
          child: Card(
            margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            clipBehavior: Clip.antiAlias,
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: Theme.of(context).dividerColor),
            ),
            child: OrgChartPanel(
              chart: provider,
              controller: _controller,
              emptyText: _emptyText(provider),
              nodeActions: (node) => _nodeActions(provider, node),
              onOpenFullScreen: () => _openFullScreen(provider),
            ),
          ),
        ),
      ],
    );
  }

  Widget _message(String text, {VoidCallback? onRetry}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 12,
          children: [
            Text(text, textAlign: TextAlign.center),
            if (onRetry != null)
              OutlinedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Retry'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double filterWidth = constraints.maxWidth > 600
            ? 300
            : constraints.maxWidth;
        return Consumer<HierarchyOrgChartProvider>(
          builder: (context, provider, _) {
            final optionsLoading =
                provider.optionsStatus == DataUiStatus.initial ||
                provider.optionsStatus == DataUiStatus.loading;
            final noCompany = provider.selectedCompanyId == null;
            return FeatureFilterDrawer(
              width: filterWidth,
              maxHeight: constraints.maxHeight,
              utilsStatus: provider.utilsStatus,
              utilsError: provider.utilsError,
              skeletonItemCount: 4,
              onReset: () {
                provider.resetFilters();
                setState(() {
                  for (final controller in [
                    _companySearchController,
                    _locationSearchController,
                    _departmentSearchController,
                    _employeeSearchController,
                  ]) {
                    controller.clear();
                  }
                });
              },
              children: [
                CompanyFilterDropdown<EmployeeCompanyOption>(
                  isDense: true,
                  width: filterWidth,
                  items: provider.companies,
                  displayText: (c) => c.name,
                  idOf: (c) => c.id,
                  selectedId: provider.selectedCompanyId,
                  searchController: _companySearchController,
                  filterLocally: true,
                  onChanged: (id) {
                    provider.selectCompany(id as int?);
                    _companySearchController.clear();
                    _locationSearchController.clear();
                    _departmentSearchController.clear();
                    _employeeSearchController.clear();
                  },
                ),
                EntityFilterDropdown<EmployeeLocationOption>(
                  isDense: true,
                  width: filterWidth,
                  label: 'Location',
                  icon: Icons.location_on_outlined,
                  defaultValue: 'All Locations',
                  enabled: !noCompany,
                  disabledHint: 'Select a company first',
                  items: provider.locations,
                  displayText: (l) => l.label,
                  idOf: (l) => l.id,
                  selectedId: provider.selectedLocationId,
                  searchController: _locationSearchController,
                  isLoading: optionsLoading,
                  hasMore: provider.locationsHasMore,
                  isLoadingMore: provider.locationsLoadingMore,
                  onLoadMore: provider.loadMoreLocations,
                  onChanged: (id) {
                    provider.selectLocation(id as int?);
                    _locationSearchController.clear();
                    _departmentSearchController.clear();
                    _employeeSearchController.clear();
                  },
                ),
                EntityFilterDropdown<HierarchyDepartmentOption>(
                  isDense: true,
                  width: filterWidth,
                  label: 'Department',
                  icon: Icons.apartment_outlined,
                  defaultValue: 'All Departments',
                  enabled: !noCompany,
                  disabledHint: 'Select a company first',
                  items: provider.departments,
                  displayText: (d) => d.label,
                  idOf: (d) => d.id,
                  selectedId: provider.selectedDepartmentId,
                  searchController: _departmentSearchController,
                  isLoading: optionsLoading,
                  hasMore: provider.departmentsHasMore,
                  isLoadingMore: provider.departmentsLoadingMore,
                  onLoadMore: provider.loadMoreDepartments,
                  onChanged: (id) {
                    provider.selectDepartment(id as int?);
                    _departmentSearchController.clear();
                    _employeeSearchController.clear();
                  },
                ),
                EntityFilterDropdown<HierarchyEmployeeOption>(
                  isDense: true,
                  width: filterWidth,
                  label: 'Focus on Employee',
                  icon: Icons.person_pin_circle_outlined,
                  defaultValue: 'Whole chart',
                  enabled: !noCompany,
                  disabledHint: 'Select a company first',
                  items: provider.employees,
                  displayText: (e) => e.label,
                  idOf: (e) => e.employeeId,
                  selectedId: provider.focusId,
                  searchController: _employeeSearchController,
                  isLoading: optionsLoading,
                  hasMore: provider.employeesHasMore,
                  isLoadingMore: provider.employeesLoadingMore,
                  onLoadMore: provider.loadMoreEmployees,
                  onChanged: (id) {
                    final employeeId = id as String?;
                    final name = provider.employees
                        .where((e) => e.employeeId == employeeId)
                        .firstOrNull
                        ?.fullName;
                    provider.focusOn(employeeId, name: name);
                    _employeeSearchController.clear();
                  },
                ),
                if (provider.isFocused) ...[
                  Text(
                    'A focused chart shows this person\'s managers and reports; '
                    'location and department do not narrow it.',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  EntityFilterDropdown<HierarchyDirection>(
                    isDense: true,
                    width: filterWidth,
                    label: 'Show',
                    icon: Icons.swap_vert_rounded,
                    defaultValue: HierarchyDirection.both.label,
                    items: HierarchyDirection.values,
                    displayText: (d) => d.label,
                    idOf: (d) => d.apiValue,
                    selectedId: provider.direction.apiValue,
                    onChanged: (id) => provider.setDirection(
                      HierarchyDirection.values.firstWhere(
                        (d) => d.apiValue == id,
                        orElse: () => HierarchyDirection.both,
                      ),
                    ),
                  ),
                  EntityFilterDropdown<int>(
                    isDense: true,
                    width: filterWidth,
                    label: 'Levels',
                    icon: Icons.layers_outlined,
                    defaultValue: 'All levels',
                    items: const [1, 2, 3, 4],
                    displayText: (n) => n == 1 ? '1 level' : '$n levels',
                    idOf: (n) => n,
                    selectedId: provider.depth,
                    onChanged: (id) => provider.setDepth(id as int?),
                  ),
                ],
                SwitchListTile.adaptive(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Include people who have left'),
                  subtitle: provider.isFocused
                      ? null
                      : const Text('And retired reporting lines'),
                  value: provider.includeInactive,
                  onChanged: noCompany ? null : provider.setIncludeInactive,
                ),
              ],
            );
          },
        );
      },
    );
  }
}
