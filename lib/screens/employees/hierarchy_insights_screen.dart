import 'package:flutter/cupertino.dart' show CupertinoSlidingSegmentedControl;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/employee/employee_common_models.dart';
import '../../models/employee/employee_hierarchy_models.dart';
import '../../models/permission_models.dart';
import '../../providers/employeeProviders/hierarchy_insights_provider.dart';
import '../../routes/app_routes.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/filters/company_filter_dropdown.dart';
import '../../widgets/filters/feature_filter_drawer.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/pagination_navigation_widget.dart';
import '../../widgets/general/text_item_display_widgets.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import 'modals/hierarchy_line_modals.dart';
import 'utils/hierarchy_widgets.dart';

enum _Mode { analytics, integrity }

/// The tabs of the integrity report: one per kind of problem, then the loops.
const _loopsTab = 'loops';

/// Analytics & Integrity. A sliding switch in the app bar picks between the
/// company's headline figures and the integrity check; the check is a tab for
/// each kind of problem, and each tab is a paginated list of its own.
///
/// The only thing either depends on is the company, so that is the one filter.
class HierarchyInsightsScreen extends StatefulWidget {
  const HierarchyInsightsScreen({super.key});

  @override
  State<HierarchyInsightsScreen> createState() =>
      _HierarchyInsightsScreenState();
}

