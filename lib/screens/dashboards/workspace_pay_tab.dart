import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/dashboards/workspace_models.dart';
import '../../providers/dashboardProviders/workspace_provider.dart';
import '../../theme/app_theme.dart';
import '../../widgets/charts/app_charts.dart';
import '../../widgets/charts/app_ring_gauge.dart';
import '../../widgets/general/chips.dart';
import 'modals/workspace_modals.dart';
import 'utils/workspace_deep_links.dart';
import 'utils/workspace_format.dart';
import 'utils/workspace_widgets.dart';
import '../../utils/date_formats.dart';
import '../../theme/app_status_colors.dart';

/// "−1,200.00", or a plain "0.00" when nothing came off — never "−0.00".
String _minus(num value) =>
    value > 0 ? '−${formatMoney(value)}' : formatMoney(0);

/// "My pay": what the picked period is on course to be worth, or what it paid,
/// and everything that comes off it.
class WorkspacePayTab extends StatefulWidget {
  const WorkspacePayTab({super.key});

  @override
  State<WorkspacePayTab> createState() => _WorkspacePayTabState();
}

class _WorkspacePayTabState extends State<WorkspacePayTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = context.read<WorkspaceProvider>();
      if (!provider.pay.isStarted) provider.loadPay();
      // So a decided period can offer its own payslip.
      if (!provider.payslips.isStarted) provider.loadPayslips();
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final provider = context.watch<WorkspaceProvider>();
    final periods = provider.payPeriods;

    return WorkspaceTabView(
      storageKey: 'workspace_pay',
      onRefresh: () =>
          Future.wait([provider.loadPay(), provider.loadPayslips()]),
      pinnedHeight: MediaQuery.textScalerOf(context).scale(38) + 38,
      pinned: periods.isEmpty
          ? null
          : _PeriodStrip(
              periods: periods,
              selectedId: provider.selectedPayPeriodId,
              onSelect: provider.selectPayPeriod,
            ),
      slivers: [
        SliverToBoxAdapter(
          child: SliceView<WorkspacePayForecast>(
            slice: provider.pay,
            onRetry: provider.loadPay,
            skeletonHeight: 320,
            builder: (context, pay) => _PayContent(
              key: ValueKey(pay.payPeriodId),
              pay: pay,
              lastPay: provider.summary.data?.lastPay,
            ),
          ),
        ),
      ],
    );
  }
}

/// The pay periods, oldest on the left. Each says where its payroll is and, once
/// decided, what it paid.
class _PeriodStrip extends StatefulWidget {
  final List<WorkspacePayPeriodChip> periods;
  final int? selectedId;
  final ValueChanged<int> onSelect;

  const _PeriodStrip({
    required this.periods,
    required this.selectedId,
    required this.onSelect,
  });

  @override
  State<_PeriodStrip> createState() => _PeriodStripState();
}

