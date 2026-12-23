import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/dashboards/workspace_models.dart';
import '../../providers/dashboardProviders/workspace_provider.dart';
import '../../routes/app_navigation.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../widgets/charts/app_charts.dart';
import '../../widgets/charts/app_ring_gauge.dart';
import '../../widgets/general/chips.dart';
import 'utils/workspace_format.dart';
import 'utils/workspace_widgets.dart';
import '../../utils/date_formats.dart';
import '../../theme/app_status_colors.dart';

/// Leave policies are categories, not statuses: the theme's chart series.
Color _policyColor(BuildContext context, int index) {
  final series = context.statusColors.series;
  return series[index % series.length];
}

/// "My leave": what is left, what is booked next, and where it went.
class WorkspaceLeaveTab extends StatefulWidget {
  const WorkspaceLeaveTab({super.key});

  @override
  State<WorkspaceLeaveTab> createState() => _WorkspaceLeaveTabState();
}

class _WorkspaceLeaveTabState extends State<WorkspaceLeaveTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = context.read<WorkspaceProvider>();
      if (!provider.leave.isStarted) provider.loadLeave();
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final provider = context.read<WorkspaceProvider>();

    return WorkspaceTabView(
      storageKey: 'workspace_leave',
      onRefresh: provider.loadLeave,
      slivers: [
        SliverToBoxAdapter(
          child: SliceView<WorkspaceLeave>(
            slice: provider.leave,
            onRetry: provider.loadLeave,
            skeletonHeight: 320,
            builder: (context, leave) => _LeaveContent(leave: leave),
          ),
        ),
      ],
    );
  }
}

class _LeaveContent extends StatelessWidget {
  final WorkspaceLeave leave;

  const _LeaveContent({required this.leave});

