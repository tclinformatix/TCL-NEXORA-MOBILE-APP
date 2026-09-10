import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../models/attendance/attendance_records_models.dart';
import '../../../providers/attendanceProviders/attendance_record_provider.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/color_resolver.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/charts/app_charts.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../utils/attendance_records_utils.dart';
import '../widgets/analytics_kpi_tile.dart';

class AttendanceAnalyticsModal extends StatefulWidget {
  const AttendanceAnalyticsModal({super.key});

  @override
  State<AttendanceAnalyticsModal> createState() =>
      _AttendanceAnalyticsModalState();
}

class _AttendanceAnalyticsModalState extends State<AttendanceAnalyticsModal> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<AttendanceRecordProvider>().fetchAttendanceAnalytics(
        force: true,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AttendanceRecordProvider>(
      builder: (context, provider, _) {
        return SafeArea(
          child: SizedBox(
            height: MediaQuery.sizeOf(context).height * 0.94,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: CustomScrollView(
                slivers: [
                  ModalHeaderSliverAppBar(
                    icon: Icons.analytics_outlined,
                    title: 'Attendance Analytics',
                    onClose: () => Navigator.pop(context),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    sliver: SliverToBoxAdapter(
                      child: _buildBody(context, provider),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildBody(BuildContext context, AttendanceRecordProvider provider) {
    if (provider.analyticsStatus == DataUiStatus.initial ||
        provider.analyticsStatus == DataUiStatus.loading) {
      return const SizedBox(
        height: 420,
        child: Center(child: CircularProgressIndicator()),
      );
    }

    final analytics = provider.analyticsIsCurrent ? provider.analytics : null;
    if (provider.analyticsStatus == DataUiStatus.error || analytics == null) {
      return _AnalyticsErrorView(
        message:
            provider.analyticsError ?? 'Failed to load attendance analytics',
        onRetry: () => provider.fetchAttendanceAnalytics(force: true),
      );
    }

    return _AnalyticsContent(analytics: analytics, provider: provider);
  }
}

class _AnalyticsContent extends StatelessWidget {
  final AttendanceAnalyticsModel analytics;
  final AttendanceRecordProvider provider;

  const _AnalyticsContent({required this.analytics, required this.provider});

  List<ChartDataPoint> get _statusPoints {
    final source = analytics.statusBreakdown.isNotEmpty
        ? analytics.statusBreakdown
        : [
            AttendanceAnalyticsStatusModel(
              status: 'present',
              label: 'Present',
              count: analytics.headcount.present,
            ),
            AttendanceAnalyticsStatusModel(
              status: 'absent',
              label: 'Absent',
              count: analytics.headcount.absent,
            ),
            AttendanceAnalyticsStatusModel(
              status: 'late',
              label: 'Late',
              count: analytics.headcount.late,
            ),
            AttendanceAnalyticsStatusModel(
              status: 'half_day',
              label: 'Half Day',
              count: analytics.headcount.halfDay,
            ),
            AttendanceAnalyticsStatusModel(
              status: 'on_leave',
              label: 'On Leave',
              count: analytics.headcount.onLeave,
            ),
            AttendanceAnalyticsStatusModel(
              status: 'exchanged_leave',
              label: 'Exchanged Leave',
              count: analytics.headcount.exchangedLeave,
            ),
            AttendanceAnalyticsStatusModel(
              status: 'holiday',
              label: 'Holiday',
              count: analytics.headcount.holiday,
            ),
          ];

    return source
        .map(
          (status) => ChartDataPoint(
            name: status.label.isEmpty
                ? _titleCase(status.status.replaceAll('_', ' '))
                : status.label,
            value: status.count,
            color: ColorResolver.attendanceStatusColor(status.status),
          ),
        )
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final statusPoints = _statusPoints;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _DayContext(day: analytics.day, provider: provider),
        const SizedBox(height: 12),
        _KpiGrid(
          analytics: analytics,
          selectedStatus: provider.selectedStatus,
          onSelectStatus: provider.selectStatus,
        ),
        const SizedBox(height: 16),
        _ResponsiveAnalyticsGrid(
          maxColumns: 3,
          children: [
            _AnalyticsSectionCard(
              title: 'Day composition',
              icon: Icons.layers_outlined,
              minHeight: 320,
              child: _DayComposition(
                analytics: analytics,
                statusPoints: statusPoints,
              ),
            ),
            _AnalyticsSectionCard(
              title: 'Status split',
              icon: Icons.pie_chart_outline_rounded,
              minHeight: 320,
              child: _StatusSplit(
                total: analytics.headcount.total,
                statusPoints: statusPoints,
              ),
            ),
            _AnalyticsSectionCard(
              title: 'Attendance rate trend',
              icon: Icons.monitor_heart_outlined,
              minHeight: 320,
              child: _AttendanceTrend(trend: analytics.trend),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _ResponsiveAnalyticsGrid(
          maxColumns: 2,
          wideBreakpoint: 980,
          children: [
            _AnalyticsSectionCard(
              title: 'Absences by department (top 8)',
              icon: Icons.corporate_fare_outlined,
              minHeight: 320,
              child: _DepartmentAbsences(
                departments: analytics.departmentBreakdown,
              ),
            ),
            _AnalyticsSectionCard(
              title: 'Needs attention',
              icon: Icons.notifications_active_outlined,
              titleColor: AppTheme.dangerColor,
              minHeight: 320,
              child: _NeedsAttention(analytics: analytics),
            ),
          ],
        ),
      ],
    );
  }
}

class _DayContext extends StatelessWidget {
  final AttendanceAnalyticsDayModel day;
  final AttendanceRecordProvider provider;

  const _DayContext({required this.day, required this.provider});

  @override
  Widget build(BuildContext context) {
    final location = provider.selectedLocation;
    final department = provider.selectedDepartment;
    final status = provider.selectedStatus;
    final dateLabel = DateFormat(
      'EEEE, d MMM yyyy',
    ).format(provider.selectedDate);

    Widget filterChip({
      required String label,
      required Color color,
      required VoidCallback onClear,
    }) {
      return GenericChipWithAction(
        label: label,
        color: color,
        actionIcon: Icons.close_rounded,
        action: onClear,
      );
    }

    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: [
        filterChip(
          label: dateLabel,
          color: AppTheme.primaryColor,
          onClear: () async {
            final now = DateTime.now();
            final today = DateTime(now.year, now.month, now.day);
            if (DateUtils.isSameDay(provider.selectedDate, today)) return;
            await provider.selectDate(today);
            await provider.fetchAttendanceAnalytics(force: true);
          },
        ),
        if (location != null)
          filterChip(
            label: nameWithCode(location.name, location.locationCode),
            color: Colors.teal,
            onClear: () => provider.selectLocation(null),
          ),
        if (department != null)
          filterChip(
            label: nameWithCode(department.name, department.departmentCode),
            color: Colors.indigo,
            onClear: () => provider.selectDepartment(null),
          ),
        if (status != null)
          filterChip(
            label:
                provider.statusChoices[status] ??
                _titleCase(status.replaceAll('_', ' ')),
            color: ColorResolver.attendanceStatusColor(status),
            onClear: () => provider.selectStatus(null),
          ),
        if (day.isHoliday)
          GenericChip(
            label: day.holidayName?.isNotEmpty == true
                ? 'Holiday: ${day.holidayName}'
                : 'Holiday',
            color: Colors.deepPurple,
          ),
      ],
    );
  }
}

class _KpiGrid extends StatelessWidget {
  final AttendanceAnalyticsModel analytics;
  final String? selectedStatus;
  final ValueChanged<String?> onSelectStatus;

  const _KpiGrid({
    required this.analytics,
    required this.selectedStatus,
    required this.onSelectStatus,
  });

  @override
  Widget build(BuildContext context) {
    final headcount = analytics.headcount;
    final rates = analytics.rates;
    final hours = analytics.hours;
    final items = <Widget>[
      AnalyticsKpiTile(
        icon: Icons.groups_2_outlined,
        label: 'Scheduled',
        value: '${headcount.scheduled}',
        detail: '${headcount.total} records on this day',
        color: Colors.blue,
        showBorder: true,
        isSelected: selectedStatus == null,
        onTap: () => onSelectStatus(null),
      ),
      AnalyticsKpiTile(
        icon: Icons.check_circle_outline_rounded,
        label: 'Attended',
        value: '${headcount.attended}',
        detail: '${_formatRate(rates.attendanceRate)} of scheduled',
        color: Colors.green,
        showBorder: true,
        isSelected: selectedStatus == 'present',
        onTap: () => onSelectStatus('present'),
      ),
      AnalyticsKpiTile(
        icon: Icons.timer_outlined,
        label: 'Late',
        value: '${headcount.late}',
        detail: '${_formatRate(rates.punctualityRate)} on time',
        color: Colors.amber.shade700,
        showBorder: true,
        isSelected: selectedStatus == 'late',
        onTap: () => onSelectStatus('late'),
      ),
      AnalyticsKpiTile(
        icon: Icons.cancel_outlined,
        label: 'Absent',
        value: '${headcount.absent}',
        detail: '${_formatRate(rates.absenceRate)} of scheduled',
        color: AppTheme.dangerColor,
        showBorder: true,
        isSelected: selectedStatus == 'absent',
        onTap: () => onSelectStatus('absent'),
      ),
      AnalyticsKpiTile(
        icon: Icons.event_busy_outlined,
        label: 'On Leave',
        value: '${headcount.onLeave}',
        detail: 'Approved leave records',
        color: Colors.indigo,
        showBorder: true,
        isSelected: selectedStatus == 'on_leave',
        onTap: () => onSelectStatus('on_leave'),
      ),
      AnalyticsKpiTile(
        icon: Icons.more_time_rounded,
        label: 'Overtime',
        value: _formatHours(hours.totalOvertimeHours),
        detail: '${hours.overtimeEmployeeCount} employees',
        color: Colors.cyan.shade700,
        showBorder: true,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 1180
            ? 6
            : constraints.maxWidth >= 680
            ? 3
            : constraints.maxWidth >= 300
            ? 2
            : 1;
        const gap = 10.0;
        final itemWidth =
            (constraints.maxWidth - (columns - 1) * gap) / columns;
        final itemHeight = columns <= 2 ? 130.0 : 120.0;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final item in items)
              SizedBox(width: itemWidth, height: itemHeight, child: item),
          ],
        );
      },
    );
  }
}

class _ResponsiveAnalyticsGrid extends StatelessWidget {
  final List<Widget> children;
  final int maxColumns;
  final double wideBreakpoint;

  const _ResponsiveAnalyticsGrid({
    required this.children,
    required this.maxColumns,
    this.wideBreakpoint = 1180,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= wideBreakpoint
            ? maxColumns
            : constraints.maxWidth >= 700
            ? math.min(2, maxColumns)
            : 1;
        const gap = 16.0;
        final itemWidth =
            (constraints.maxWidth - (columns - 1) * gap) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final child in children)
              SizedBox(width: itemWidth, child: child),
          ],
        );
      },
    );
  }
}

class _AnalyticsSectionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget child;
  final double minHeight;
  final Color? titleColor;

  const _AnalyticsSectionCard({
    required this.title,
    required this.icon,
    required this.child,
    required this.minHeight,
    this.titleColor,
  });

  @override
  Widget build(BuildContext context) {
    final accent = titleColor ?? AppTheme.primaryColor;
    return Container(
      constraints: BoxConstraints(minHeight: minHeight),
      padding: const EdgeInsets.all(16),
      decoration: ShapeDecoration(
        color: Theme.of(context).cardTheme.color,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: Theme.of(context).dividerColor),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 19, color: accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: titleColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

class _DayComposition extends StatelessWidget {
  final AttendanceAnalyticsModel analytics;
  final List<ChartDataPoint> statusPoints;

  const _DayComposition({required this.analytics, required this.statusPoints});

  @override
  Widget build(BuildContext context) {
    final total = analytics.headcount.total;
    final tooltipData = <String, Map<String, Object?>>{
      for (final point in statusPoints)
        point.name: {
          'Share': total > 0
              ? '${(point.value.toDouble() / total * 100).toStringAsFixed(1)}%'
              : '0%',
        },
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Text(
                'RECORDS ON THIS DAY',
                style: Theme.of(context).textTheme.labelMedium,
              ),
            ),
            Text(
              '$total',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
          ],
        ),
        const SizedBox(height: 4),
        AppStackedBarChart(
          data: statusPoints,
          fallbackColor: AppTheme.primaryColor,
          height: 18,
          barHeight: 18,
          tooltipData: tooltipData,
        ),
        const SizedBox(height: 12),
        for (final point in statusPoints)
          _CompositionRow(point: point, total: total),
        const SizedBox(height: 14),
        _MiniMetricGrid(
          children: [
            _MiniMetric(
              label: 'Avg worked',
              value: _formatHours(analytics.hours.averageWorkhours),
              icon: Icons.timelapse_rounded,
              color: Colors.blue,
            ),
            _MiniMetric(
              label: 'Standard day',
              value: _formatHours(analytics.hours.standardWorkHours),
              icon: Icons.calendar_today_outlined,
              color: Colors.blueGrey,
            ),
            _MiniMetric(
              label: 'On time',
              value: _formatRate(analytics.rates.punctualityRate),
              icon: Icons.check_circle_outline_rounded,
              color: Colors.green,
            ),
            _MiniMetric(
              label: 'Avg lateness',
              value: '${analytics.punctuality.averageLateMinutes.round()}m',
              icon: Icons.timer_outlined,
              color: Colors.amber.shade700,
            ),
          ],
        ),
      ],
    );
  }
}

