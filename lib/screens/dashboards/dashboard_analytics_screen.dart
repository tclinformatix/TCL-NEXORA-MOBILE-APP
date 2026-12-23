import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permission_models.dart';
import '../../providers/common_properties_provider.dart';
import '../../providers/dashboardProviders/approval_center_provider.dart';
import '../../providers/dashboardProviders/workspace_provider.dart';
import '../../routes/app_navigation.dart';
import '../../routes/app_routes.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../app_shell.dart';
import 'modals/workspace_modals.dart';
import 'utils/workspace_actions.dart';
import 'utils/workspace_format.dart';
import 'utils/workspace_header.dart';
import 'utils/workspace_tabs.dart';
import 'utils/workspace_widgets.dart';
import 'workspace_attendance_tab.dart';
import 'workspace_leave_tab.dart';
import 'workspace_overview_tab.dart';
import 'workspace_pay_tab.dart';
import 'workspace_team_tab.dart';
import '../../theme/app_status_colors.dart';

/// The Employee Workspace, the app's landing page: the signed-in employee's own
/// day, attendance, pay, leave and reporting line, and what waits on them.
///
/// A greeting that scrolls away under a bar that doesn't, five tabs that stay
/// pinned, and in each tab only what it asks the server for once opened.
class DashboardAnalyticsScreen extends StatefulWidget {
  const DashboardAnalyticsScreen({super.key});

  @override
  State<DashboardAnalyticsScreen> createState() =>
      _DashboardAnalyticsScreenState();
}