class _HierarchyInsightsScreenState extends State<HierarchyInsightsScreen>
    with SingleTickerProviderStateMixin {
  static const _kinds = HierarchyIssueKind.values;

  late final TabController _tabs = TabController(
    length: _kinds.length + 1,
    vsync: this,
  );
  final _companySearchController = TextEditingController();
  final Map<Object, TextEditingController> _jumpControllers = {
    for (final kind in HierarchyIssueKind.values) kind: TextEditingController(),
  };

  _Mode _mode = _Mode.analytics;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<HierarchyInsightsProvider>();
      provider.resetDataAndState();
      await provider.checkActionPermissions(
        context: context,
        forceRefresh: true,
      );
      if (!mounted ||
          !provider.hasViewPermission ||
          !provider.hasAnalysisPermission) {
        return;
      }
      await provider.fetchUtils();
    });
  }

  @override
  void dispose() {
    _tabs.dispose();
    _companySearchController.dispose();
    for (final controller in _jumpControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _refresh() async {
    final provider = context.read<HierarchyInsightsProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasAnalysisPermission) return;
    if (provider.utilsStatus == DataUiStatus.loaded) {
      await provider.fetchAll();
    } else {
      await provider.fetchUtils(force: true);
    }
  }

  Future<void> _fix(
    HierarchyInsightsProvider provider,
    HierarchyIssueRow row,
  ) async {
    final company = provider.selectedCompany;
    final managerId = row.managerId;
    if (company == null || managerId == null) return;
    final result = await showModalBottomSheet<HierarchyReassignRequest>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => HierarchyReassignModal(
        repository: provider.repository,
        companyId: company.id,
        companies: provider.companies,
        presetFromManager: HierarchyEmployeeOption(
          employeeId: managerId,
          firstName: row.managerName ?? '',
          middleName: '',
          lastName: '',
        ),
      ),
    );
    if (result == null || !mounted) return;
    await provider.reassignManager(
      fromManagerId: result.fromManagerId,
      toManagerId: result.toManagerId,
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<HierarchyInsightsProvider>();
    final integrity = _mode == _Mode.integrity;
    final displaySizeRatio = 2.875 / MediaQuery.of(context).devicePixelRatio;
    final fontSizeRatio = 16 / MediaQuery.of(context).textScaler.scale(
      Theme.of(context).textTheme.bodyMedium!.fontSize!,
    );
    final spacingMultiplier = 1 / (displaySizeRatio * fontSizeRatio);

    return AppShell(
      canPop: true,
      currentRoute: AppRoutes.employeeHierarchy,
      endDrawer: _buildFilters(),
      child: Builder(
        builder: (scaffoldContext) => NestedScrollView(
          headerSliverBuilder: (context, _) => [
            CustomSliverAppBar(
              floating: true,
              pinned: true,
              leading: IconButton(
                tooltip: 'Back',
                onPressed: () => AppRoutes.navigatorKey.currentState?.pop(),
                icon: const Icon(Icons.arrow_back_ios_new_rounded),
              ),
              title: 'Analytics & Integrity',
              subtitle: provider.selectedCompany?.name,
              actions: [
                if (_ready(provider)) ...[
                  IconButton(
                    tooltip: 'Re-check',
                    onPressed: provider.fetchAll,
                    icon: const Icon(Icons.refresh_rounded),
                  ),
                  IconButton(
                    tooltip: 'Analytics & Integrity Filters',
                    onPressed: () =>
                        Scaffold.of(scaffoldContext).openEndDrawer(),
                    icon: const Icon(Icons.filter_alt_rounded),
                  ),
                ],
              ],
              appBarBottomWidget: _ready(provider)
                  ? PreferredSize(
                      preferredSize: Size.fromHeight(
                        integrity ? kToolbarHeight + (29*spacingMultiplier) : (kToolbarHeight*spacingMultiplier)-9,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildSwitch(provider),
                          if (integrity) _buildTabBar(provider),
                        ],
                      ),
                    )
                  : null,
            ),
          ],
          body: SafeArea(top: false, child: _body(provider)),
        ),
      ),
    );
  }

  bool _ready(HierarchyInsightsProvider provider) =>
      provider.permissionStatus == DataUiStatus.loaded &&
      provider.hasViewPermission &&
      provider.hasAnalysisPermission &&
      provider.utilsStatus == DataUiStatus.loaded &&
      provider.selectedCompany != null;

  Widget _buildSwitch(HierarchyInsightsProvider provider) {
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 4, 16, _mode == _Mode.integrity ? 4 : 8),
      child: SizedBox(
        width: double.infinity,
        child: CupertinoSlidingSegmentedControl<_Mode>(
          groupValue: _mode,
          onValueChanged: (mode) {
            if (mode != null) setState(() => _mode = mode);
          },
          children: {
            _Mode.analytics: const _SegmentLabel('Analytics'),
            _Mode.integrity: _SegmentLabel(
              provider.issueCount > 0
                  ? 'Integrity (${provider.issueCount})'
                  : 'Integrity',
            ),
          },
        ),
      ),
    );
  }

  Widget _buildTabBar(HierarchyInsightsProvider provider) {
    return TabBar(
      controller: _tabs,
      isScrollable: true,
      tabAlignment: TabAlignment.start,
      tabs: [
        for (final kind in _kinds)
          TabHeader(
            title: _title(kind.tabLabel, provider.sectionOf(kind).count),
            icon: _kindIcon(kind),
          ),
        TabHeader(
          title: _title('Loops', provider.integrity?.cycles.length ?? 0),
          icon: Icons.loop_rounded,
        ),
      ],
    );
  }

  static String _title(String label, int count) =>
      count > 0 ? '$label ($count)' : label;

  static IconData _kindIcon(HierarchyIssueKind kind) => switch (kind) {
    HierarchyIssueKind.employeesWithoutLine => Icons.person_off_outlined,
    HierarchyIssueKind.inactiveManagers => Icons.person_remove_alt_1_outlined,
    HierarchyIssueKind.managersWithoutLines => Icons.vertical_align_top_rounded,
    HierarchyIssueKind.duplicateLevels => Icons.difference_outlined,
    HierarchyIssueKind.selfReporting => Icons.replay_rounded,
  };

  Widget _body(HierarchyInsightsProvider provider) {
    if (provider.permissionStatus == DataUiStatus.initial ||
        provider.permissionStatus == DataUiStatus.loading ||
        provider.utilsStatus == DataUiStatus.loading) {
      return const GenericSkeletonLoader(itemCount: 5, itemHeight: 110);
    }
    if (!provider.hasViewPermission || !provider.hasAnalysisPermission) {
      return Center(
        child: NoPermissionDialog(
          requiredPermission: PermissionCheckRequest(
            PermissionFeature.employeeHierarchy,
            provider.hasViewPermission
                ? PermissionAction.analysis
                : PermissionAction.view,
          ),
        ),
      );
    }
    if (provider.utilsStatus == DataUiStatus.error) {
      return _Message(
        provider.utilsError ?? 'Failed to load filters',
        onRetry: () => provider.fetchUtils(force: true),
      );
    }
    if (provider.selectedCompany == null) {
      return const _Message(
        'No Company Selected.\nSelect a company from filters to see its '
        'reporting analytics.',
      );
    }
    return _mode == _Mode.analytics
        ? _buildAnalytics(provider)
        : TabBarView(
            controller: _tabs,
            children: [
              for (final kind in _kinds) _buildIssueTab(provider, kind),
              _buildLoopsTab(provider),
            ],
          );
  }

  // ── Analytics ─────────────────────────────────────────────────────────────

  Widget _buildAnalytics(HierarchyInsightsProvider provider) {
    final analytics = provider.analytics;
    final Widget content;
    if (provider.analyticsStatus == DataUiStatus.error) {
      content = _Message(
        provider.analyticsError ?? 'Failed to load the reporting analytics',
        onRetry: provider.fetchAnalytics,
      );
    } else if (analytics == null) {
      content = const GenericSkeletonLoader(itemCount: 4, itemHeight: 120);
    } else {
      content = ListView(
        key: const PageStorageKey('hierarchy_analytics'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [HierarchyAnalyticsView(analytics: analytics)],
      );
    }
    return RefreshIndicator(onRefresh: _refresh, child: content);
  }

  // ── Integrity ─────────────────────────────────────────────────────────────

  /// One kind of problem: its rows, a page at a time.
  Widget _buildIssueTab(
    HierarchyInsightsProvider provider,
    HierarchyIssueKind kind,
  ) {
    final section = provider.sectionOf(kind);
    final loadingAll =
        provider.integrityStatus == DataUiStatus.loading ||
        provider.integrityStatus == DataUiStatus.initial;
    final reloading = provider.loadingSection != null;

    Widget content;
    if (loadingAll) {
      content = const GenericSkeletonLoader(itemCount: 5, itemHeight: 110);
    } else if (provider.integrityStatus == DataUiStatus.error) {
      content = _Message(
        provider.integrityError ?? 'Failed to run the integrity check',
        onRetry: provider.fetchAll,
      );
    } else if (section.rows.isEmpty) {
      content = _Message(
        'Nothing to fix here.\n${kind.title}: none found.',
        icon: Icons.verified_outlined,
      );
    } else {
      final canFix =
          kind == HierarchyIssueKind.inactiveManagers &&
          provider.hasUpdatePermission;
      content = ListView.builder(
        key: PageStorageKey('hierarchy_issues_${kind.key}'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(top: 8, bottom: 16),
        itemCount: section.rows.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
              child: Text(
                kind.hint,
                style: Theme.of(context).textTheme.labelLarge,
              ),
            );
          }
          final row = section.rows[index - 1];
          return HierarchyIssueCard(
            kind: kind,
            row: row,
            onFix: canFix && row.managerId != null
                ? () => _fix(provider, row)
                : null,
          );
        },
      );
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      bottomNavigationBar: section.rows.isNotEmpty && !loadingAll
          ? PaginationNavigationWidget(
              currentPage: provider.pageOf(kind),
              totalPages: provider.totalPagesOf(kind),
              pageSize: provider.pageSize,
              onPageSizeChanged: (size) => provider.changePageSize(kind, size),
              canGoPrevious: provider.canGoPrevious(kind),
              canGoNext: provider.canGoNext(kind),
              onPrevious: () => provider.goToPreviousPage(kind),
              onNext: () => provider.goToNextPage(kind),
              onFirst: () => provider.goToFirstPage(kind),
              onLast: () => provider.goToLastPage(kind),
              jumpToPage: (page) => provider.goToPage(kind, page),
              isLoading: reloading,
              jumpController: _jumpControllers[kind]!,
            )
          : null,
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: Stack(
          children: [
            Positioned.fill(child: content),
            if (reloading && !loadingAll)
              const Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: LinearProgressIndicator(minHeight: 2),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoopsTab(HierarchyInsightsProvider provider) {
    final cycles = provider.integrity?.cycles ?? const <List<String>>[];
    final Widget content;
    if (provider.integrityStatus == DataUiStatus.loading ||
        provider.integrityStatus == DataUiStatus.initial) {
      content = const GenericSkeletonLoader(itemCount: 3, itemHeight: 80);
    } else if (provider.integrityStatus == DataUiStatus.error) {
      content = _Message(
        provider.integrityError ?? 'Failed to run the integrity check',
        onRetry: provider.fetchAll,
      );
    } else if (cycles.isEmpty) {
      content = const _Message(
        'No reporting loops found.',
        icon: Icons.verified_outlined,
      );
    } else {
      content = ListView.builder(
        key: const PageStorageKey(_loopsTab),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(top: 8, bottom: 16),
        itemCount: cycles.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
              child: Text(
                'A loop means an approval chain can never end. They cannot be '
                'created in the application, so any shown here predate the '
                'hierarchy constraints and need manual repair.',
                style: Theme.of(context).textTheme.labelLarge,
              ),
            );
          }
          return HierarchyLoopCard(loop: cycles[index - 1]);
        },
      );
    }
    return RefreshIndicator(onRefresh: _refresh, child: content);
  }

  // ── Filters ───────────────────────────────────────────────────────────────

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double filterWidth = constraints.maxWidth > 600
            ? 300
            : constraints.maxWidth;
        return Consumer<HierarchyInsightsProvider>(
          builder: (context, provider, _) => FeatureFilterDrawer(
            width: filterWidth,
            maxHeight: constraints.maxHeight,
            utilsStatus: provider.utilsStatus,
            utilsError: provider.utilsError,
            skeletonItemCount: 1,
            onReset: () {
              provider.resetFilters();
              _companySearchController.clear();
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
                },
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SegmentLabel extends StatelessWidget {
  final String label;

  const _SegmentLabel(this.label);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Text(
        label,
        style: Theme.of(
          context,
        ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  final String message;
  final IconData? icon;
  final VoidCallback? onRetry;

  const _Message(this.message, {this.icon, this.onRetry});

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 12,
            children: [
              if (icon != null) Icon(icon, size: 56, color: Colors.green),
              Text(message, textAlign: TextAlign.center),
              if (onRetry != null)
                OutlinedButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Retry'),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