class _PeriodStripState extends State<_PeriodStrip> {
  final _selectedKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _reveal();
  }

  @override
  void didUpdateWidget(_PeriodStrip old) {
    super.didUpdateWidget(old);
    if (old.selectedId != widget.selectedId) _reveal();
  }

  /// Keeps the picked period in view, without moving the page.
  void _reveal() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _selectedKey.currentContext;
      if (!mounted || target == null) return;
      final box = target.findRenderObject();
      if (box == null) return;
      Scrollable.of(target).position.ensureVisible(
        box,
        alignment: 0.5,
        duration: const Duration(milliseconds: 500),
        curve: kWorkspaceCurve,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // The server sends newest first.
    final ordered = widget.periods.reversed.toList();
    // Centred while it fits; scrolls from the newest once it does not.
    return Center(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        reverse: true,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            for (final period in ordered)
              Builder(
                key: period.id == widget.selectedId ? _selectedKey : null,
                builder: (context) {
                  final style = payStateStyle(period.state);
                  final selected = period.id == widget.selectedId;
                  final radius = BorderRadius.circular(14);
                  return InkWell(
                    borderRadius: radius,
                    onTap: () => widget.onSelect(period.id),
                    child: AnimatedContainer(
                      duration: kWorkspaceMotion,
                      curve: kWorkspaceCurve,
                      constraints: const BoxConstraints(minWidth: 96),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: ShapeDecoration(
                        color: context.statusColors
                            .readable(style.color)
                            .withAlpha(selected ? 45 : 0),
                        shape: RoundedSuperellipseBorder(
                          borderRadius: radius,
                          side: BorderSide(
                            color: selected
                                ? context.statusColors.readable(style.color)
                                : theme.dividerColor,
                            width: selected ? 1.5 : 1,
                          ),
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            spacing: 4,
                            children: [
                              Icon(
                                style.icon,
                                size: 13,
                                color: context.statusColors.readable(
                                  style.color,
                                ),
                              ),
                              Text(
                                period.from == null
                                    ? period.name
                                    : dateFormat(
                                        "MMM ''yy",
                                      ).format(period.from!),
                                style: theme.textTheme.labelLarge,
                              ),
                              if (period.isCurrent)
                                const Icon(
                                  Icons.circle,
                                  size: 7,
                                  color: AppTheme.primaryColor,
                                  semanticLabel: 'Current period',
                                ),
                            ],
                          ),
                          Text(
                            period.net == null
                                ? style.label
                                : formatCompact(period.net!),
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontWeight: period.net == null
                                  ? FontWeight.w500
                                  : FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _PayContent extends StatelessWidget {
  final WorkspacePayForecast pay;
  final WorkspaceLastPay? lastPay;

  const _PayContent({super.key, required this.pay, required this.lastPay});

  @override
  Widget build(BuildContext context) {
    if (!pay.hasForecast) return _NothingToForecast(pay: pay);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EnterFade(child: _PayHero(pay: pay)),
        if (pay.notes.isNotEmpty && pay.isProjected)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Column(
              spacing: 6,
              children: [
                for (final note in pay.notes)
                  NoticeBanner(
                    icon: Icons.info_outline_rounded,
                    color: context.statusColors.text(StatusTone.info),
                    message: note.message,
                  ),
              ],
            ),
          ),
        EnterFade(
          order: 1,
          child: _PayTiles(pay: pay, lastPay: lastPay),
        ),
        EnterFade(order: 2, child: _GrossBreakdown(pay: pay)),
        WorkspaceCardRow(
          children: [
            EnterFade(order: 3, child: _AttendanceDeductions(pay: pay)),
            EnterFade(order: 4, child: _Recoveries(pay: pay)),
          ],
        ),
        if (pay.disclaimer != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: NoticeBanner(
              icon: Icons.info_outline_rounded,
              color: context.statusColors.text(StatusTone.neutral),
              message: pay.disclaimer!,
            ),
          ),
      ],
    );
  }
}

class _EarlyPayoutButton extends StatelessWidget {
  final String link;

  const _EarlyPayoutButton({required this.link});

  @override
  Widget build(BuildContext context) {
    return ElevatedButton.icon(
      style: ElevatedButton.styleFrom(
        backgroundColor: context.statusColors.solid(StatusTone.warning),
        foregroundColor: Colors.white,
      ),
      onPressed: () => openWorkspaceLink(link),
      icon: const Icon(Icons.send_to_mobile_rounded, size: 18),
      label: const Text('Get it early'),
    );
  }
}

/// Nothing left to forecast: an approved salary waiting for payday, or why not.
class _NothingToForecast extends StatelessWidget {
  final WorkspacePayForecast pay;

  const _NothingToForecast({required this.pay});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (pay.scenario != 'EARLY_PAYOUT') {
      return WorkspaceCard(
        child: EmptyNote(
          icon: pay.scenario == 'BLOCKED'
              ? Icons.lock_rounded
              : Icons.info_outline_rounded,
          message: pay.reason ?? 'There is nothing to forecast yet.',
        ),
      );
    }
    return WorkspaceCard(
      icon: Icons.verified_rounded,
      iconColor: context.statusColors.text(StatusTone.warning),
      title: 'Your ${pay.payPeriodName} salary is approved',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          Text(
            'It is calculated and waiting for payday. You can request it as an '
            'early payout.',
            style: theme.textTheme.labelLarge,
          ),
          if (pay.net != null)
            Text(
              formatMoney(pay.net!),
              style: theme.textTheme.headlineLarge?.copyWith(
                fontWeight: FontWeight.w800,
                color: context.statusColors.text(StatusTone.warning),
              ),
            ),
          if (pay.earlyPayoutLink != null)
            _EarlyPayoutButton(link: pay.earlyPayoutLink!),
        ],
      ),
    );
  }
}

/// The one figure of the period: a stamped payslip once decided, a dial of the
/// projection while the period is being worked.
class _PayHero extends StatelessWidget {
  final WorkspacePayForecast pay;

  const _PayHero({required this.pay});

  @override
  Widget build(BuildContext context) {
    return pay.isActual ? _statement(context) : _projection(context);
  }

  Widget _projection(BuildContext context) {
    final theme = Theme.of(context);
    final net = pay.isProjected ? pay.net! : pay.projectedBeforeTax;
    final gross = pay.isProjected ? pay.grossPay : pay.gross;
    const excluded = {
      'tax': 'tax',
      'statutory_deductions': 'statutory deductions',
      'allowances': 'allowances',
      'bonuses': 'bonuses',
    };
    final excludes = pay.excludes.map((key) => excluded[key] ?? key).join(', ');

    return WorkspaceCard(
      child: Column(
        spacing: 10,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  pay.payPeriodName,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const GenericChip(
                label: 'Forecast',
                color: AppTheme.primaryColor,
              ),
            ],
          ),
          AppRingGauge(
            size: 196,
            strokeWidth: 14,
            color: context.statusColors.text(StatusTone.success),
            fraction: gross <= 0 ? null : net / gross,
            child: Column(
              children: [
                Text(
                  pay.isProjected ? 'Projected net pay' : 'Estimated pay',
                  style: theme.textTheme.labelLarge,
                ),
                Text(
                  formatMoney(net),
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  'of ${formatMoney(gross)} gross',
                  style: theme.textTheme.labelMedium,
                ),
              ],
            ),
          ),
          Text(
            excludes.isEmpty
                ? 'Estimate · after tax and deductions'
                : 'Estimate · before $excludes',
            textAlign: TextAlign.center,
            style: theme.textTheme.labelMedium,
          ),
        ],
      ),
    );
  }

  Widget _statement(BuildContext context) {
    final theme = Theme.of(context);
    final statement = pay.statement ?? const WorkspacePayStatement();
    final style = payStateStyle(statement.state);
    final net = pay.net ?? 0;
    final partial = statement.state != 'PAID' && statement.paid > 0 && net > 0;
    final date = statement.paymentDate == null
        ? null
        : formatDay(statement.paymentDate);
    final stampDate = switch (statement.state) {
      'PAID' => date,
      'APPROVED' => date == null ? null : 'payday $date',
      _ => null,
    };

    final lines = <(String, double, bool)>[
      ('Gross pay', pay.grossPay, false),
      ('Attendance', pay.attendanceDeductionTotal, true),
      ('Deductions', pay.regularDeductionTotal, true),
      ('Tax', pay.taxPaid, true),
      ('Loans & advances', pay.recoveryTotal, true),
      ('Arrears', pay.arrearsTotal, true),
    ].where((line) => !line.$3 || line.$2 > 0);

    final provider = context.read<WorkspaceProvider>();
    final periodId = pay.payPeriodId;

    return WorkspaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${pay.payPeriodName} · ${switch (statement.state) {
                        'PAID' => 'net pay received',
                        'ON_HOLD' => 'net pay, held',
                        _ => 'net pay, approved',
                      }}',
                      style: theme.textTheme.labelLarge,
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        formatMoney(net),
                        style: theme.textTheme.headlineLarge?.copyWith(
                          fontSize: 32,
                          fontWeight: FontWeight.w800,
                          color: context.statusColors.readable(style.color),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // The stamp: read before any number is.
              Transform.rotate(
                angle: -0.17,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: context.statusColors.readable(style.color),
                      width: 2,
                    ),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    children: [
                      Text(
                        style.label.toUpperCase(),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: context.statusColors.readable(style.color),
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.4,
                        ),
                      ),
                      if (stampDate != null)
                        Text(
                          stampDate,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: context.statusColors.readable(style.color),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (partial) ...[
            LinearProgressIndicator(
              value: (statement.paid / net).clamp(0, 1).toDouble(),
              minHeight: 6,
              borderRadius: BorderRadius.circular(3),
              color: context.statusColors.readable(style.color),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Paid so far ${formatMoney(statement.paid)}',
                  style: theme.textTheme.labelMedium,
                ),
                Text(
                  '${formatMoney(statement.outstanding)} to come',
                  style: theme.textTheme.labelMedium,
                ),
              ],
            ),
          ],
          if (statement.state == 'APPROVED' && statement.outstanding <= 0)
            Text(
              'Nothing is left to pay on this salary.',
              style: theme.textTheme.labelLarge,
            ),
          if (statement.state == 'ON_HOLD')
            Text(
              'Held by HR until it is released.',
              style: theme.textTheme.labelLarge,
            ),
          const Divider(height: 1),
          for (final (label, value, off) in lines)
            _AmountLine(
              label: label,
              value: off ? _minus(value) : formatMoney(value),
              color: off ? AppTheme.dangerColor : null,
            ),
          const Divider(height: 1),
          _AmountLine(label: 'Net pay', value: formatMoney(net), bold: true),
          if (statement.payrollRunName != null)
            Text(statement.payrollRunName!, style: theme.textTheme.labelMedium),
          ListenableBuilder(
            listenable: Listenable.merge([provider, provider.payslips]),
            builder: (context, _) {
              final hasSlip =
                  provider.payslips.data?.any(
                    (row) => row.payPeriodId == periodId,
                  ) ??
                  false;
              if (!hasSlip && pay.earlyPayoutLink == null) {
                return const SizedBox.shrink();
              }
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.end,
                children: [
                  if (hasSlip)
                    OutlinedButton.icon(
                      onPressed: provider.isDownloading
                          ? null
                          : () => provider.downloadPayslip(periodId!),
                      icon: const Icon(Icons.download_rounded, size: 18),
                      label: const Text('Payslip'),
                    ),
                  if (pay.earlyPayoutLink != null)
                    _EarlyPayoutButton(link: pay.earlyPayoutLink!),
                ],
              );
            },
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => showPayslipsSheet(context),
              child: const Text('All payslips'),
            ),
          ),
        ],
      ),
    );
  }
}