class _CompositionRow extends StatelessWidget {
  final ChartDataPoint point;
  final int total;

  const _CompositionRow({required this.point, required this.total});

  @override
  Widget build(BuildContext context) {
    final percent = total > 0 ? point.value.toDouble() / total * 100 : 0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(
              color: point.color ?? AppTheme.primaryColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              point.name,
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ),
          Text(
            '${point.value}',
            style: Theme.of(
              context,
            ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(width: 14),
          SizedBox(
            width: 34,
            child: Text(
              '${percent.round()}%',
              textAlign: TextAlign.end,
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniMetricGrid extends StatelessWidget {
  final List<Widget> children;

  const _MiniMetricGrid({required this.children});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 8.0;
        final width = constraints.maxWidth >= 300
            ? (constraints.maxWidth - gap) / 2
            : constraints.maxWidth;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final child in children) SizedBox(width: width, child: child),
          ],
        );
      },
    );
  }
}

class _MiniMetric extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _MiniMetric({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: color.withAlpha(18),
        border: Border.all(color: color.withAlpha(70)),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: color.withAlpha(35),
              borderRadius: BorderRadius.circular(7),
            ),
            child: Icon(icon, size: 16, color: color),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall,
                ),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: color,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusSplit extends StatelessWidget {
  final int total;
  final List<ChartDataPoint> statusPoints;

  const _StatusSplit({required this.total, required this.statusPoints});

  @override
  Widget build(BuildContext context) {
    return AppDonutChart(
      data: statusPoints,
      fallbackColor: AppTheme.primaryColor,
      centerSpaceRadius: 58,
      sectionRadius: 27,
      centerLabel: 'Records',
      centerValue: '$total',
      tooltipData: {
        for (final point in statusPoints)
          point.name: {
            'Share': total > 0
                ? '${(point.value.toDouble() / total * 100).toStringAsFixed(1)}%'
                : '0%',
          },
      },
    );
  }
}

