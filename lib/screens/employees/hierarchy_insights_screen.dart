import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoSlidingSegmentedControl;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';

import '../../theme/app_status_colors.dart';
import '../../models/employee/employee_common_models.dart';
import '../../models/employee/employee_hierarchy_models.dart';
import '../../models/permission_models.dart';
import '../../providers/employeeProviders/hierarchy_insights_provider.dart';
import '../../routes/app_routes.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/layout/adaptive_card_grid.dart';
import '../../widgets/filters/company_filter_dropdown.dart';
import '../../widgets/filters/feature_filter_drawer.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/infinite_scroll.dart';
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
    final result = await showAppSheet<HierarchyReassignRequest>(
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

  /// The height of a switch label, which grows with the user's text size.
  /// Rounded up: a fraction of a pixel too little is an overflow.
  static double _labelHeight(BuildContext context) {
    final painter = TextPainter(
      text: TextSpan(text: 'Integrity', style: _SegmentLabel.style(context)),
      textScaler: MediaQuery.textScalerOf(context),
      textDirection: TextDirection.ltr,
    )..layout();
    final height = painter.height.ceilToDouble();
    painter.dispose();
    return height;
  }

  /// What the switch adds around its label: the label's own padding (4 + 4)
  /// and the control's (2 + 2).
  static const double _switchPadding = 12;

  /// A [TabHeader] and the indicator under it.
  static const double _tabBarHeight = 42;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<HierarchyInsightsProvider>();
    final integrity = _mode == _Mode.integrity;
    final switchHeight = _labelHeight(context) + _switchPadding;

    return AppShell(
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
                        integrity
                            ? switchHeight + 8 + _tabBarHeight
                            : switchHeight + 12,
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

  /// One kind of problem: its rows, more of them as the user scrolls.
  Widget _buildIssueTab(
    HierarchyInsightsProvider provider,
    HierarchyIssueKind kind,
  ) {
    final list = provider.issuesOf(kind);
    final loadingAll =
        provider.integrityStatus == DataUiStatus.loading ||
        provider.integrityStatus == DataUiStatus.initial;

    Widget content;
    if (loadingAll) {
      content = const GenericSkeletonLoader(itemCount: 5, itemHeight: 110);
    } else if (provider.integrityStatus == DataUiStatus.error) {
      content = _Message(
        provider.integrityError ?? 'Failed to run the integrity check',
        onRetry: provider.fetchAll,
      );
    } else if (list.items.isEmpty) {
      content = _Message(
        'Nothing to fix here.\n${kind.title}: none found.',
        icon: Icons.verified_outlined,
      );
    } else {
      final canFix =
          kind == HierarchyIssueKind.inactiveManagers &&
          provider.hasUpdatePermission;
      content = InfiniteScroll(
        list: list,
        child: CustomScrollView(
          key: PageStorageKey('hierarchy_issues_${kind.key}'),
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
              sliver: SliverToBoxAdapter(
                child: Text(
                  kind.hint,
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ),
            ),
            AdaptiveCardGrid(
              // The cards bring their own margins.
              spacing: 0,
              itemCount: list.items.length,
              itemBuilder: (context, index) {
                final row = list.items[index];
                return HierarchyIssueCard(
                  kind: kind,
                  row: row,
                  onFix: canFix && row.managerId != null
                      ? () => _fix(provider, row)
                      : null,
                );
              },
            ),
            PagedListFooter(list: list),
          ],
        ),
      );
    }

    return RefreshIndicator(onRefresh: _refresh, child: content);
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

  static TextStyle? style(BuildContext context) => Theme.of(
    context,
  ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Text(label, style: style(context)),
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
              if (icon != null)
                Icon(
                  icon,
                  size: 56,
                  color: context.statusColors.text(StatusTone.success),
                ),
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