class _AmountLine extends StatelessWidget {
  final String label;
  final String value;
  final Color? color;
  final bool bold;

  const _AmountLine({
    required this.label,
    required this.value,
    this.color,
    this.bold = false,
  });

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall?.copyWith(
      fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      spacing: 12,
      children: [
        Flexible(child: Text(label, style: style)),
        Text(value, style: style?.copyWith(color: color)),
      ],
    );
  }
}

class _PayTiles extends StatelessWidget {
  final WorkspacePayForecast pay;
  final WorkspaceLastPay? lastPay;

  const _PayTiles({required this.pay, required this.lastPay});

  @override
  Widget build(BuildContext context) {
    final recoveries = pay.loans.length + pay.advances.length;
    final days = pay.workingDays;
    final last = lastPay;
    return WorkspaceCard(
      padding: const EdgeInsets.all(10),
      child: StatTileGrid(
        tiles: [
          if (pay.isProjected) ...[
            StatTile(
              icon: Icons.list_alt_rounded,
              color: context.statusColors.readable(
                AppStatusColors.hue(AccentHue.lightBlue),
              ),
              label: 'Deductions',
              value: _minus(pay.regularDeductionTotal),
              detail: pay.messEstimated
                  ? 'mess fooding estimated'
                  : plural(pay.regularDeductionCount, 'item'),
            ),
            StatTile(
              icon: Icons.account_balance_rounded,
              color: context.statusColors.text(StatusTone.neutral),
              label: 'Tax',
              value: pay.taxUnavailable ? '—' : _minus(pay.taxPaid),
              detail: pay.taxUnavailable
                  ? 'could not be calculated'
                  : pay.isActual
                  ? 'deducted'
                  : 'this period',
            ),
          ] else
            StatTile(
              icon: Icons.payments_rounded,
              color: AppTheme.primaryColor,
              label: 'Daily wage',
              value: formatMoney(pay.dailyWage),
              detail: 'what a day is worth',
            ),
          StatTile(
            icon: Icons.watch_later_rounded,
            color: context.statusColors.text(StatusTone.warning),
            label: 'Attendance',
            value: _minus(pay.attendanceDeductionTotal),
            detail:
                '${plural(pay.attendanceDeductions.length, 'rule')} applied',
          ),
          StatTile(
            icon: Icons.south_west_rounded,
            color: AppTheme.dangerColor,
            label: 'Recoveries',
            value: _minus(pay.recoveryTotal),
            detail: plural(recoveries, 'item'),
          ),
          if (pay.isActual)
            StatTile(
              icon: Icons.event_available_rounded,
              color: context.statusColors.text(StatusTone.success),
              label: 'Days paid',
              value: days == null
                  ? '—'
                  : '${formatCount((days - pay.unpaidDays).clamp(0, days))}'
                        '/$days',
              detail: pay.absentDays > 0
                  ? '${pay.absentDays} absent'
                  : 'working days',
            )
          else
            StatTile(
              icon: Icons.check_circle_rounded,
              color: context.statusColors.text(StatusTone.success),
              label: 'Last paid',
              value: last != null && last.hasRecord
                  ? formatMoney(last.netSalary)
                  : '—',
              detail: last != null && last.hasRecord
                  ? '${last.payPeriod ?? 'Paid'} · '
                        '${formatShortDay(last.paymentDate)}'
                  : 'nothing paid yet',
            ),
        ],
      ),
    );
  }
}

