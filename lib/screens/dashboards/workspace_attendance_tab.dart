import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoSlidingSegmentedControl;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/general/app_pickers.dart';

import '../../models/dashboards/workspace_models.dart';
import '../../providers/dashboardProviders/workspace_provider.dart';
import '../../theme/app_theme.dart';
import '../../widgets/charts/app_charts.dart';
import '../../widgets/charts/app_ring_gauge.dart';
import '../../widgets/general/chips.dart';
import 'utils/workspace_actions.dart';
import 'utils/workspace_format.dart';
import 'utils/workspace_widgets.dart';
import '../../utils/date_formats.dart';
import '../../theme/app_status_colors.dart';

const Color _regularColor = AppTheme.primaryColor;
final Color _overtimeColor = AppStatusColors.base(StatusTone.warning);

/// "My attendance" over a chosen period: where you stand, how the time was
/// spent, the weekly pattern and every day of it.
class WorkspaceAttendanceTab extends StatefulWidget {
  const WorkspaceAttendanceTab({super.key});

  @override
  State<WorkspaceAttendanceTab> createState() => _WorkspaceAttendanceTabState();
}

class _WorkspaceAttendanceTabState extends State<WorkspaceAttendanceTab>
    with AutomaticKeepAliveClientMixin {
  /// The day list's header, which a tile scrolls to.
  final _daysKey = GlobalKey();

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = context.read<WorkspaceProvider>();
      if (!provider.attendance.isStarted) provider.loadAttendance();
    });
  }

  void _showDays(String? status) {
    final provider = context.read<WorkspaceProvider>();
    if (status != null) provider.setStatusFilter(status);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _daysKey.currentContext;
      if (target == null || !mounted) return;
      Scrollable.ensureVisible(
        target,
        duration: const Duration(milliseconds: 600),
        curve: kWorkspaceCurve,
      );
    });
  }

  Future<void> _pickRange(WorkspaceRange range) async {
    final provider = context.read<WorkspaceProvider>();
    if (range != WorkspaceRange.custom) {
      await provider.setRange(range);
      return;
    }
    final today = DateUtils.dateOnly(provider.now());
    final current = provider.rangeDates;
    final picked = await showAppDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(today.year + 1, 12, 31),
      initialDateRange: DateTimeRange(start: current.from, end: current.to),
    );
    if (picked == null) return;
    await provider.setRange(range, from: picked.start, to: picked.end);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final provider = context.watch<WorkspaceProvider>();
    final dates = provider.rangeDates;

    return WorkspaceTabView(
      storageKey: 'workspace_attendance',
      onRefresh: provider.loadAttendance,
      pinnedHeight: MediaQuery.textScalerOf(context).scale(16) + 66,
      pinned: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ChoiceStrip<WorkspaceRange>(
            values: WorkspaceRange.values,
            selected: provider.range,
            label: (range) => range.label,
            onSelected: _pickRange,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Text(
              dates.from == dates.to
                  ? formatDay(dates.from)
                  : '${formatDay(dates.from)} – ${formatDay(dates.to)}',
              maxLines: 1,
              style: Theme.of(context).textTheme.labelMedium,
            ),
          ),
          ListenableBuilder(
            listenable: provider.attendance,
            builder: (context, _) =>
                RefreshLine(visible: provider.attendance.isRefreshing),
          ),
        ],
      ),
      slivers: [
        ListenableBuilder(
          listenable: provider.attendance,
          builder: (context, _) {
            final data = provider.attendance.data;
            if (data == null) {
              return SliverToBoxAdapter(
                child: SliceView<WorkspaceAttendance>(
                  slice: provider.attendance,
                  onRetry: provider.loadAttendance,
                  skeletonHeight: 360,
                  builder: (_, _) => const SizedBox.shrink(),
                ),
              );
            }
            return _content(context, provider, data);
          },
        ),
      ],
    );
  }

  Widget _content(
    BuildContext context,
    WorkspaceProvider provider,
    WorkspaceAttendance data,
  ) {
    final filter = provider.statusFilter;
    // Newest first, and only the days something happened or was owed.
    final days = data.elapsed.reversed
        .where((day) => day.status != null || !day.isOff)
        .where((day) => filter == null || day.status == filter)
        .toList(growable: false);
    final months = <DateTime, List<WorkspaceDay>>{};
    for (final day in days) {
      (months[DateTime(day.date.year, day.date.month)] ??= []).add(day);
    }

    return SliverMainAxisGroup(
      slivers: [
        SliverList.list(
          children: [
            if (provider.attendance.error != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: NoticeBanner(
                  icon: Icons.sync_problem_rounded,
                  color: context.statusColors.text(StatusTone.warning),
                  message: 'Not refreshed: ${provider.attendance.error}',
                ),
              ),
            EnterFade(child: _Standing(data: data)),
            EnterFade(order: 1, child: _CoverageNotes(totals: data.totals)),
            EnterFade(
              order: 2,
              child: _Tiles(data: data, selected: filter, onTap: _showDays),
            ),
            WorkspaceCardRow(
              children: [
                EnterFade(order: 3, child: _TimeSpent(data: data)),
                EnterFade(
                  order: 4,
                  child: _DayMix(
                    data: data,
                    selected: filter,
                    onSelect: (status) => _showDays(status),
                  ),
                ),
              ],
            ),
            EnterFade(order: 5, child: _WeekPattern(data: data)),
          ],
        ),
        SliverToBoxAdapter(
          key: const ValueKey('attendance-days-header'),
          child: Padding(
            key: _daysKey,
            padding: const EdgeInsets.fromLTRB(16, 10, 12, 4),
            child: Row(
              spacing: 8,
              children: [
                Expanded(
                  child: Text(
                    'Day by day',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (filter != null)
                  GenericChipWithAction(
                    label: '${attendanceStyle(filter).label} only',
                    color: attendanceStyle(filter).color,
                    actionIcon: Icons.close_rounded,
                    action: () => provider.setStatusFilter(null),
                  ),
                Text(
                  plural(days.length, 'day'),
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ],
            ),
          ),
        ),
        if (days.isEmpty)
          SliverToBoxAdapter(
            child: WorkspaceCard(
              child: EmptyNote(
                icon: Icons.event_busy_rounded,
                message: filter == null
                    ? 'Nothing recorded in this range yet.'
                    : 'No ${attendanceStyle(filter).label.toLowerCase()} days '
                          'in this range.',
              ),
            ),
          )
        else
          // A group each, so a month's header holds at the top while its days
          // pass and the next month's pushes it off.
          for (final MapEntry(key: month, value: rows) in months.entries)
            SliverMainAxisGroup(
              key: ValueKey(month),
              slivers: [
                PinnedHeaderSliver(child: _MonthHeader(month: month)),
                SliverList.builder(
                  itemCount: rows.length,
                  itemBuilder: (context, index) => _DayRow(
                    day: rows[index],
                    canRegularize: provider.canRegularize,
                  ),
                ),
              ],
            ),
      ],
    );
  }
}

/// Which month and year the day rows under it belong to.
class _MonthHeader extends StatelessWidget {
  final DateTime month;

  const _MonthHeader({required this.month});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      header: true,
      child: ColoredBox(
        // Opaque: the rows scroll under it.
        color: theme.scaffoldBackgroundColor,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
          child: Row(
            spacing: 10,
            children: [
              Text(
                dateFormat('MMMM yyyy').format(month),
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.primary,
                ),
              ),
              const Expanded(child: Divider(height: 1)),
            ],
          ),
        ),
      ),
    );
  }
}

