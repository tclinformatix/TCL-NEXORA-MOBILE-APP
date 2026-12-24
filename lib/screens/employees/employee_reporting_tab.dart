import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../theme/app_status_colors.dart';
import '../../models/employee/employee_hierarchy_models.dart';
import '../../providers/employeeProviders/employee_reporting_provider.dart';
import '../../repositories/employeeRepositories/employee_hierarchy_repository.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../widgets/general/chips.dart';
import 'utils/employee_widgets.dart';
import 'utils/org_chart_canvas.dart';
import 'utils/org_chart_panel.dart';

/// The Reporting tab of Employee Details: who manages the employee and who they
/// manage. The org chart of that one employee, with the managers (nearest first —
/// the order their approvals run in) and the direct reports listed under it.
///
/// It owns its chart's provider, so an employee page opened on top of another
/// (from a card) does not disturb the one beneath.
class EmployeeReportingTab extends StatelessWidget {
  final String employeeId;
  final String employeeName;
  final int? companyId;

  /// Opens another employee's page; the page below reloads when it is closed.
  final ValueChanged<String> onOpenEmployee;

  const EmployeeReportingTab({
    super.key,
    required this.employeeId,
    required this.employeeName,
    required this.companyId,
    required this.onOpenEmployee,
  });

  @override
  Widget build(BuildContext context) {
    final company = companyId;
    if (company == null) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'The employee\'s company is needed to draw their org chart',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return ChangeNotifierProvider(
      // Keyed by the employee so a different one gets a chart of their own.
      key: ValueKey('$company/$employeeId'),
      create: (context) => EmployeeReportingProvider(
        repository: context.read<EmployeeHierarchyRepository>(),
        companyId: company,
        employeeId: employeeId,
      )..load(),
      child: _ReportingBody(
        employeeId: employeeId,
        employeeName: employeeName,
        onOpenEmployee: onOpenEmployee,
      ),
    );
  }
}

class _ReportingBody extends StatefulWidget {
  final String employeeId;
  final String employeeName;
  final ValueChanged<String> onOpenEmployee;

  const _ReportingBody({
    required this.employeeId,
    required this.employeeName,
    required this.onOpenEmployee,
  });

  @override
  State<_ReportingBody> createState() => _ReportingBodyState();
}

class _ReportingBodyState extends State<_ReportingBody>
    with AutomaticKeepAliveClientMixin {
  final _controller = OrgChartViewportController();

  /// A finger is on the chart: the page must not scroll under it.
  bool _chartTouched = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  List<OrgChartNodeAction> _nodeActions(HierarchyGraphNode node) => [
    if (node.id != widget.employeeId)
      OrgChartNodeAction(
        label: 'Open profile',
        icon: Icons.badge_rounded,
        onPressed: () => widget.onOpenEmployee(node.id),
      ),
  ];

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final provider = context.watch<EmployeeReportingProvider>();
    final theme = Theme.of(context);

    return RefreshIndicator(
      onRefresh: provider.load,
      child: ListView(
        physics: _chartTouched
            ? const NeverScrollableScrollPhysics()
            : const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Reporting Structure',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              if (!provider.graph.isEmpty)
                GenericChip(
                  label: '${provider.graph.nodeCount} people',
                  color: AppStatusColors.base(StatusTone.neutral),
                  fontSize: theme.textTheme.labelLarge?.fontSize,
                ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final direction in HierarchyDirection.values)
                ChoiceChip(
                  showCheckmark: false,
                  label: Text(direction.label),
                  selected: provider.direction == direction,
                  onSelected: (_) => provider.setDirection(direction),
                ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: orgChartHeightFor(MediaQuery.sizeOf(context)),
            child: Card(
              margin: EdgeInsets.zero,
              clipBehavior: Clip.antiAlias,
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: theme.dividerColor),
              ),
              child: OrgChartPanel(
                chart: provider,
                controller: _controller,
                emptyText:
                    'No reporting lines have been set up for this employee '
                    'yet.',
                nodeActions: _nodeActions,
                onTouchChanged: (touched) {
                  if (touched != _chartTouched) {
                    setState(() => _chartTouched = touched);
                  }
                },
                onOpenFullScreen: () => OrgChartFullScreenPage.open(
                  context,
                  chart: provider,
                  title: 'Reporting Chart',
                  subtitle: widget.employeeName,
                  emptyText:
                      'No reporting lines have been set up for this employee '
                      'yet.',
                  nodeActions: _nodeActions,
                ),
              ),
            ),
          ),
          if (provider.graphStatus == DataUiStatus.loaded) ...[
            const SizedBox(height: 16),
            _PeopleCard(
              title: 'Reports To',
              icon: Icons.arrow_upward_rounded,
              color: AppTheme.secondaryColor,
              people: provider.graph.managers,
              emptyText:
                  'No manager assigned. Leave and loan requests from this '
                  'employee will have no line-manager approver.',
              onOpen: widget.onOpenEmployee,
            ),
            const SizedBox(height: 12),
            _PeopleCard(
              title: 'Direct Reports',
              icon: Icons.arrow_downward_rounded,
              color: AppStatusColors.base(StatusTone.success),
              people: provider.graph.directReportsOfFocus,
              emptyText: 'This employee does not manage anyone.',
              onOpen: widget.onOpenEmployee,
              showBelow: true,
            ),
          ],
        ],
      ),
    );
  }
}

/// A list of people on the chart: the managers above the employee, or the people
/// directly under them.
class _PeopleCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  final List<HierarchyGraphNode> people;
  final String emptyText;
  final ValueChanged<String> onOpen;
  final bool showBelow;

  const _PeopleCard({
    required this.title,
    required this.icon,
    required this.color,
    required this.people,
    required this.emptyText,
    required this.onOpen,
    this.showBelow = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedSuperellipseBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: theme.dividerColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              spacing: 8,
              children: [
                Icon(
                  icon,
                  size: 19,
                  color: context.statusColors.readableGraphic(color),
                ),
                Text(
                  title,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.textTheme.bodyMedium?.color,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                GenericChip(
                  label: '${people.length}',
                  color: color,
                  fontSize: theme.textTheme.labelLarge?.fontSize,
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (people.isEmpty)
              Text(emptyText, style: theme.textTheme.labelLarge)
            else
              for (final person in people)
                InkWell(
                  onTap: () => onOpen(person.id),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      spacing: 10,
                      children: [
                        EmployeeAvatar(
                          photoUrl: person.photo,
                          initials: person.initials,
                          radius: 18,
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                person.displayName,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.textTheme.bodyMedium?.color,
                                  fontWeight: FontWeight.bold,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                person.placement.isEmpty
                                    ? person.id
                                    : '${person.placement} · ${person.id}',
                                style: theme.textTheme.labelLarge,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        if (showBelow && person.totalReports > 0)
                          OutlinedChip(
                            label: '+${person.totalReports} below',
                            color: AppStatusColors.base(StatusTone.neutral),
                            fontSize: theme.textTheme.labelLarge?.fontSize,
                          ),
                      ],
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

/// The org chart's height: a phone keeps the 380 it has always had; a wider
/// window gives it about half its height, up to 720, so the tree has room
/// without the tab becoming a wall of chart.
double orgChartHeightFor(Size window) =>
    window.width < 600 ? 380 : (window.height * 0.55).clamp(380.0, 720.0);