class _GrossBreakdown extends StatelessWidget {
  final WorkspacePayForecast pay;

  const _GrossBreakdown({required this.pay});

  @override
  Widget build(BuildContext context) {
    ChartDataPoint part(String name, double value, Color color) =>
        ChartDataPoint(name: name, value: value < 0 ? 0 : value, color: color);

    return WorkspaceCard(
      icon: Icons.pie_chart_rounded,
      iconColor: context.statusColors.text(StatusTone.success),
      title: pay.isActual
          ? 'Where the gross pay went'
          : 'Where the gross pay goes',
      child: AppStackedBarChart(
        fallbackColor: context.statusColors.text(StatusTone.neutral),
        showLegend: true,
        showLegendPercentages: true,
        valueFormatter: formatMoney,
        emptyLabel: 'Nothing to break down yet.',
        data: [
          part(
            pay.isProjected ? 'Net pay' : 'Estimated pay',
            pay.isProjected ? pay.net! : pay.projectedBeforeTax,
            context.statusColors.text(StatusTone.success),
          ),
          part(
            'Attendance',
            pay.attendanceDeductionTotal,
            context.statusColors.text(StatusTone.warning),
          ),
          if (pay.isProjected) ...[
            part(
              'Deductions',
              pay.regularDeductionTotal,
              context.statusColors.readable(
                AppStatusColors.hue(AccentHue.lightBlue),
              ),
            ),
            part(
              'Tax',
              pay.taxPaid,
              context.statusColors.text(StatusTone.neutral),
            ),
          ],
          part('Loans', pay.loanTotal, AppTheme.dangerColor),
          part(
            'Advances',
            pay.advanceTotal,
            context.statusColors.readableGraphic(
              AppStatusColors.hue(AccentHue.deepPurple),
            ),
          ),
          if (pay.isProjected)
            part(
              'Arrears',
              pay.arrearsTotal,
              context.statusColors.readableGraphic(
                AppStatusColors.hue(AccentHue.purple),
              ),
            ),
        ],
      ),
    );
  }
}