/// The two dials and the averages behind them.
class _Standing extends StatelessWidget {
  final WorkspaceAttendance data;

  const _Standing({required this.data});

  @override
  Widget build(BuildContext context) {
    final totals = data.totals;
    final punctuality = data.punctuality;
    final onTime = punctuality.onTimeRate;
    final coverage = totals.workingDays == 0
        ? null
        : (totals.workingDays - totals.unrecordedDays) /
              totals.workingDays *
              100;

    return WorkspaceCard(
      icon: Icons.speed_rounded,
      title: 'Where I stand',
      subtitle: data.periodLabel.isEmpty ? null : data.periodLabel,
      child: Column(
        spacing: 14,
        children: [
          Row(
            children: [
              Expanded(
                child: _Dial(
                  value: totals.rate,
                  display: totals.rateDisplay ?? '—',
                  color: context.statusColors.text(StatusTone.success),
                  label: 'Attendance rate',
                  caption: totals.workingDays > 0
                      ? '${formatCount(totals.creditedDays)} of '
                            '${totals.workingDays} days'
                      : 'Nothing owed',
                ),
              ),
              Expanded(
                child: _Dial(
                  value: onTime,
                  display: onTime == null ? '—' : '${formatCount(onTime)}%',
                  color: onTime == null || onTime >= 90
                      ? context.statusColors.text(StatusTone.success)
                      : onTime >= 70
                      ? context.statusColors.text(StatusTone.warning)
                      : AppTheme.dangerColor,
                  label: 'On time',
                  caption: punctuality.avgCheckIn == null
                      ? 'No arrivals yet'
                      : 'Average in ${punctuality.avgCheckIn}',
                ),
              ),
            ],
          ),
          const Divider(height: 1),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Average(
                label: 'Avg arrival',
                value: punctuality.avgCheckIn ?? '—',
              ),
              _Average(
                label: 'Avg departure',
                value: punctuality.avgCheckOut ?? '—',
              ),
              _Average(
                label: 'Avg day worked',
                value: formatHours(punctuality.avgWorkHours),
              ),
              _Average(
                label: 'Coverage',
                value: coverage == null ? '—' : '${coverage.round()}%',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Dial extends StatelessWidget {
  final double? value;
  final String display;
  final Color color;
  final String label;
  final String caption;

  const _Dial({
    required this.value,
    required this.display,
    required this.color,
    required this.label,
    required this.caption,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      spacing: 4,
      children: [
        AppRingGauge(
          fraction: value == null ? null : value! / 100,
          color: color,
          child: Text(
            display,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: theme.colorScheme.onSurface,
            ),
          ),
        ),
        Text(
          label,
          textAlign: TextAlign.center,
          style: theme.textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        Text(
          caption,
          textAlign: TextAlign.center,
          style: theme.textTheme.labelMedium,
        ),
      ],
    );
  }
}

class _Average extends StatelessWidget {
  final String label;
  final String value;

  const _Average({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Column(
        spacing: 2,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Text(
            label,
            textAlign: TextAlign.center,
            style: theme.textTheme.labelMedium,
          ),
        ],
      ),
    );
  }
}

/// Why the figures are what they are. Folded away: most days there is nothing
/// to wonder about, and it should not push the figures down.
class _CoverageNotes extends StatefulWidget {
  final WorkspaceAttendanceTotals totals;

  const _CoverageNotes({required this.totals});

  @override
  State<_CoverageNotes> createState() => _CoverageNotesState();
}

class _CoverageNotesState extends State<_CoverageNotes> {
  bool _open = false;

  List<(IconData, Color, String)> get _notes {
    final totals = widget.totals;
    return [
      if (totals.unrecordedDays > 0)
        (
          Icons.warning_amber_rounded,
          context.statusColors.text(StatusTone.warning),
          '${plural(totals.unrecordedDays, 'working day')} so far with no '
              'attendance recorded. These are not counted against you — ask HR '
              'if that looks wrong.',
        ),
      if (totals.unscheduledDays > 0)
        (
          Icons.event_note_rounded,
          context.statusColors.text(StatusTone.neutral),
          '${plural(totals.unscheduledDays, 'day')} in this range had no shift '
              'on your schedule, so no attendance was owed.',
        ),
      if (totals.scheduledAhead > 0)
        (
          Icons.upcoming_rounded,
          context.statusColors.text(StatusTone.info),
          '${plural(totals.scheduledAhead, 'scheduled day')} still ahead, so '
              'not in your rate yet.',
        ),
      if (totals.creditedAheadDays > 0)
        (
          Icons.event_available_rounded,
          context.statusColors.text(StatusTone.info),
          '${plural(totals.creditedAheadDays, 'day')} of approved leave not '
              'come round yet, counting towards neither side of your rate.',
        ),
      if (totals.creditedOffDays > 0)
        (
          Icons.star_rounded,
          context.statusColors.text(StatusTone.success),
          'You were at work on ${plural(totals.creditedOffDays, 'day')} that '
              'were a holiday or weekly off. Nothing was owed on them, so they '
              'are not in your rate.',
        ),
      if (totals.creditedUnscheduledDays > 0)
        (
          Icons.help_outline_rounded,
          context.statusColors.text(StatusTone.warning),
          '${plural(totals.creditedUnscheduledDays, 'day')} you attended had '
              'no shift on your schedule, so they are not in your rate. Your '
              'work schedule may start later than your attendance does.',
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final notes = _notes;
    if (notes.isEmpty) return const SizedBox.shrink();
    return WorkspaceCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          InkWell(
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                spacing: 8,
                children: [
                  const Icon(
                    Icons.info_outline_rounded,
                    size: 18,
                    color: AppTheme.primaryColor,
                  ),
                  Expanded(
                    child: Text(
                      '${plural(notes.length, 'note')} about these figures',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                  ),
                  AnimatedRotation(
                    turns: _open ? 0.5 : 0,
                    duration: kWorkspaceMotion,
                    child: const Icon(Icons.keyboard_arrow_down_rounded),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: kWorkspaceMotion,
            curve: kWorkspaceCurve,
            alignment: Alignment.topCenter,
            child: _open
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                    child: Column(
                      spacing: 6,
                      children: [
                        for (final (icon, color, message) in notes)
                          NoticeBanner(
                            icon: icon,
                            color: color,
                            message: message,
                          ),
                      ],
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

/// The headline counts. Tapping one narrows the day list to it.
class _Tiles extends StatelessWidget {
  final WorkspaceAttendance data;
  final String? selected;
  final ValueChanged<String?> onTap;

  const _Tiles({
    required this.data,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final counts = data.byStatus;
    final totals = data.totals;
    final punctuality = data.punctuality;

    StatTile tile(
      String label,
      String value,
      String detail,
      IconData icon,
      Color color, [
      String? status,
    ]) => StatTile(
      icon: icon,
      color: color,
      label: label,
      value: value,
      detail: detail,
      selected: status != null && selected == status,
      onTap: () => onTap(status),
    );

    return WorkspaceCard(
      padding: const EdgeInsets.all(10),
      // From the card's own width: the window is wider than the tab beside
      // the sidebar. A phone (346 inside the card) takes 3, a wide tab all 6.
      child: LayoutBuilder(
        builder: (context, constraints) => StatTileGrid(
          columns: _tileColumns(constraints.maxWidth),
          tiles: [
            tile(
              'Present',
              '${counts['present'] ?? 0}',
              '${counts['late'] ?? 0} late · ${counts['half_day'] ?? 0} half',
              Icons.check_circle_rounded,
              context.statusColors.text(StatusTone.success),
              'present',
            ),
            tile(
              'Absent',
              '${counts['absent'] ?? 0}',
              totals.workingDays > 0
                  ? 'of ${totals.workingDays} owed'
                  : 'nothing owed',
              Icons.cancel_rounded,
              AppTheme.dangerColor,
              'absent',
            ),
            tile(
              'On leave',
              '${(counts['on_leave'] ?? 0) + (counts['exchanged_leave'] ?? 0)}',
              '${plural(totals.offDays, 'day')} off',
              Icons.luggage_rounded,
              context.statusColors.readable(
                AppStatusColors.hue(AccentHue.teal),
              ),
              'on_leave',
            ),
            tile(
              'Hours',
              formatHours(punctuality.totalWorkHours),
              punctuality.avgWorkHours == null
                  ? 'none recorded'
                  : '${formatHours(punctuality.avgWorkHours)} a day',
              Icons.hourglass_bottom_rounded,
              _regularColor,
            ),
            tile(
              'Overtime',
              formatHours(punctuality.totalOvertimeHours),
              'beyond your shift',
              Icons.alarm_rounded,
              _overtimeColor,
            ),
            tile(
              'Late',
              '${punctuality.lateDays}',
              punctuality.onTimeRate == null
                  ? 'no arrivals yet'
                  : '${formatCount(punctuality.onTimeRate!)}% on time',
              Icons.watch_later_rounded,
              context.statusColors.readable(
                AppStatusColors.hue(AccentHue.amber),
              ),
              'late',
            ),
          ],
        ),
      ),
    );
  }

  static int _tileColumns(double width) => width >= 780
      ? 6
      : width >= 340
      ? 3
      : 2;
}

class _Segments<T extends Object> extends StatelessWidget {
  final Map<T, String> segments;
  final T selected;
  final ValueChanged<T> onChanged;

  const _Segments({
    required this.segments,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: double.infinity,
      child: CupertinoSlidingSegmentedControl<T>(
        groupValue: selected,
        children: {
          for (final entry in segments.entries)
            entry.key: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
              child: Text(
                entry.value,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: theme.brightness == Brightness.dark
                      ? Colors.white
                      : null,
                ),
              ),
            ),
        },
        onValueChanged: (value) {
          if (value != null) onChanged(value);
        },
      ),
    );
  }
}

/// Daily hours, split at the end of the shift, or the running total against
/// what was expected.
class _TimeSpent extends StatefulWidget {
  final WorkspaceAttendance data;

  const _TimeSpent({required this.data});

  @override
  State<_TimeSpent> createState() => _TimeSpentState();
}

class _TimeSpentState extends State<_TimeSpent> {
  bool _running = false;

  @override
  Widget build(BuildContext context) {
    final elapsed = widget.data.elapsed;
    final cumulative = widget.data.cumulative;
    final pattern = elapsed.length > 31 ? 'd/M' : 'd';
    final label = dateFormat(pattern);

    // Overtime is part of the day's worked hours, not beside them, so the first
    // series is what is left and the two add up to the day.
    double overtime(WorkspaceDay day) =>
        (day.overtimeHours ?? 0).clamp(0, 24).toDouble();
    double regular(WorkspaceDay day) =>
        ((day.workHours ?? 0) - overtime(day)).clamp(0, 24).toDouble();
    final hasExpected = cumulative.any((row) => row.expected != null);

    return WorkspaceCard(
      icon: Icons.bar_chart_rounded,
      title: 'How the time was spent',
      child: Column(
        spacing: 12,
        children: [
          _Segments<bool>(
            segments: const {false: 'Daily hours', true: 'Running total'},
            selected: _running,
            onChanged: (value) => setState(() => _running = value),
          ),
          AnimatedSwitcher(
            duration: kWorkspaceMotion,
            switchInCurve: kWorkspaceCurve,
            switchOutCurve: kWorkspaceCurve,
            child: _running
                ? AppMultiTrendChart(
                    key: const ValueKey('running'),
                    height: 220,
                    categories: [
                      for (final row in cumulative) label.format(row.date),
                    ],
                    categoryInterval: cumulative.length > 10
                        ? (cumulative.length / 6).ceilToDouble()
                        : null,
                    valueFormatter: (value) => '${value.round()}h',
                    series: cumulative.isEmpty
                        ? const []
                        : [
                            ChartSeries(
                              name: 'Worked to date',
                              color: context.statusColors.readableGraphic(
                                _regularColor,
                              ),
                              values: [
                                for (final row in cumulative) row.worked,
                              ],
                            ),
                            if (hasExpected)
                              ChartSeries(
                                name: 'Expected to date',
                                color: context.statusColors.text(
                                  StatusTone.neutral,
                                ),
                                values: [
                                  for (final row in cumulative)
                                    row.expected ?? 0,
                                ],
                              ),
                          ],
                    emptyLabel: 'No hours recorded in this range.',
                  )
                : AppStackedColumnChart(
                    key: const ValueKey('daily'),
                    categories: [
                      for (final day in elapsed) label.format(day.date),
                    ],
                    minSlotWidth: pattern == 'd' ? 22 : 30,
                    valueFormatter: (value) => value == value.roundToDouble()
                        ? '${value.round()}h'
                        : formatHours(value),
                    series: [
                      ChartSeries(
                        name: 'Regular hours',
                        color: context.statusColors.readableGraphic(
                          _regularColor,
                        ),
                        values: [for (final day in elapsed) regular(day)],
                      ),
                      ChartSeries(
                        name: 'Overtime',
                        color: context.statusColors.readableGraphic(
                          _overtimeColor,
                        ),
                        values: [for (final day in elapsed) overtime(day)],
                      ),
                    ],
                    emptyLabel: 'No hours recorded in this range.',
                  ),
          ),
        ],
      ),
    );
  }
}

/// How the days were spent; the rows are also the day list's filter.
class _DayMix extends StatelessWidget {
  final WorkspaceAttendance data;
  final String? selected;
  final ValueChanged<String> onSelect;

  const _DayMix({
    required this.data,
    required this.selected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final statuses = [
      for (final status in attendanceStatusOrder)
        if ((data.byStatus[status] ?? 0) > 0) status,
    ];
    final total = statuses.fold<int>(
      0,
      (sum, status) => sum + data.byStatus[status]!,
    );

    return WorkspaceCard(
      icon: Icons.donut_large_rounded,
      title: 'How the days were spent',
      child: Column(
        spacing: 8,
        children: [
          AppDonutChart(
            fallbackColor: context.statusColors.text(StatusTone.neutral),
            maxHeight: 180,
            centerSpaceRadius: 52,
            sectionRadius: 24,
            showLegend: false,
            centerLabel: 'Days',
            emptyLabel: 'Nothing recorded in this range.',
            data: [
              for (final status in statuses)
                ChartDataPoint(
                  name: attendanceStyle(status).label,
                  value: data.byStatus[status]!,
                  color: context.statusColors.readable(
                    attendanceStyle(status).color,
                  ),
                ),
            ],
          ),
          for (final status in statuses)
            Material(
              color: selected == status
                  ? context.statusColors
                        .readable(attendanceStyle(status).color)
                        .withAlpha(35)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                // The derived states have no record to list.
                onTap: status == 'off' || status == 'no_record'
                    ? null
                    : () => onSelect(status),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 8,
                  ),
                  child: Row(
                    spacing: 8,
                    children: [
                      Icon(
                        Icons.circle,
                        size: 10,
                        color: context.statusColors.readable(
                          attendanceStyle(status).color,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          attendanceStyle(status).label,
                          style: theme.textTheme.labelLarge,
                        ),
                      ),
                      Text(
                        '${data.byStatus[status]}',
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(
                        width: 44,
                        child: Text(
                          '${(data.byStatus[status]! / total * 100).round()}%',
                          textAlign: TextAlign.end,
                          style: theme.textTheme.labelMedium,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A habit rather than an incident: which weekday runs short or late.
class _WeekPattern extends StatefulWidget {
  final WorkspaceAttendance data;

  const _WeekPattern({required this.data});

  @override
  State<_WeekPattern> createState() => _WeekPatternState();
}

class _WeekPatternState extends State<_WeekPattern> {
  bool _late = false;

  @override
  Widget build(BuildContext context) {
    final rows = widget.data.byWeekday.where((row) => row.days > 0).toList();
    final buckets = widget.data.lateBuckets.where((row) => row.value > 0);

    return WorkspaceCard(
      icon: Icons.view_week_rounded,
      title: 'Your week',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          _Segments<bool>(
            segments: const {false: 'Average hours', true: 'Average late'},
            selected: _late,
            onChanged: (value) => setState(() => _late = value),
          ),
          AppBarChart(
            height: 190,
            fallbackColor: _late
                ? AppTheme.dangerColor
                : context.statusColors.readable(
                    AppStatusColors.hue(AccentHue.lightBlue),
                  ),
            barWidth: 18,
            valueFormatter: (value) => _late
                ? '${value.round()}m'
                : value == value.roundToDouble()
                ? '${value.round()}h'
                : formatHours(value),
            emptyLabel: 'Not enough recorded days to show a pattern yet.',
            data: [
              for (final row in rows)
                ChartDataPoint(
                  name: row.weekday,
                  value: (_late ? row.avgLateMinutes : row.avgWorkHours) ?? 0,
                ),
            ],
          ),
          if (buckets.isNotEmpty)
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final bucket in buckets)
                  GenericChip(
                    label: '${bucket.key}: ${bucket.value}',
                    color: bucket.key == 'On time'
                        ? context.statusColors.text(StatusTone.success)
                        : context.statusColors.text(StatusTone.warning),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _DayRow extends StatelessWidget {
  final WorkspaceDay day;
  final bool canRegularize;

  const _DayRow({required this.day, required this.canRegularize});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = attendanceStyle(day.displayStatus);
    final extras = [
      if ((day.overtimeHours ?? 0) > 0) '+${formatHours(day.overtimeHours)} OT',
      if (day.lateMinutes > 0) '${day.lateMinutes}m late',
    ].join('\n');

    return LayoutBuilder(
      builder: (context, constraints) => Card(
        margin: const EdgeInsets.fromLTRB(12, 3, 12, 3),
        elevation: 1,
        color: day.isToday
            ? Color.alphaBlend(
                AppTheme.primaryColor.withAlpha(28),
                theme.cardTheme.color ?? theme.colorScheme.surface,
              )
            : null,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
          child: Row(
            spacing: 10,
            children: [
              Container(
                width: 4,
                height: 36,
                decoration: BoxDecoration(
                  color: context.statusColors.readable(style.color),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 34),
                child: Column(
                  children: [
                    Text(
                      '${day.date.day}',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      dateFormat('EEE').format(day.date),
                      style: theme.textTheme.labelMedium,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      spacing: 4,
                      children: [
                        Flexible(
                          child: Text(
                            style.label,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: context.statusColors.readable(style.color),
                            ),
                          ),
                        ),
                        if (day.isRegularized)
                          Tooltip(
                            message: 'Regularized',
                            child: Icon(
                              Icons.verified_outlined,
                              size: 14,
                              color: context.statusColors.readableGraphic(
                                AppStatusColors.hue(AccentHue.cyan),
                              ),
                            ),
                          ),
                      ],
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '${day.checkIn ?? '—'}  –  ${day.checkOut ?? '—'}',
                        style: theme.textTheme.labelLarge,
                      ),
                    ),
                  ],
                ),
              ),
              // Capped, so a day both late and over wraps instead of pushing
              // the row off the screen.
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: constraints.maxWidth * 0.3,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      formatHours(day.workHours),
                      textAlign: TextAlign.end,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (extras.isNotEmpty)
                      Text(
                        extras,
                        textAlign: TextAlign.end,
                        style: theme.textTheme.labelMedium,
                      ),
                  ],
                ),
              ),
              if (canRegularize && !day.isOff)
                IconButton(
                  tooltip: 'Regularize ${formatShortDay(day.date)}',
                  visualDensity: VisualDensity.compact,
                  onPressed: () =>
                      openRegularizationForm(context, date: day.date),
                  icon: const Icon(Icons.edit_calendar_rounded, size: 18),
                )
              else
                const SizedBox(width: 6),
            ],
          ),
        ),
      ),
    );
  }
}
