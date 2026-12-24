import 'package:material_ui/material_ui.dart';

import '../../../theme/app_status_colors.dart';
import '../../../models/employee/employee_hierarchy_models.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/cards/sections.dart';
import '../../../widgets/charts/app_charts.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/kpi_grid.dart';
import '../../../widgets/general/text_item_display_widgets.dart';
import '../../../widgets/layout/responsive_chart_row.dart';
import '../../attendance/widgets/analytics_kpi_tile.dart';
import '../../salary/utils/salary_type_utils.dart';
import 'employee_pay_item_utils.dart';
import 'employee_widgets.dart';

// Building blocks of the Employee Hierarchy screens: the landing tiles, the
// reporting-line card, the chart's scope bar, the analytics panels and the
// integrity cards.

// ── Landing ─────────────────────────────────────────────────────────────────

/// One of the three ways into the hierarchy: an icon, what it is and what it is
/// for.
class HierarchyHomeTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;
  final VoidCallback onTap;

  const HierarchyHomeTile({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      elevation: 0,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      clipBehavior: Clip.antiAlias,
      shape: RoundedSuperellipseBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            spacing: 12,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: ShapeDecoration(
                  color: AppTheme.primaryColor.withAlpha(24),
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Icon(icon, color: AppTheme.primaryColor),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(description, style: theme.textTheme.labelLarge),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: theme.textTheme.bodyMedium?.fontSize,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Reporting line card ─────────────────────────────────────────────────────

/// One reporting line. A tap opens the employee's Reporting tab; the menu holds
/// whatever the user may do to the line, and is absent when they may do none.
///
/// Header: the employee's ID, the kind of line and its status, then the name and
/// designation. The panel under it: who they report to, the level, the
/// department and the period the line is in force.
class HierarchyLineCard extends StatelessWidget {
  final HierarchyLine line;
  final VoidCallback? onTap;
  final VoidCallback? onViewChart;
  final VoidCallback? onEdit;
  final VoidCallback? onDeactivate;
  final VoidCallback? onDelete;
  final VoidCallback? onViewHistory;

  const HierarchyLineCard({
    super.key,
    required this.line,
    this.onTap,
    this.onViewChart,
    this.onEdit,
    this.onDeactivate,
    this.onDelete,
    this.onViewHistory,
  });

  bool get _hasMenu =>
      onViewChart != null ||
      onEdit != null ||
      onDeactivate != null ||
      onDelete != null ||
      onViewHistory != null;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final chipFontSize = theme.textTheme.labelLarge?.fontSize;
    final hasMenu = _hasMenu;

    return InkWell(
      onTap: onTap,
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Padding(
          padding: EdgeInsets.fromLTRB(8, hasMenu ? 0 : 8, hasMenu ? 0 : 8, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            spacing: 2,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 8, right: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: double.infinity,
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 2,
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                GenericChip(
                                  label: line.employeeId,
                                  color: AppTheme.secondaryColor,
                                  fontSize: chipFontSize,
                                ),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 2,
                                  children: [
                                    OutlinedChip(
                                      label: line.isPrimary
                                          ? 'Primary'
                                          : 'Secondary',
                                      color: line.isPrimary
                                          ? AppTheme.primaryColor
                                          : AppStatusColors.base(
                                              StatusTone.neutral,
                                            ),
                                      fontSize: chipFontSize,
                                    ),
                                    SolidColorChip(
                                      label: salaryTypeStatusLabel(
                                        line.isActive,
                                      ),
                                      color: salaryTypeStatusColor(
                                        line.isActive,
                                      ),
                                      fontSize: chipFontSize,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          Text(
                            line.displayName,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            employeeOrDash(line.employeeDesignation),
                            style: theme.textTheme.labelLarge,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (hasMenu)
                    PopupMenuButton<void>(
                      itemBuilder: (context) => [
                        if (onViewChart != null)
                          PopupMenuItem(
                            onTap: onViewChart,
                            child: const Text('View Chart'),
                          ),
                        if (onEdit != null)
                          PopupMenuItem(
                            onTap: onEdit,
                            child: const Text('Edit'),
                          ),
                        if (onDeactivate != null)
                          PopupMenuItem(
                            onTap: onDeactivate,
                            child: const Text('Deactivate'),
                          ),
                        if (onDelete != null)
                          PopupMenuItem(
                            onTap: onDelete,
                            child: const Text('Delete'),
                          ),
                        if (onViewHistory != null)
                          PopupMenuItem(
                            onTap: onViewHistory,
                            child: const Text('View History'),
                          ),
                      ],
                    ),
                ],
              ),
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(right: 8, top: 2),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: ShapeDecoration(
                  color: context.statusColors.fill(StatusTone.neutral),
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: Wrap(
                  spacing: 30,
                  children: [
                    TitleValueText(
                      title: 'Reports To:',
                      value: line.hasManager
                          ? _managerText(line)
                          : 'No manager',
                      style: theme.textTheme.labelLarge,
                    ),
                    TitleValueText(
                      title: 'Level:',
                      value: '${line.hierarchyLevel}',
                      style: theme.textTheme.labelLarge,
                    ),
                    if (line.departmentName != null)
                      TitleValueText(
                        title: 'Department:',
                        value: line.departmentName,
                        style: theme.textTheme.labelLarge,
                      ),
                    TitleValueText(
                      title: 'Period:',
                      value: employeePayItemPeriodLabel(
                        line.effectiveFrom,
                        line.effectiveTo,
                      ),
                      style: theme.textTheme.labelLarge,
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

  /// `"John Roe (Head of Sales)"`, or just the name.
  static String _managerText(HierarchyLine line) {
    final designation = line.managerDesignation;
    final name = line.managerDisplayName;
    return designation == null || designation.isEmpty
        ? name
        : '$name ($designation)';
  }
}

// ── Org chart scope ─────────────────────────────────────────────────────────

/// What the chart shows, in a line of chips: its scope, how many people and
/// lines, and how deep.
class OrgChartScopeBar extends StatelessWidget {
  final String scopeLabel;
  final HierarchyGraph graph;
  final VoidCallback? onClearFocus;

  const OrgChartScopeBar({
    super.key,
    required this.scopeLabel,
    required this.graph,
    this.onClearFocus,
  });

  @override
  Widget build(BuildContext context) {
    final fontSize = Theme.of(context).textTheme.labelLarge?.fontSize;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Row(
        children: [
          Expanded(
            child: Wrap(
              spacing: 6,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedChip(
                  label: scopeLabel,
                  color: AppTheme.primaryColor,
                  fontSize: fontSize,
                ),
                if (!graph.isEmpty) ...[
                  GenericChip(
                    label: '${graph.nodeCount} people',
                    color: AppStatusColors.base(StatusTone.neutral),
                    fontSize: fontSize,
                  ),
                  GenericChip(
                    label: '${graph.edgeCount} lines',
                    color: AppStatusColors.base(StatusTone.neutral),
                    fontSize: fontSize,
                  ),
                  if (graph.maxDepth > 0)
                    GenericChip(
                      label: 'depth ${graph.maxDepth}',
                      color: AppStatusColors.base(StatusTone.neutral),
                      fontSize: fontSize,
                    ),
                ],
              ],
            ),
          ),
          if (onClearFocus != null)
            TextButton.icon(
              onPressed: onClearFocus,
              icon: const Icon(Icons.close_rounded, size: 18),
              label: const Text('Clear focus'),
            ),
        ],
      ),
    );
  }
}

// ── Analytics ───────────────────────────────────────────────────────────────

/// The company's reporting figures: six headline tiles, the lines at each level
/// and the biggest teams.
class HierarchyAnalyticsView extends StatelessWidget {
  final HierarchyAnalytics analytics;

  const HierarchyAnalyticsView({super.key, required this.analytics});

  @override
  Widget build(BuildContext context) {
    final a = analytics;
    final tiles = [
      AnalyticsKpiTile(
        icon: Icons.account_tree_rounded,
        label: 'Reporting Lines',
        value: '${a.totalLines}',
        detail: '${a.totalEmployees} employees',
        color: AppTheme.primaryColor,
        showBorder: true,
      ),
      AnalyticsKpiTile(
        icon: Icons.supervisor_account_rounded,
        label: 'Managers',
        value: '${a.totalManagers}',
        detail: 'Avg span ${_number(a.averageSpan)}',
        color: AppStatusColors.base(StatusTone.info),
        showBorder: true,
      ),
      AnalyticsKpiTile(
        icon: Icons.unfold_more_rounded,
        label: 'Widest Span',
        value: '${a.maxSpan}',
        detail: 'Most direct reports',
        color: AppStatusColors.base(StatusTone.success),
        showBorder: true,
      ),
      AnalyticsKpiTile(
        icon: Icons.layers_rounded,
        label: 'Depth',
        value: '${a.maxLevel}',
        detail: 'Deepest reporting level',
        color: AppStatusColors.hue(AccentHue.purple),
        showBorder: true,
      ),
      AnalyticsKpiTile(
        icon: Icons.star_rounded,
        label: 'Primary Lines',
        value: '${a.primaryLines}',
        detail: '${a.secondaryLines} secondary',
        color: AppStatusColors.base(StatusTone.warning),
        showBorder: true,
      ),
      AnalyticsKpiTile(
        icon: Icons.warning_amber_rounded,
        label: 'Unassigned',
        value: '${a.employeesWithoutAnyLine}',
        detail: 'Active staff with no line',
        color: AppTheme.dangerColor,
        showBorder: true,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 16,
      children: [
        KpiGrid(baseRatio: 1.25, tiles: tiles),
        // The two charts sit side by side when there is room.
        ResponsiveChartRow(
          children: [
            SectionCard(
              title: 'Reporting levels',
              icon: Icons.layers_outlined,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth;
                  return a.levels.isEmpty
                      ? const Text('No reporting lines yet.')
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 8,
                          children: [
                            AppBarChart(
                              height: chartHeightFor(width),
                              fallbackColor: AppTheme.primaryColor,
                              data: [
                                for (final entry in a.levels.entries)
                                  ChartDataPoint(
                                    name: 'Level ${entry.key}',
                                    value: entry.value,
                                  ),
                              ],
                            ),
                            Text(
                              'Level 1 is the line manager of record.',
                              style: Theme.of(context).textTheme.labelLarge,
                            ),
                          ],
                        );
                },
              ),
            ),
            SectionCard(
              title: 'Largest teams',
              icon: Icons.groups_2_outlined,
              child: a.largestTeams.isEmpty
                  ? const Text('No managers with direct reports yet.')
                  : AppBarChart(
                      height: 40.0 * a.largestTeams.length + 40,
                      swapAxes: true,
                      dataOrder: ChartDataOrder.highestFirst,
                      fallbackColor: context.statusColors.readableGraphic(
                        AppStatusColors.base(StatusTone.info),
                      ),
                      categoryAxisReservedSize: 110,
                      data: [
                        for (final team in a.largestTeams)
                          ChartDataPoint(
                            name: team.name,
                            value: team.directReports,
                          ),
                      ],
                      tooltipData: {
                        for (final team in a.largestTeams)
                          team.name: {'Employee ID': team.managerId},
                      },
                    ),
            ),
          ],
        ),
      ],
    );
  }

  static String _number(double value) => value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toStringAsFixed(2);
}

// ── Integrity ───────────────────────────────────────────────────────────────

Color hierarchyIssueColor(HierarchyIssueSeverity severity) =>
    switch (severity) {
      HierarchyIssueSeverity.info => AppStatusColors.base(StatusTone.info),
      HierarchyIssueSeverity.warning => AppStatusColors.base(
        StatusTone.warning,
      ),
      HierarchyIssueSeverity.danger => AppTheme.dangerColor,
    };

/// One row of an integrity section. [onFix] adds a button that opens the fix for
/// the row (only the sections that have one pass it).
class HierarchyIssueCard extends StatelessWidget {
  final HierarchyIssueKind kind;
  final HierarchyIssueRow row;
  final VoidCallback? onFix;
  final String fixLabel;

  const HierarchyIssueCard({
    super.key,
    required this.kind,
    required this.row,
    this.onFix,
    this.fixLabel = 'Reassign',
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = hierarchyIssueColor(kind.severity);
    final fontSize = theme.textTheme.labelLarge?.fontSize;
    final facts = <Widget>[
      if (row.designation != null)
        TitleValueText(
          title: 'Designation:',
          value: row.designation,
          style: theme.textTheme.labelLarge,
        ),
      if (row.department != null)
        TitleValueText(
          title: 'Department:',
          value: row.department,
          style: theme.textTheme.labelLarge,
        ),
      if (row.managerId != null)
        TitleValueText(
          title: 'Manager:',
          value: row.managerName == null
              ? row.managerId
              : '${row.managerName} (${row.managerId})',
          style: theme.textTheme.labelLarge,
        ),
      if (row.hierarchyLevel != null)
        TitleValueText(
          title: 'Level:',
          value: '${row.hierarchyLevel}',
          style: theme.textTheme.labelLarge,
        ),
      if (row.count != null)
        TitleValueText(
          title: 'Active rows:',
          value: '${row.count}',
          style: theme.textTheme.labelLarge,
        ),
    ];

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      shape: RoundedSuperellipseBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: color.withAlpha(120)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 2,
          children: [
            Row(
              spacing: 8,
              children: [
                GenericChip(
                  label: row.employeeId,
                  color: AppTheme.secondaryColor,
                  fontSize: fontSize,
                ),
                if (row.managerStatus != null)
                  EmployeeStatusChip(status: row.managerStatus!),
              ],
            ),
            if (row.employeeName != null)
              Text(
                row.displayName,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            if (facts.isNotEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: ShapeDecoration(
                  color: color.withAlpha(24),
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: Wrap(spacing: 30, children: facts),
              ),
            if (onFix != null)
              Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton.icon(
                  onPressed: onFix,
                  icon: const Icon(Icons.swap_horiz_rounded),
                  label: Text(fixLabel),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A loop in the chain: the people it passes through, in order.
class HierarchyLoopCard extends StatelessWidget {
  final List<String> loop;

  const HierarchyLoopCard({super.key, required this.loop});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      shape: RoundedSuperellipseBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: AppTheme.dangerColor.withAlpha(120)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          spacing: 10,
          children: [
            const Icon(Icons.loop_rounded, color: AppTheme.dangerColor),
            Expanded(
              child: Text(
                loop.join('  →  '),
                style: theme.textTheme.bodySmall?.copyWith(
                  fontFamily: 'monospace',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