/// Each deduction with the rule's own explanation and arithmetic, which is the
/// commonest reason anyone opens a payslip.
class _AttendanceDeductions extends StatelessWidget {
  final WorkspacePayForecast pay;

  const _AttendanceDeductions({required this.pay});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rows = pay.attendanceDeductions;
    return WorkspaceCard(
      icon: Icons.rule_rounded,
      iconColor: context.statusColors.text(StatusTone.warning),
      title: 'How your attendance priced out',
      subtitle: pay.isProjected && pay.dailyWage > 0
          ? '${formatMoney(pay.dailyWage)} a day'
          : null,
      child: rows.isEmpty
          ? const EmptyNote(
              icon: Icons.thumb_up_alt_rounded,
              message: 'No attendance deductions this period.',
            )
          : Column(
              children: [
                for (final row in rows)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 2,
                      children: [
                        _AmountLine(
                          label: row.description,
                          value: _minus(row.amount),
                          color: AppTheme.dangerColor,
                          bold: true,
                        ),
                        if (row.explanation != null)
                          Text(
                            row.explanation!,
                            style: theme.textTheme.labelLarge,
                          ),
                        if (row.formula != null)
                          Text(
                            row.formula!,
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontFamily: 'monospace',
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

class _Recoveries extends StatelessWidget {
  final WorkspacePayForecast pay;

  const _Recoveries({required this.pay});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rows = [...pay.loans, ...pay.advances];
    return WorkspaceCard(
      icon: Icons.south_west_rounded,
      iconColor: AppTheme.dangerColor,
      title: pay.isActual ? 'Recovered in this run' : 'Coming off this run',
      subtitle: pay.recoveryTotal > 0 ? formatMoney(pay.recoveryTotal) : null,
      child: rows.isEmpty
          ? EmptyNote(
              icon: Icons.task_alt_rounded,
              message: pay.isActual
                  ? 'Nothing was recovered from this run.'
                  : 'Nothing is being recovered from this run.',
            )
          : Column(
              children: [
                for (final row in rows)
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => openWorkspaceLink(row.deepLink),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        spacing: 10,
                        children: [
                          IconBadge(
                            icon: row.kind == 'loan'
                                ? Icons.account_balance_rounded
                                : Icons.payments_rounded,
                            color: row.kind == 'loan'
                                ? context.statusColors.text(StatusTone.warning)
                                : context.statusColors.readable(
                                    AppStatusColors.hue(AccentHue.cyan),
                                  ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  row.description,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  row.remainingBalance != null
                                      ? '${formatMoney(row.remainingBalance!)} '
                                            'outstanding'
                                      : row.kind == 'loan'
                                      ? 'Loan recovery'
                                      : 'Advance recovery',
                                  style: theme.textTheme.labelLarge,
                                ),
                              ],
                            ),
                          ),
                          Text(
                            _minus(row.amount),
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: AppTheme.dangerColor,
                            ),
                          ),
                          Icon(
                            Icons.chevron_right_rounded,
                            color: theme.disabledColor,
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