class _AttendanceTrend extends StatelessWidget {
  final List<AttendanceAnalyticsTrendModel> trend;

  const _AttendanceTrend({required this.trend});

  @override
  Widget build(BuildContext context) {
    final points = trend
        .map(
          (item) => ChartDataPoint(
            name: _shortDate(item.date),
            value: item.attendanceRate,
          ),
        )
        .toList(growable: false);
    final tooltipData = <String, Map<String, Object?>>{
      for (var index = 0; index < trend.length; index++)
        points[index].name: {
          'Scheduled': trend[index].scheduled,
          'Attended': trend[index].attended,
          'Absent': trend[index].absent,
          'Late': trend[index].late,
        },
    };
    final rates = trend.map((item) => item.attendanceRate).toList();
    final minRate = rates.isEmpty
        ? null
        : math
              .max(0, ((rates.reduce(math.min) - 2) / 2).floor() * 2)
              .toDouble();
    final maxRate = rates.isEmpty
        ? null
        : math
              .min(100, ((rates.reduce(math.max) + 2) / 2).ceil() * 2)
              .toDouble();

    return AppTrendChart(
      data: points,
      fallbackColor: Colors.teal,
      height: 320,
      minValue: minRate,
      maxValue: maxRate,
      categoryInterval: trend.length > 20 ? 3 : null,
      valueAxisReservedSize: 40,
      valueFormatter: (value) => '${_compactNumber(value)}%',
      tooltipData: tooltipData,
    );
  }
}