class _DashboardAnalyticsScreenState extends State<DashboardAnalyticsScreen>
    with SingleTickerProviderStateMixin {
  /// Coming back to the app re-reads figures older than this.
  static const _staleAfter = Duration(minutes: 2);

  late final TabController _tabs = TabController(
    length: WorkspaceTab.values.length,
    vsync: this,
    animationDuration: kWorkspaceMotion,
  );
  final _scroll = ScrollController();
  final _collapsed = ValueNotifier<bool>(false);
  final _chartTouched = ValueNotifier<bool>(false);
  late final AppLifecycleListener _lifecycle;

  /// The floating button steps aside while the reader scrolls down, so it never
  /// sits on what they are reading towards.
  final _fabShown = ValueNotifier<bool>(true);

  /// How far the overview is scrolled. At rest at the top, its quick actions
  /// sit right there and the floating button waits; anywhere else it comes with
  /// the first scroll up and stays until the reader scrolls down again.
  double _overviewOffset = 0;
  bool _scrollingDown = false;
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    _tabs.addListener(_onTabChanged);
    _scroll.addListener(_onScroll);
    _lifecycle = AppLifecycleListener(onResume: _onResume);
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _tabs.dispose();
    _scroll.dispose();
    _collapsed.dispose();
    _chartTouched.dispose();
    _fabShown.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    if (!mounted) return;
    // Back to this page returns to the tab it was left on.
    final restored = AppNavigation.bindState(
      context,
      capture: () => {'tab': _tab},
    );
    final tab = restored?['tab'];
    if (tab is int && tab > 0 && tab < _tabs.length) _tabs.index = tab;
    _updateFab();

    final workspace = context.read<WorkspaceProvider>();
    final approvals = context.read<ApprovalCenterProvider>();
    await workspace.checkPermissions(context: context, forceRefresh: true);
    if (!mounted || !workspace.hasViewPermission) return;
    // What was loaded before stays on screen while it is read again.
    await Future.wait([workspace.refreshStarted(), approvals.load()]);
  }

  void _onResume() {
    if (!mounted) return;
    final workspace = context.read<WorkspaceProvider>();
    final loadedAt = workspace.summary.loadedAt;
    if (!workspace.hasViewPermission ||
        loadedAt == null ||
        DateTime.now().difference(loadedAt) < _staleAfter) {
      return;
    }
    workspace.refreshStarted();
    context.read<ApprovalCenterProvider>().load();
  }

  void _onTabChanged() {
    if (_tabs.index == _tab) return;
    _chartTouched.value = false;
    setState(() => _tab = _tabs.index);
    _scrollingDown = false;
    _updateFab();
  }

  void _updateFab() {
    final onOverview = _tab == WorkspaceTab.overview.index;
    _fabShown.value = !_scrollingDown && (!onOverview || _overviewOffset > 0);
  }

  /// Follows the vertical scrolling of the tab on show.
  bool _onTabScroll(ScrollNotification notification) {
    if (notification.metrics.axis != Axis.vertical) return false;
    if (_tab == WorkspaceTab.overview.index) {
      _overviewOffset = notification.metrics.pixels;
    }
    if (notification is UserScrollNotification) {
      if (notification.direction == ScrollDirection.reverse) {
        _scrollingDown = true;
      } else if (notification.direction == ScrollDirection.forward) {
        _scrollingDown = false;
      }
    }
    _updateFab();
    return false;
  }

  void _onScroll() {
    // Past the hero's name, the bar takes it over.
    _collapsed.value = _scroll.offset > 56;
  }

  void _openTab(WorkspaceTab tab) {
    _tabs.animateTo(tab.index);
  }

  @override
  Widget build(BuildContext context) {
    final workspace = context.watch<WorkspaceProvider>();
    final ready =
        workspace.permissionStatus == DataUiStatus.loaded &&
        workspace.hasViewPermission;

    return AppShell(
      currentRoute: AppRoutes.dashboardsAnalytics,
      // The gradient bar runs up to the top edge; the loading and no
      // permission states keep their ordinary app bar below the status bar.
      extendBehindStatusBar: ready,
      floatingActionButton: ready ? _buildFab(workspace) : null,
      child: switch (workspace.permissionStatus) {
        DataUiStatus.loaded when ready => _buildWorkspace(workspace),
        DataUiStatus.loaded => CustomScrollView(
          slivers: [
            const CustomSliverAppBar(title: 'Employee Workspace'),
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: NoPermissionDialog(
                  requiredPermission: PermissionCheckRequest(
                    PermissionFeature.analytics,
                    PermissionAction.view,
                  ),
                ),
              ),
            ),
          ],
        ),
        _ => const CustomScrollView(
          slivers: [
            CustomSliverAppBar(title: 'Employee Workspace'),
            SliverToBoxAdapter(
              child: Column(
                children: [
                  SkeletonBlock(height: 100),
                  SkeletonBlock(height: 210),
                  SkeletonBlock(height: 160),
                ],
              ),
            ),
          ],
        ),
      },
    );
  }

  WorkspaceHeaderPerson _person(WorkspaceProvider workspace) {
    final summary = workspace.summary.data;
    final employee = summary?.employee;
    // The account's own details are already loaded, so the greeting does not
    // wait for the workspace.
    final user = context.read<CommonPropertiesProvider?>()?.user;
    final status = summary?.today?.status;
    String? pick(String? first, String? second) =>
        first != null && first.isNotEmpty
        ? first
        : second != null && second.isNotEmpty
        ? second
        : null;

    return WorkspaceHeaderPerson(
      name: pick(employee?.name, user?.fullName) ?? 'there',
      photoUrl: pick(employee?.photoUrl, user?.profilePhotoUrl),
      employeeId: pick(employee?.employeeId, user?.employeeId),
      designation: pick(employee?.designation, user?.designation),
      department: employee?.department,
      today: status == null ? null : attendanceStyle(status),
    );
  }

  Widget _buildWorkspace(WorkspaceProvider workspace) {
    return ListenableBuilder(
      listenable: Listenable.merge([workspace.summary, _chartTouched]),
      builder: (context, _) {
        final person = _person(workspace);
        final employee = workspace.summary.data?.employee;
        final touched = _chartTouched.value;
        final physics = touched ? const NeverScrollableScrollPhysics() : null;

        return Column(
          children: [
            Consumer<ApprovalCenterProvider>(
              builder: (context, approvals, _) => WorkspaceTopBar(
                collapsed: _collapsed,
                person: person,
                approvals: approvals.total,
                onOpenApprovals: () => showApprovalsSheet(context),
              ),
            ),
            Expanded(
              // The bar above has already cleared the status bar.
              child: MediaQuery.removePadding(
                context: context,
                removeTop: true,
                child: NestedScrollView(
                  controller: _scroll,
                  physics: physics,
                  headerSliverBuilder: (context, _) => [
                    SliverToBoxAdapter(
                      child: WorkspaceHero(
                        person: person,
                        now: workspace.now(),
                        onTap: employee == null
                            ? null
                            : () => openIdentity(context, employee),
                      ),
                    ),
                  ],
                  // The tab bar heads the body, so it stays once the hero has
                  // scrolled away.
                  body: Column(
                    children: [
                      _buildTabBar(),
                      Expanded(
                        child: NotificationListener<ScrollNotification>(
                          onNotification: _onTabScroll,
                          child: TabBarView(
                            controller: _tabs,
                            physics: physics,
                            children: [
                              WorkspaceOverviewTab(onOpenTab: _openTab),
                              const WorkspaceAttendanceTab(),
                              const WorkspacePayTab(),
                              const WorkspaceLeaveTab(),
                              WorkspaceTeamTab(chartTouched: _chartTouched),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  /// All five tabs on screen at once, icon over label.
  Widget _buildTabBar() {
    final theme = Theme.of(context);
    final style = theme.textTheme.labelLarge;
    return Material(
      color: theme.scaffoldBackgroundColor,
      child: TabBar(
        controller: _tabs,
        labelPadding: const EdgeInsets.symmetric(horizontal: 2),
        labelStyle: style?.copyWith(fontWeight: FontWeight.w800),
        unselectedLabelStyle: style,
        indicatorSize: TabBarIndicatorSize.label,
        tabs: [
          for (final tab in WorkspaceTab.values)
            Tab(
              height: MediaQuery.textScalerOf(context).scale(12) + 40,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 3,
                children: [
                  Icon(tab.icon, size: 20),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(tab.label, maxLines: 1),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// The tab's actions, kept within reach however far it has scrolled.
  Widget _buildFab(WorkspaceProvider workspace) {
    final tab = WorkspaceTab.values[_tab];
    // Each action keeps its own color, so the fanned-out buttons tell apart.
    final apply = (
      'Apply for leave',
      Icons.event_available_rounded,
      context.statusColors.solidBackground(AppStatusColors.hue(AccentHue.teal)),
      () => openLeaveRequestForm(context),
    );
    final regularize = (
      'Regularize attendance',
      Icons.edit_calendar_rounded,
      context.statusColors.solid(StatusTone.warning),
      () => openRegularizationForm(context),
    );
    final actions = <(String, IconData, Color, VoidCallback)>[
      ...switch (tab) {
        WorkspaceTab.overview => [
          if (workspace.canApplyLeave) apply,
          if (workspace.canRegularize) regularize,
        ],
        WorkspaceTab.attendance => [
          if (workspace.canRegularize) regularize,
          if (workspace.canDownloadAttendanceReport)
            (
              'Download attendance report',
              Icons.picture_as_pdf_rounded,
              context.statusColors.solid(StatusTone.info),
              () => showAttendanceReportSheet(context),
            ),
        ],
        WorkspaceTab.pay => [
          (
            'My payslips',
            Icons.receipt_long_rounded,
            context.statusColors.solid(StatusTone.success),
            () => showPayslipsSheet(context),
          ),
        ],
        WorkspaceTab.leave => [if (workspace.canApplyLeave) apply],
        WorkspaceTab.team => const [],
      },
    ];

    final Widget fab = switch (actions) {
      [] => const SizedBox.shrink(),
      [final only] => FloatingActionButton(
        tooltip: only.$1,
        onPressed: only.$4,
        child: Icon(only.$2),
      ),
      _ => ExpandableFab(
        children: [
          for (final action in actions)
            ActionButton(
              tooltip: action.$1,
              icon: action.$2,
              color: action.$3,
              onPressed: action.$4,
            ),
        ],
      ),
    };

    // Buttons of two tabs overlap while one replaces the other, so none of them
    // takes part in route heroes.
    return HeroMode(
      enabled: false,
      child: AnimatedSwitcher(
        duration: kWorkspaceMotion,
        switchInCurve: kWorkspaceCurve,
        switchOutCurve: kWorkspaceCurve,
        layoutBuilder: (current, previous) => Stack(
          alignment: Alignment.bottomRight,
          children: [...previous, ?current],
        ),
        transitionBuilder: (child, animation) => ScaleTransition(
          scale: animation,
          alignment: Alignment.bottomRight,
          child: FadeTransition(opacity: animation, child: child),
        ),
        child: KeyedSubtree(
          key: ValueKey(tab),
          child: ValueListenableBuilder<bool>(
            valueListenable: _fabShown,
            builder: (context, shown, child) => IgnorePointer(
              ignoring: !shown,
              child: ExcludeSemantics(
                excluding: !shown,
                child: AnimatedScale(
                  scale: shown ? 1 : 0,
                  alignment: Alignment.bottomRight,
                  duration: kWorkspaceMotion,
                  curve: kWorkspaceCurve,
                  child: child,
                ),
              ),
            ),
            child: fab,
          ),
        ),
      ),
    );
  }
}
