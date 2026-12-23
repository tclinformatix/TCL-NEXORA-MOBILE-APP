import 'package:material_ui/material_ui.dart';

import '../../../models/dashboards/workspace_models.dart';
import '../../../providers/dashboardProviders/workspace_provider.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/general/chips.dart';
import 'workspace_actions.dart';
import 'workspace_format.dart';
import 'workspace_widgets.dart';
import '../../../utils/date_formats.dart';
import '../../../theme/app_status_colors.dart';

/// How one event reads: what it is, in which colour, and its one line of detail.
({String label, Color color, IconData icon, String detail}) describeEvent(
  WorkspaceEvent event,
) {
  String money(String key) {
    final value = event.number(key);
    return value == null ? '' : formatMoney(value);
  }

  String join(Iterable<String?> parts) =>
      parts.whereType<String>().where((p) => p.isNotEmpty).join(' · ');

  switch (event.type) {
    case 'attendance':
      final style = attendanceStyle(event.status ?? 'no_record');
      final checkIn = event.text('check_in_time');
      final checkOut = event.text('check_out_time');
      final worked = event.number('work_hours') ?? 0;
      final overtime = event.number('overtime_hours') ?? 0;
      return (
        label: style.label,
        color: style.color,
        icon: style.icon,
        detail: join([
          checkIn != null && checkOut != null
              ? '$checkIn – $checkOut'
              : checkIn,
          if (worked > 0) formatHours(worked),
          if (overtime > 0) '+${formatHours(overtime)} OT',
          if (event.flag('is_regularized')) 'regularized',
        ]),
      );
    case 'leave':
      // An unanswered request is not the same claim as a day off.
      final approved = event.status == 'Approved';
      return (
        label: approved ? 'Leave' : 'Leave (pending)',
        color: approved
            ? AppStatusColors.hue(AccentHue.teal)
            : AppStatusColors.base(StatusTone.warning),
        icon: Icons.luggage_rounded,
        detail: join([event.text('leave_type'), event.text('reason')]),
      );
    case 'holiday':
      return (
        label: 'Holiday',
        color: AppStatusColors.base(StatusTone.info),
        icon: Icons.celebration_rounded,
        detail: event.text('name') ?? '',
      );
    case 'salary_payment':
      return (
        label: 'Salary paid',
        color: AppStatusColors.base(StatusTone.success),
        icon: Icons.account_balance_wallet_rounded,
        detail: join([event.text('payment_period'), money('net_salary')]),
      );
    case 'bonus':
      return (
        label: 'Bonus',
        color: AppStatusColors.base(StatusTone.success),
        icon: Icons.card_giftcard_rounded,
        detail: join([event.text('bonus_type'), money('amount')]),
      );
    case 'overtime':
      return (
        label: 'Overtime',
        color: AppStatusColors.hue(AccentHue.deepOrange),
        icon: Icons.alarm_rounded,
        detail: join([
          event.text('overtime_type'),
          formatHours(event.number('hours_worked')),
          money('total_amount'),
        ]),
      );
    case 'loan_disbursement':
      return (
        label: 'Loan',
        color: AppTheme.primaryColor,
        icon: Icons.account_balance_rounded,
        detail: join([event.text('loan_type'), money('amount')]),
      );
    case 'loan_repayment':
      return (
        label: 'Loan repayment',
        color: AppTheme.dangerColor,
        icon: Icons.south_west_rounded,
        detail: join([event.text('loan_type'), money('amount_paid')]),
      );
    case 'salary_advance':
      return (
        label: 'Salary advance',
        color: AppStatusColors.hue(AccentHue.brown),
        icon: Icons.payments_rounded,
        detail: join([money('amount'), event.text('reason')]),
      );
    default:
      return (
        label: event.type.replaceAll('_', ' '),
        color: AppStatusColors.base(StatusTone.neutral),
        icon: Icons.circle,
        detail: '',
      );
  }
}

/// One month of the caller's own events. Swipe or use the arrows to change
/// month; the picked day (today to begin with) is listed under the grid with
/// what can be done about it.
class CalendarCard extends StatefulWidget {
  final WorkspaceProvider provider;