class _DepartmentAbsences extends StatelessWidget {
  final List<AttendanceAnalyticsBreakdownModel> departments;

  const _DepartmentAbsences({required this.departments});

  @override
  Widget build(BuildContext context) {
    final points = departments
        .map((item) => ChartDataPoint(name: item.name, value: item.absent))
        .toList(growable: false);
    return AppBarChart(
      data: points,
      fallbackColor: AppTheme.dangerColor,
      dataOrder: ChartDataOrder.highestFirst,
      itemLimit: 8,
      swapAxes: true,
      barWidth: 20,
      categoryAxisReservedSize: 80,
      valueAxisReservedSize: 20,
      showValueLabels: true,
      valueFormatter: (value) => value.toInt().toString(),
      tooltipData: {
        for (final item in departments)
          item.name: {
            'Scheduled': item.scheduled,
            'Attended': item.attended,
            'Late': item.late,
            'On leave': item.onLeave,
            'Attendance': _formatRate(item.attendanceRate),
          },
      },
    );
  }
}

enum _AttentionView { lateArrivals, shortestDays }

class _NeedsAttention extends StatefulWidget {
  final AttendanceAnalyticsModel analytics;

  const _NeedsAttention({required this.analytics});

  @override
  State<_NeedsAttention> createState() => _NeedsAttentionState();
}