  @override
  Widget build(BuildContext context) {
    final thisMonth = context.read<WorkspaceProvider>().now().month - 1;
    final outcomes = leave.byStatus.entries.where((e) => e.value > 0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // An entitlement is what the company grants; a balance is what is left.
        if (leave.basis == 'entitlement' && leave.note != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
            child: NoticeBanner(
              icon: Icons.info_outline_rounded,
              color: context.statusColors.text(StatusTone.info),
              message: leave.note!,
            ),
          ),
        EnterFade(child: _Balances(leave: leave)),
        WorkspaceCardRow(
          children: [
            EnterFade(order: 1, child: _Upcoming(rows: leave.upcoming)),
            EnterFade(
              order: 2,
              child: WorkspaceCard(
                icon: Icons.bar_chart_rounded,
                title: 'When you take leave',
                subtitle: 'Counted against the month each leave starts in',
                child: AppBarChart(
                  height: 190,
                  barWidth: 14,
                  fallbackColor: AppTheme.primaryColor,
                  valueFormatter: formatCount,
                  emptyLabel: 'No leave taken this year.',
                  data: leave.usageByMonth.every((row) => row.value == 0)
                      ? const []
                      : [
                          for (var i = 0; i < leave.usageByMonth.length; i++)
                            ChartDataPoint(
                              name: leave.usageByMonth[i].key,
                              value: leave.usageByMonth[i].value,
                              // The month you are in stands out.
                              color: i == thisMonth
                                  ? context.statusColors.text(
                                      StatusTone.warning,
                                    )
                                  : AppTheme.primaryColor,
                            ),
                        ],
                ),
              ),
            ),
          ],
        ),
        WorkspaceCardRow(
          children: [
            EnterFade(
              order: 3,
              child: WorkspaceCard(
                icon: Icons.donut_large_rounded,
                iconColor: context.statusColors.readable(
                  AppStatusColors.hue(AccentHue.teal),
                ),
                title: 'Requests by outcome',
                child: AppDonutChart(
                  fallbackColor: context.statusColors.text(StatusTone.neutral),
                  maxHeight: 180,
                  centerSpaceRadius: 52,
                  sectionRadius: 24,
                  centerLabel: 'Requests',
                  emptyLabel: 'No requests raised this year.',
                  valueFormatter: formatCount,
                  data: [
                    for (final entry in outcomes)
                      ChartDataPoint(
                        name: entry.key,
                        value: entry.value,
                        color: context.statusColors.readableGraphic(
                          requestStateColor(entry.key),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (leave.usageByPolicy.isNotEmpty)
              EnterFade(
                order: 4,
                child: WorkspaceCard(
                  icon: Icons.pie_chart_rounded,
                  iconColor: context.statusColors.readable(
                    AppStatusColors.hue(AccentHue.deepPurple),
                  ),
                  title: 'What you spent it on',
                  child: AppStackedBarChart(
                    fallbackColor: context.statusColors.text(
                      StatusTone.neutral,
                    ),
                    showLegend: true,
                    showLegendPercentages: true,
                    valueFormatter: formatCount,
                    data: [
                      for (var i = 0; i < leave.usageByPolicy.length; i++)
                        ChartDataPoint(
                          name: leave.usageByPolicy[i].key,
                          value: leave.usageByPolicy[i].value,
                          color: _policyColor(context, i),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: OutlinedButton.icon(
            onPressed: () => AppNavigation.switchTo(AppRoutes.myLeaveRequests),
            icon: const Icon(Icons.list_alt_rounded),
            label: const Text('All my leave requests'),
          ),
        ),
      ],
    );
  }
}

/// The total and a dial per policy, side by side. Leave types are not
/// interchangeable, so each has its own.
class _Balances extends StatelessWidget {
  final WorkspaceLeave leave;

  const _Balances({required this.leave});

  @override
  Widget build(BuildContext context) {
    final policies = leave.policies;
    return WorkspaceCard(
      icon: Icons.luggage_rounded,
      iconColor: context.statusColors.readable(
        AppStatusColors.hue(AccentHue.teal),
      ),
      title: 'My balance',
      subtitle: [
        if (leave.year > 0) '${leave.year}',
        '${plural(leave.totalAvailable, 'day')} '
            '${leave.basis == 'entitlement' ? 'entitled' : 'available'}',
      ].join(' · '),
      padding: const EdgeInsets.fromLTRB(14, 14, 0, 14),
      child: policies.isEmpty
          ? const Padding(
              padding: EdgeInsets.only(right: 14),
              child: EmptyNote(
                icon: Icons.hourglass_empty_rounded,
                message: 'No balance has been opened for you yet.',
              ),
            )
          : SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.only(right: 14),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 10,
                  children: [
                    for (var i = 0; i < policies.length; i++)
                      _PolicyDial(
                        policy: policies[i],
                        color: _policyColor(context, i),
                      ),
                  ],
                ),
              ),
            ),
    );
  }
}

class _PolicyDial extends StatelessWidget {
  final WorkspaceLeavePolicy policy;
  final Color color;

  const _PolicyDial({required this.policy, required this.color});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final allocated = policy.allocated + policy.carryForward;
    return Container(
      width: 142,
      padding: const EdgeInsets.all(10),
      decoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: color.withAlpha(70)),
        ),
        color: color.withAlpha(16),
      ),
      child: Column(
        spacing: 6,
        children: [
          AppRingGauge(
            size: 92,
            strokeWidth: 9,
            color: color,
            fraction: allocated <= 0 ? null : policy.available / allocated,
            child: Column(
              children: [
                Text(
                  formatCount(policy.available),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  'of ${formatCount(allocated)}',
                  style: theme.textTheme.labelMedium,
                ),
              ],
            ),
          ),
          Text(
            policy.leaveType,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            [
              '${formatCount(policy.used)} used',
              if (policy.carryForward > 0)
                '${formatCount(policy.carryForward)} carried',
              if (!policy.isPaid) 'unpaid',
            ].join(' · '),
            textAlign: TextAlign.center,
            style: theme.textTheme.labelMedium,
          ),
        ],
      ),
    );
  }
}

class _Upcoming extends StatelessWidget {
  final List<WorkspaceUpcomingLeave> rows;

  const _Upcoming({required this.rows});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return WorkspaceCard(
      icon: Icons.upcoming_rounded,
      title: 'Coming up',
      child: rows.isEmpty
          ? const EmptyNote(
              icon: Icons.event_busy_rounded,
              message:
                  'Nothing booked. Approved and pending leave appears here '
                  'once you request it.',
            )
          : Column(
              children: [
                for (final row in rows)
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => AppRoutes.navigatorKey.currentState?.pushNamed(
                      AppRoutes.myLeaveRequestDetails,
                      arguments: row.recordId,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        spacing: 10,
                        children: [
                          Container(
                            constraints: const BoxConstraints(minWidth: 46),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 4,
                            ),
                            decoration: ShapeDecoration(
                              color: AppTheme.primaryColor.withAlpha(30),
                              shape: RoundedSuperellipseBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: Column(
                              children: [
                                Text(
                                  '${row.from?.day ?? '—'}',
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.primaryColor,
                                  ),
                                ),
                                Text(
                                  row.from == null
                                      ? ''
                                      : dateFormat('MMM').format(row.from!),
                                  style: theme.textTheme.labelMedium,
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  row.leaveType,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  [
                                    '${formatShortDay(row.from)} – '
                                        '${formatShortDay(row.to)}',
                                    plural(row.days, 'day'),
                                    if (row.startsInDays > 0)
                                      'in ${plural(row.startsInDays, 'day')}',
                                  ].join(' · '),
                                  style: theme.textTheme.labelLarge,
                                ),
                              ],
                            ),
                          ),
                          GenericChip(
                            label: row.status,
                            color: requestStateColor(row.status),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