  const CalendarCard({super.key, required this.provider});

  @override
  State<CalendarCard> createState() => _CalendarCardState();
}

class _CalendarCardState extends State<CalendarCard> {
  /// Which way the last change went, so the grid slides that way.
  int _direction = 1;

  WorkspaceProvider get _provider => widget.provider;

  void _step(int months) {
    setState(() => _direction = months.sign);
    final month = _provider.month;
    _provider.showMonth(DateTime(month.year, month.month + months));
  }

  void _goToToday() {
    final today = _provider.now();
    final month = DateTime(today.year, today.month);
    if (month != _provider.month) {
      setState(() => _direction = month.isAfter(_provider.month) ? 1 : -1);
    }
    _provider.showMonth(month);
    _provider.selectDay(null);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([_provider, _provider.calendar]),
      builder: (context, _) {
        final slice = _provider.calendar;
        final month = _provider.month;
        final today = DateUtils.dateOnly(_provider.now());
        final isThisMonth =
            month.year == today.year && month.month == today.month;
        final selected = _provider.selectedDay ?? (isThisMonth ? today : null);
        final events = slice.data?.events ?? const {};

        return WorkspaceCard(
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      dateFormat('MMMM yyyy').format(month),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Previous month',
                    onPressed: () => _step(-1),
                    icon: const Icon(Icons.chevron_left_rounded),
                  ),
                  IconButton(
                    tooltip: 'Back to today',
                    onPressed: _goToToday,
                    icon: const Icon(Icons.today_rounded, size: 20),
                  ),
                  IconButton(
                    tooltip: 'Next month',
                    onPressed: () => _step(1),
                    icon: const Icon(Icons.chevron_right_rounded),
                  ),
                ],
              ),
              RefreshLine(
                visible:
                    slice.isRefreshing ||
                    (slice.data == null && slice.error == null),
              ),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragEnd: (details) {
                  final velocity = details.primaryVelocity ?? 0;
                  if (velocity.abs() > 100) _step(velocity < 0 ? 1 : -1);
                },
                child: AnimatedSize(
                  duration: kWorkspaceMotion,
                  curve: kWorkspaceCurve,
                  alignment: Alignment.topCenter,
                  child: AnimatedSwitcher(
                    duration: kWorkspaceMotion,
                    switchInCurve: kWorkspaceCurve,
                    switchOutCurve: kWorkspaceCurve,
                    transitionBuilder: (child, animation) => FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: Offset(
                            child.key == ValueKey(month)
                                ? 0.25 * _direction
                                : -0.25 * _direction,
                            0,
                          ),
                          end: Offset.zero,
                        ).animate(animation),
                        child: child,
                      ),
                    ),
                    child: _MonthGrid(
                      key: ValueKey(month),
                      month: month,
                      today: today,
                      selected: selected,
                      events: events,
                      onSelect: _provider.selectDay,
                    ),
                  ),
                ),
              ),
              if (slice.error != null)
                SectionError(
                  message: slice.error!,
                  onRetry: _provider.loadCalendar,
                ),
              AnimatedSize(
                duration: kWorkspaceMotion,
                curve: kWorkspaceCurve,
                alignment: Alignment.topCenter,
                child: selected == null
                    ? const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 4),
                        child: EmptyNote(
                          icon: Icons.touch_app_rounded,
                          message:
                              'Pick a day to see what happened on it, or to '
                              'act on it.',
                        ),
                      )
                    : _DayDetail(
                        day: selected,
                        today: today,
                        events: events[dayKey(selected)] ?? const [],
                        canApplyLeave: _provider.canApplyLeave,
                        canRegularize: _provider.canRegularize,
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _MonthGrid extends StatelessWidget {
  final DateTime month;
  final DateTime today;
  final DateTime? selected;
  final Map<String, List<WorkspaceEvent>> events;
  final ValueChanged<DateTime> onSelect;

  const _MonthGrid({
    super.key,
    required this.month,
    required this.today,
    required this.selected,
    required this.events,
    required this.onSelect,
  });

  static const _weekdays = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Monday first.
    final leading = month.weekday - 1;
    final days = DateUtils.getDaysInMonth(month.year, month.month);
    final cells = leading + days;
    // A cell grows with the reader's text size.
    final cellHeight = MediaQuery.textScalerOf(context).scale(30) + 14;

    return Column(
      children: [
        Row(
          children: [
            for (final name in _weekdays)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(
                    name,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
          ],
        ),
        for (var week = 0; week * 7 < cells; week++)
          Row(
            children: [
              for (var column = 0; column < 7; column++)
                Expanded(
                  child: SizedBox(
                    height: cellHeight,
                    child: _cell(
                      context,
                      week * 7 + column - leading + 1,
                      days,
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }

  Widget _cell(BuildContext context, int number, int days) {
    if (number < 1 || number > days) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final day = DateTime(month.year, month.month, number);
    final rows = events[dayKey(day)] ?? const <WorkspaceEvent>[];
    final isToday = day == today;
    final isSelected = day == selected;

    return Semantics(
      button: true,
      selected: isSelected,
      label: dateFormat('d MMMM').format(day),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => onSelect(day),
        child: AnimatedContainer(
          duration: kWorkspaceMotion,
          curve: kWorkspaceCurve,
          margin: const EdgeInsets.all(2),
          decoration: ShapeDecoration(
            // Today is filled and selection is outlined, so they read apart.
            color: isToday
                ? AppTheme.primaryColor
                : isSelected
                ? AppTheme.primaryColor.withAlpha(30)
                : Colors.transparent,
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(
                color: isSelected ? AppTheme.primaryColor : Colors.transparent,
                width: 1.5,
              ),
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 2,
            children: [
              FittedBox(
                child: Text(
                  '$number',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontSize: 13,
                    color: isToday ? Colors.white : null,
                    fontWeight: isToday || rows.isNotEmpty
                        ? FontWeight.w700
                        : FontWeight.w400,
                  ),
                ),
              ),
              SizedBox(
                height: 6,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 2,
                  children: [
                    // Three at most; the rest are a tap away.
                    for (final event in rows.take(3))
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: context.statusColors.readableGraphic(
                            describeEvent(event).color,
                          ),
                          shape: BoxShape.circle,
                          border: isToday
                              ? Border.all(color: Colors.white, width: 1)
                              : null,
                        ),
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
}

class _DayDetail extends StatelessWidget {
  final DateTime day;
  final DateTime today;
  final List<WorkspaceEvent> events;
  final bool canApplyLeave;
  final bool canRegularize;

  const _DayDetail({
    required this.day,
    required this.today,
    required this.events,
    required this.canApplyLeave,
    required this.canRegularize,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Regularization corrects a record, so only days that have happened.
    final regularize = canRegularize && !day.isAfter(today);

    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          const Divider(height: 1),
          Row(
            children: [
              Expanded(
                child: Text(
                  dateFormat('EEEE, d MMMM').format(day),
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (day == today)
                const GenericChip(label: 'Today', color: AppTheme.primaryColor),
            ],
          ),
          if (events.isEmpty)
            Text(
              'Nothing recorded on this day.',
              style: theme.textTheme.labelLarge,
            )
          else
            for (final event in events.map(describeEvent))
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 10,
                children: [
                  IconBadge(icon: event.icon, color: event.color, size: 30),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          event.label,
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (event.detail.isNotEmpty)
                          Text(event.detail, style: theme.textTheme.labelLarge),
                      ],
                    ),
                  ),
                ],
              ),
          if (canApplyLeave || regularize)
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                if (canApplyLeave)
                  OutlinedButton.icon(
                    onPressed: () => openLeaveRequestForm(context, date: day),
                    icon: const Icon(Icons.event_available_rounded, size: 18),
                    label: const Text('Apply leave'),
                  ),
                if (regularize)
                  OutlinedButton.icon(
                    onPressed: () => openRegularizationForm(context, date: day),
                    icon: const Icon(Icons.edit_calendar_rounded, size: 18),
                    label: const Text('Regularize'),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