class _NeedsAttentionState extends State<_NeedsAttention> {
  _AttentionView _selectedView = _AttentionView.lateArrivals;

  @override
  Widget build(BuildContext context) {
    final analytics = widget.analytics;
    final threshold = _compactNumber(analytics.hours.shortDayThreshold);
    final isShowingLate = _selectedView == _AttentionView.lateArrivals;
    final List<({String name, String employeeId, String pk, String metric})>
    employees;
    final String listTitle;
    final String emptyMessage;

    if (isShowingLate) {
      listTitle = 'LATEST ARRIVALS';
      emptyMessage = 'No late arrivals to show.';
      employees = analytics.punctuality.worstLate
          .take(5)
          .map(
            (employee) => (
              name: employee.name,
              employeeId: employee.employeeId,
              pk: employee.pk,
              metric: '${employee.lateMinutes}m late',
            ),
          )
          .toList(growable: false);
    } else {
      listTitle = 'SHORTEST DAYS (UNDER ${threshold}H)';
      emptyMessage = 'No short workdays to show.';
      employees = analytics.hours.shortestDays
          .take(5)
          .map(
            (employee) => (
              name: employee.name,
              employeeId: employee.employeeId,
              pk: employee.pk,
              metric: '${_formatHours(employee.workhours)} worked',
            ),
          )
          .toList(growable: false);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 520 ? 3 : 1;
            const gap = 8.0;
            final width =
                (constraints.maxWidth - (columns - 1) * gap) / columns;
            final items = [
              _AttentionMetric(
                label: 'Late arrivals',
                value: '${analytics.punctuality.lateCount}',
                icon: Icons.timer_outlined,
                color: Colors.amber.shade700,
                isSelected: isShowingLate,
                onTap: () =>
                    setState(() => _selectedView = _AttentionView.lateArrivals),
              ),
              _AttentionMetric(
                label: 'Under ${threshold}h',
                value: '${analytics.hours.shortDayCount}',
                icon: Icons.hourglass_bottom_rounded,
                color: Colors.amber.shade700,
                isSelected: !isShowingLate,
                onTap: () =>
                    setState(() => _selectedView = _AttentionView.shortestDays),
              ),
              _AttentionMetric(
                label: 'Unverified',
                value: '${analytics.coverage.unverified}',
                icon: Icons.help_outline_rounded,
                color: Colors.blueGrey,
              ),
            ];
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final item in items) SizedBox(width: width, child: item),
              ],
            );
          },
        ),
        const SizedBox(height: 12),
        _CoverageNotice(coverage: analytics.coverage),
        const SizedBox(height: 14),
        Text(
          listTitle,
          style: Theme.of(
            context,
          ).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        if (employees.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Center(
              child: Text(
                emptyMessage,
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ),
          )
        else
          for (var index = 0; index < employees.length; index++) ...[
            _AttentionEmployeeRow(
              name: employees[index].name,
              employeeId: employees[index].employeeId,
              pk: employees[index].pk,
              metric: employees[index].metric,
            ),
            if (index < employees.length - 1) const SizedBox(height: 8),
          ],
      ],
    );
  }
}

