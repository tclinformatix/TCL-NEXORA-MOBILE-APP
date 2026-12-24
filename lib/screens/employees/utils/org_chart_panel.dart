import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';

import '../../../theme/app_status_colors.dart';
import '../../../models/employee/employee_hierarchy_models.dart';
import '../../../providers/employeeProviders/hierarchy_provider_mixins.dart';
import '../../../routes/app_routes.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/text_item_display_widgets.dart';
import 'employee_widgets.dart';
import 'org_chart_canvas.dart';

/// Something the sheet of a card on the chart offers to do with that person.
class OrgChartNodeAction {
  final String label;
  final IconData icon;
  final VoidCallback onPressed;

  const OrgChartNodeAction({
    required this.label,
    required this.icon,
    required this.onPressed,
  });
}

/// The org chart with its states: building, failed (with a retry), empty and the
/// canvas itself, over which float the buttons that fit the chart on screen and
/// open it full screen, and the legend.
///
/// It reads everything from [chart], so the Org Chart screen, an employee's
/// Reporting tab and the full-screen page all draw the same thing from their own
/// provider; whoever shows it rebuilds it when [chart] changes.
class OrgChartPanel extends StatelessWidget {
  final HierarchyGraphMixin chart;
  final OrgChartViewportController controller;
  final String emptyText;

  /// Cards offer these when tapped; none makes cards inert.
  final List<OrgChartNodeAction> Function(HierarchyGraphNode node)? nodeActions;

  /// Shown as a button over the chart; null when this already is the full screen.
  final VoidCallback? onOpenFullScreen;

  /// Zoom buttons instead of a fit and a full-screen button: the full screen
  /// page has the room for them.
  final bool fullScreen;

  final ValueChanged<bool>? onTouchChanged;

  const OrgChartPanel({
    super.key,
    required this.chart,
    required this.controller,
    this.emptyText = 'No reporting lines have been set up for this scope yet.',
    this.nodeActions,
    this.onOpenFullScreen,
    this.fullScreen = false,
    this.onTouchChanged,
  });

