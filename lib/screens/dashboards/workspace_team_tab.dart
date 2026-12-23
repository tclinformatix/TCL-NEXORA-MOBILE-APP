import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/dashboards/workspace_models.dart';
import '../../providers/dashboardProviders/workspace_org_chart_provider.dart';
import '../../providers/dashboardProviders/workspace_provider.dart';
import '../employees/utils/org_chart_canvas.dart';
import '../employees/utils/org_chart_panel.dart';
import 'utils/workspace_widgets.dart';
import '../../theme/app_status_colors.dart';

/// "My reporting line": my manager, my reports and nobody else's, on the shared
/// org chart canvas.
class WorkspaceTeamTab extends StatefulWidget {
  /// A finger is on the chart, so neither the page nor the tabs may move.
  final ValueNotifier<bool> chartTouched;

  const WorkspaceTeamTab({super.key, required this.chartTouched});

  @override
  State<WorkspaceTeamTab> createState() => _WorkspaceTeamTabState();
}

class _WorkspaceTeamTabState extends State<WorkspaceTeamTab>
    with AutomaticKeepAliveClientMixin {
  final _controller = OrgChartViewportController();

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final employee = context.read<WorkspaceProvider>().summary.data?.employee;
    if (employee == null) return;
    await context.read<WorkspaceOrgChartProvider>().load(employee.employeeId);
  }

  /// The chart needs to know who "me" is, which the summary says.
  void _loadWhenKnown(WorkspaceEmployee employee) {
    final chart = context.read<WorkspaceOrgChartProvider>();
    if (chart.focusId == employee.employeeId) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) chart.load(employee.employeeId);
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final workspace = context.read<WorkspaceProvider>();
    final chart = context.watch<WorkspaceOrgChartProvider>();
    final height = (MediaQuery.sizeOf(context).height * 0.55).clamp(
      320.0,
      640.0,
    );

    return ValueListenableBuilder<bool>(
      valueListenable: widget.chartTouched,
      builder: (context, touched, _) => WorkspaceTabView(
        storageKey: 'workspace_team',
        onRefresh: _load,
        bottomSpace: 16,
        physics: touched ? const NeverScrollableScrollPhysics() : null,
        slivers: [
          SliverToBoxAdapter(
            child: SliceView<WorkspaceSummary>(
              slice: workspace.summary,
              onRetry: workspace.loadSummary,
              skeletonHeight: 360,
              builder: (context, summary) {
                final employee = summary.employee;
                _loadWhenKnown(employee);
                final theme = Theme.of(context);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    WorkspaceCard(
                      icon: Icons.account_tree_rounded,
                      title: 'My reporting line',
                      subtitle: chart.graph.isEmpty
                          ? null
                          : '${chart.graph.nodeCount} people',
                      padding: const EdgeInsets.fromLTRB(10, 12, 10, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: 8,
                        children: [
                          ChoiceStrip<int>(
                            padding: EdgeInsets.zero,
                            values: WorkspaceOrgChartProvider.depths,
                            selected:
                                chart.depth ??
                                WorkspaceOrgChartProvider.defaultDepth,
                            label: (depth) =>
                                depth == 1 ? 'Around me' : '$depth levels',
                            onSelected: chart.setDepth,
                          ),
                          SizedBox(
                            height: height,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: OrgChartPanel(
                                chart: chart,
                                controller: _controller,
                                emptyText:
                                    'No reporting lines have been recorded '
                                    'for you yet.',
                                onTouchChanged: (value) =>
                                    widget.chartTouched.value = value,
                                onOpenFullScreen: () =>
                                    OrgChartFullScreenPage.open(
                                      context,
                                      chart: chart,
                                      title: 'My reporting line',
                                      subtitle: employee.name,
                                    ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (employee.lineManagerName != null)
                      WorkspaceCard(
                        child: Row(
                          spacing: 12,
                          children: [
                            IconBadge(
                              icon: Icons.supervisor_account_rounded,
                              color: context.statusColors.readable(
                                AppStatusColors.hue(AccentHue.teal),
                              ),
                              size: 42,
                            ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'You report to',
                                    style: theme.textTheme.labelLarge,
                                  ),
                                  Text(
                                    employee.lineManagerName!,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  if (employee.lineManagerDesignation != null)
                                    Text(
                                      employee.lineManagerDesignation!,
                                      style: theme.textTheme.labelLarge,
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