class _AttentionMetric extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final bool isSelected;
  final VoidCallback? onTap;

  const _AttentionMetric({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.isSelected = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color.withAlpha(isSelected ? 35 : 18),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(9),
        side: BorderSide(
          color: color.withAlpha(isSelected ? 255 : 95),
          width: isSelected ? 1.5 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
          child: Row(
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: color,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                value,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: color,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CoverageNotice extends StatelessWidget {
  final AttendanceAnalyticsCoverageModel coverage;

  const _CoverageNotice({required this.coverage});

  String get _message {
    if (!coverage.dayCovered) {
      if (coverage.coverageTrackedFrom case final trackedFrom?) {
        return 'Coverage is tracked from $trackedFrom. Punch completeness '
            'cannot be confirmed for this date.';
      }
      return 'These records fall outside tracked attendance coverage, so '
          'punch completeness cannot be confirmed.';
    }
    if (coverage.unverified > 0) {
      return '${coverage.unverified} records have not been verified yet.';
    }
    if (coverage.missingCheckout > 0) {
      return '${coverage.missingCheckout} records are missing a checkout.';
    }
    return 'Attendance coverage checks are complete for this day.';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.blueGrey.withAlpha(25),
        border: Border.all(color: Colors.blueGrey.withAlpha(80)),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline_rounded, size: 17),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _message,
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ),
        ],
      ),
    );
  }
}

class _AttentionEmployeeRow extends StatelessWidget {
  final String name;
  final String employeeId;
  final String pk;
  final String metric;

  const _AttentionEmployeeRow({
    required this.name,
    required this.employeeId,
    required this.pk,
    required this.metric,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).dividerColor),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name.isEmpty ? 'Unknown employee' : name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(
                    context,
                  ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 2),
                Text(
                  employeeId.isEmpty ? pk : employeeId,
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          GenericChip(label: metric, color: Colors.amber.shade700),
        ],
      ),
    );
  }
}

class _AnalyticsErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _AnalyticsErrorView({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 420,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.analytics_outlined,
                size: 52,
                color: AppTheme.dangerColor,
              ),
              const SizedBox(height: 12),
              Text(
                message,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _formatRate(double value) => '${_compactNumber(value)}%';

String _compactNumber(num value) {
  final asDouble = value.toDouble();
  return asDouble == asDouble.roundToDouble()
      ? asDouble.toInt().toString()
      : asDouble.toStringAsFixed(1);
}

String _formatHours(double value) {
  if (!value.isFinite || value <= 0) return '0m';
  final totalMinutes = (value * 60).round();
  final hours = totalMinutes ~/ 60;
  final minutes = totalMinutes % 60;
  if (hours == 0) return '${minutes}m';
  if (minutes == 0) return '${hours}h';
  return '${hours}h ${minutes}m';
}

String _shortDate(String value) {
  final date = DateTime.tryParse(value);
  return date == null ? value : DateFormat('MM-dd').format(date);
}

String _titleCase(String value) {
  return value
      .split(' ')
      .where((part) => part.isNotEmpty)
      .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
      .join(' ');
}