  @override
  Widget build(BuildContext context) {
    switch (chart.graphStatus) {
      case DataUiStatus.initial:
      case DataUiStatus.loading:
        return const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 12,
            children: [
              CircularProgressIndicator(),
              Text('Building the org chart…'),
            ],
          ),
        );
      case DataUiStatus.error:
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: 12,
              children: [
                Text(
                  chart.graphError ?? 'Failed to load the org chart',
                  textAlign: TextAlign.center,
                ),
                OutlinedButton.icon(
                  onPressed: chart.loadGraph,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Retry'),
                ),
              ],
            ),
          ),
        );
      case DataUiStatus.empty:
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: 12,
              children: [
                const Icon(Icons.account_tree_outlined, size: 60),
                Text(emptyText, textAlign: TextAlign.center),
              ],
            ),
          ),
        );
      case DataUiStatus.loaded:
        break;
    }

    return Stack(
      children: [
        Positioned.fill(
          child: OrgChartView(
            graph: chart.graph,
            orientation: chart.orientation,
            collapsed: chart.collapsed,
            focusId: chart.focusId,
            controller: controller,
            onTouchChanged: onTouchChanged,
            onToggleCollapse: chart.toggleCollapse,
            onNodeTap: nodeActions == null
                ? null
                : (node) => showOrgChartNodeSheet(
                    context,
                    node: node,
                    actions: nodeActions!(node),
                  ),
          ),
        ),
        const Positioned(
          left: 8,
          bottom: 8,
          child: SafeArea(top: false, right: false, child: OrgChartLegend()),
        ),
        Positioned(
          right: 8,
          top: 8,
          child: fullScreen
              ? const SizedBox.shrink()
              : OrgChartOverlayButtons(
                  children: [
                    OrgChartOrientationButton(chart: chart),
                    IconButton(
                      tooltip: 'Fit the chart on screen',
                      onPressed: controller.fit,
                      icon: const Icon(Icons.center_focus_strong_outlined),
                    ),
                    if (onOpenFullScreen != null)
                      IconButton(
                        tooltip: 'Open full screen',
                        onPressed: onOpenFullScreen,
                        icon: const Icon(Icons.fullscreen_rounded),
                      ),
                  ],
                ),
        ),
        if (fullScreen)
          Positioned(
            right: 8,
            bottom: 8,
            child: SafeArea(
              top: false,
              left: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                spacing: 8,
                children: [
                  _ZoomLabel(controller: controller),
                  OrgChartOverlayButtons(
                    direction: Axis.vertical,
                    children: [
                      IconButton(
                        tooltip: 'Zoom in',
                        onPressed: controller.zoomIn,
                        icon: const Icon(Icons.add_rounded),
                      ),
                      IconButton(
                        tooltip: 'Zoom out',
                        onPressed: controller.zoomOut,
                        icon: const Icon(Icons.remove_rounded),
                      ),
                      IconButton(
                        tooltip: 'Fit the chart on screen',
                        onPressed: controller.fit,
                        icon: const Icon(Icons.center_focus_strong_outlined),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Flips the chart between growing down the page and growing across it.
class OrgChartOrientationButton extends StatelessWidget {
  final HierarchyGraphMixin chart;

  const OrgChartOrientationButton({super.key, required this.chart});

  @override
  Widget build(BuildContext context) {
    final horizontal =
        chart.orientation == HierarchyChartOrientation.horizontal;
    return IconButton(
      tooltip: horizontal
          ? 'Switch to a vertical layout'
          : 'Switch to a horizontal layout',
      onPressed: () => chart.setOrientation(chart.orientation.flipped),
      icon: Icon(
        horizontal ? Icons.swap_vert_rounded : Icons.swap_horiz_rounded,
      ),
    );
  }
}

class _ZoomLabel extends StatelessWidget {
  final OrgChartViewportController controller;

  const _ZoomLabel({required this.controller});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => Material(
        color: scheme.surface.withAlpha(235),
        elevation: 1,
        shape: StadiumBorder(side: BorderSide(color: scheme.outlineVariant)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Text(
            '${(controller.zoom * 100).round()}%',
            style: Theme.of(context).textTheme.labelMedium,
          ),
        ),
      ),
    );
  }
}

// ── Card sheet ──────────────────────────────────────────────────────────────

/// What the chart knows about one person, and what can be done with them.
Future<void> showOrgChartNodeSheet(
  BuildContext context, {
  required HierarchyGraphNode node,
  required List<OrgChartNodeAction> actions,
}) {
  return showAppSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    requestFocus: false,
    builder: (sheetContext) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: CustomScrollView(
          shrinkWrap: true,
          slivers: [
            ModalHeaderSliverAppBar(
              icon: Icons.account_tree_rounded,
              title: node.displayName,
              onClose: () => Navigator.pop(sheetContext),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  _NodeSummary(node: node),
                  if (actions.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    for (final action in actions)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.pop(sheetContext);
                            action.onPressed();
                          },
                          icon: Icon(action.icon),
                          label: Text(action.label),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _NodeSummary extends StatelessWidget {
  final HierarchyGraphNode node;

  const _NodeSummary({required this.node});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final chipSize = theme.textTheme.labelLarge?.fontSize;
    final relation = switch (node.relation) {
      HierarchyRelation.self => 'This employee',
      HierarchyRelation.manager => 'Manager',
      HierarchyRelation.report => 'Report',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        Row(
          spacing: 12,
          children: [
            EmployeeAvatar(
              photoUrl: node.photo,
              initials: node.initials,
              radius: 26,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 2,
                    children: [
                      GenericChip(
                        label: node.id,
                        color: AppTheme.secondaryColor,
                        fontSize: chipSize,
                      ),
                      if (node.status.isNotEmpty)
                        EmployeeStatusChip(status: node.status),
                      OutlinedChip(
                        label: relation,
                        color: AppTheme.primaryColor,
                        fontSize: chipSize,
                      ),
                    ],
                  ),
                  if (node.placement.isNotEmpty)
                    Text(node.placement, style: theme.textTheme.labelLarge),
                ],
              ),
            ),
          ],
        ),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: ShapeDecoration(
            color: context.statusColors.fill(StatusTone.neutral),
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          child: Wrap(
            spacing: 30,
            runSpacing: 2,
            children: [
              if (node.company != null)
                TitleValueText(
                  title: 'Company:',
                  value: node.company,
                  style: theme.textTheme.labelLarge,
                ),
              if (node.workingLocation != null)
                TitleValueText(
                  title: 'Location:',
                  value: node.workingLocation,
                  style: theme.textTheme.labelLarge,
                ),
              TitleValueText(
                title: 'Direct reports:',
                value: '${node.directReports}',
                style: theme.textTheme.labelLarge,
              ),
              TitleValueText(
                title: 'In total:',
                value: '${node.totalReports}',
                style: theme.textTheme.labelLarge,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ── Full screen ─────────────────────────────────────────────────────────────

/// The chart on a page of its own, with every control: zoom, fit, the direction
/// it grows in and expanding what was collapsed. It keeps listening to [chart],
/// so choosing "focus" in a card's sheet redraws the chart in place.
class OrgChartFullScreenPage extends StatefulWidget {
  final HierarchyGraphMixin chart;
  final String title;
  final String? subtitle;
  final String emptyText;
  final List<OrgChartNodeAction> Function(HierarchyGraphNode node)? nodeActions;

  const OrgChartFullScreenPage({
    super.key,
    required this.chart,
    required this.title,
    this.subtitle,
    this.emptyText = 'No reporting lines have been set up for this scope yet.',
    this.nodeActions,
  });

  /// Pushes the page over whatever is showing.
  static Future<void> open(
    BuildContext context, {
    required HierarchyGraphMixin chart,
    required String title,
    String? subtitle,
    String emptyText =
        'No reporting lines have been set up for this scope yet.',
    List<OrgChartNodeAction> Function(HierarchyGraphNode node)? nodeActions,
  }) async {
    await AppRoutes.navigatorKey.currentState?.push<void>(
      MaterialPageRoute(
        builder: (_) => OrgChartFullScreenPage(
          chart: chart,
          title: title,
          subtitle: subtitle,
          emptyText: emptyText,
          nodeActions: nodeActions,
        ),
      ),
    );
  }

  @override
  State<OrgChartFullScreenPage> createState() => _OrgChartFullScreenPageState();
}

class _OrgChartFullScreenPageState extends State<OrgChartFullScreenPage> {
  final _controller = OrgChartViewportController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.chart.graphListenable,
      builder: (context, _) {
        final chart = widget.chart;
        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (widget.subtitle != null)
                  Text(
                    widget.subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
              ],
            ),
            actions: [
              if (chart.collapsed.isNotEmpty)
                IconButton(
                  tooltip: 'Expand every collapsed branch',
                  onPressed: chart.expandAll,
                  icon: const Icon(Icons.unfold_more_rounded),
                ),
              OrgChartOrientationButton(chart: chart),
              IconButton(
                tooltip: 'Refresh',
                onPressed: chart.loadGraph,
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          // Below the gesture line and clear of a notch in landscape.
          body: SafeArea(
            top: false,
            child: OrgChartPanel(
              chart: chart,
              controller: _controller,
              fullScreen: true,
              emptyText: widget.emptyText,
              nodeActions: widget.nodeActions,
            ),
          ),
        );
      },
    );
  }
}
