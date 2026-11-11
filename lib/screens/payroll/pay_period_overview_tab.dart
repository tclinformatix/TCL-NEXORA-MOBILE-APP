import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/payroll/pay_period_models.dart';
import '../../providers/payrollProviders/pay_period_details_provider.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../widgets/cards/info_card.dart';
import '../../widgets/cards/sections.dart';
import '../../widgets/charts/app_charts.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/kpi_grid.dart';
import '../attendance/widgets/analytics_kpi_tile.dart';
import 'utils/pay_period_utils.dart';

/// The period at a glance. From the top: the period itself, the **six KPI
/// tiles** (the web's band above its tabs), net pay by run status, what needs
/// attention, net pay by location and department, earnings, the deductions in
/// the order payroll applies them, and what loans and advances are due to
/// recover this period.
class PayPeriodOverviewTab extends StatelessWidget {
  /// Pull-to-refresh.
  final Future<void> Function() onRefresh;

  const PayPeriodOverviewTab({super.key, required this.onRefresh});

  @override
  Widget build(BuildContext context) {
    final dashboard = context.watch<PayPeriodDetailsProvider>().dashboard;
    if (dashboard == null) return const SizedBox.shrink();

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        children: [
          _PeriodCard(period: dashboard.period),
          const SizedBox(height: 16),
          _KpiBand(kpis: dashboard.kpis),
          const SizedBox(height: 16),

          SectionCard(
            title: 'Net Pay by Run Status',
            icon: Icons.pie_chart_outline_rounded,
            child: _RunStatusDonut(dashboard: dashboard),
          ),
          const SizedBox(height: 16),

          SectionCard(
            title: 'Needs Attention',
            icon: Icons.notification_important_outlined,
            titleColor: AppTheme.dangerColor,
            child: _NeedsAttention(dashboard: dashboard),
          ),
          const SizedBox(height: 16),

          SectionCard(
            title: 'Net Pay by Location',
            icon: Icons.place_outlined,
            child: _RankedBars(
              rows: dashboard.byLocation,
              color: AppTheme.primaryColor,
            ),
          ),
          const SizedBox(height: 16),

          SectionCard(
            title: 'Net Pay by Department',
            icon: Icons.apartment_rounded,
            child: _RankedBars(
              rows: dashboard.byDepartment,
              color: Colors.blue,
            ),
          ),
          const SizedBox(height: 16),

          SectionCard(
            title: 'Earnings',
            icon: Icons.account_balance_wallet_outlined,
            titleColor: Colors.green,
            child: _AmountList(
              rows: [for (final e in dashboard.earnings) (e.label, e.value)],
              emptyText: 'No earnings recorded.',
            ),
          ),
          const SizedBox(height: 16),

          SectionCard(
            title: 'Deductions',
            icon: Icons.remove_circle_outline_rounded,
            titleColor: AppTheme.dangerColor,
            child: _AmountList(
              caption: 'In the order payroll applies them',
              rows: [for (final d in dashboard.deductions) (d.label, d.total)],
              emptyText: 'No deductions recorded.',
            ),
          ),
          const SizedBox(height: 16),

          _RecoveryTiles(recovery: dashboard.recovery),
        ],
      ),
    );
  }
}

// ── The period ───────────────────────────────────────────────────────────────

class _PeriodCard extends StatelessWidget {
  final PayPeriodDashboardPeriod period;

  const _PeriodCard({required this.period});

  @override
  Widget build(BuildContext context) {
    final labelStyle = Theme.of(context).textTheme.labelLarge;

    return InfoCardDetailed(
      icon: Icons.event_note_outlined,
      color: AppTheme.primaryColor,
      title: period.name,
      subtitle: 'Pay Period',
      rows: [
        InfoRow(
          icon: Icons.verified_outlined,
          iconColor: AppTheme.primaryColor,
          label: 'Status',
          valueWidget: Align(
            alignment: Alignment.centerRight,
            child: SolidColorChip(
              label: period.statusLabel,
              color: payPeriodStatusColor(period.status),
              labelStyle: labelStyle?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
        InfoRow(
          icon: Icons.date_range_outlined,
          iconColor: AppTheme.primaryColor,
          label: 'Period',
          value: payPeriodRange(period.startDate, period.endDate),
        ),
        InfoRow(
          icon: Icons.payments_outlined,
          iconColor: AppTheme.primaryColor,
          label: 'Payment Date',
          value: payPeriodDate(period.paymentDate),
        ),
        if (period.companyName.isNotEmpty)
          InfoRow(
            icon: Icons.apartment_rounded,
            iconColor: AppTheme.primaryColor,
            label: 'Company',
            value: period.companyName,
          ),
        if (period.payrollProcessedDate != null)
          InfoRow(
            icon: Icons.calculate_outlined,
            iconColor: AppTheme.primaryColor,
            label: 'Processed',
            value: payPeriodDate(period.payrollProcessedDate),
          ),
        if (period.payrollFinalizedDate != null)
          InfoRow(
            icon: Icons.task_alt_rounded,
            iconColor: AppTheme.primaryColor,
            label: 'Finalized',
            value: payPeriodDate(period.payrollFinalizedDate),
          ),
      ],
    );
  }
}

// ── KPI band ─────────────────────────────────────────────────────────────────

/// Employees, gross pay, deductions, net pay, how much has been disbursed and
/// the arrears raised — in two columns.
class _KpiBand extends StatelessWidget {
  final PayPeriodKpis kpis;

  const _KpiBand({required this.kpis});

  @override
  Widget build(BuildContext context) {
    final tiles = <Widget>[
      AnalyticsKpiTile(
        icon: Icons.groups_outlined,
        label: 'Employees',
        value: '${kpis.employeeCount}',
        detail: '${kpis.runCount} payroll run${kpis.runCount == 1 ? '' : 's'}',
        color: AppTheme.primaryColor,
        showBorder: true,
      ),
      AnalyticsKpiTile(
        icon: Icons.account_balance_wallet_outlined,
        label: 'Gross Pay',
        value: payPeriodMoney(kpis.grossPay),
        color: Colors.blue,
        showBorder: true,
      ),
      AnalyticsKpiTile(
        icon: Icons.remove_circle_outline_rounded,
        label: 'Deductions',
        value: payPeriodMoney(kpis.totalDeductions),
        color: AppTheme.dangerColor,
        showBorder: true,
      ),
      AnalyticsKpiTile(
        icon: Icons.paid_outlined,
        label: 'Net Pay',
        value: payPeriodMoney(kpis.netPay),
        color: Colors.green,
        showBorder: true,
      ),
      AnalyticsKpiTile(
        icon: Icons.check_circle_outline_rounded,
        label: 'Disbursed',
        value: payPeriodPercent(kpis.disbursementRate),
        detail: '${kpis.paidCount} of ${kpis.employeeCount}',
        color: Colors.teal,
        showBorder: true,
      ),
      AnalyticsKpiTile(
        icon: Icons.schedule_rounded,
        label: 'Arrears Raised',
        value: payPeriodMoney(kpis.outstandingRaised),
        detail: '${payPeriodMoney(kpis.outstandingRecovered)} recovered',
        color: Colors.orange,
        showBorder: true,
      ),
    ];

    return KpiGrid(baseRatio: 1.3, tiles: tiles);
  }
}

// ── Charts ───────────────────────────────────────────────────────────────────

class _RunStatusDonut extends StatelessWidget {
  final PayPeriodDashboard dashboard;

  const _RunStatusDonut({required this.dashboard});

  @override
  Widget build(BuildContext context) {
    final buckets = dashboard.netPayByRunStatus;
    final total = buckets.values.fold<double>(0, (sum, b) => sum + b.value);

    return AppDonutChart(
      data: [
        for (final entry in buckets.entries)
          ChartDataPoint(
            name: payPeriodRunStatusLabel(entry.key),
            value: entry.value.value,
            color: payPeriodVariantColor(entry.value.variant),
          ),
      ],
      fallbackColor: Colors.grey,
      centerLabel: 'Net Pay',
      centerValue: NumberFormat.compact().format(total),
      valueFormatter: (v) => payPeriodMoney(v),
      emptyLabel: 'No payroll runs in this period yet.',
    );
  }
}

class _RankedBars extends StatelessWidget {
  final List<PayPeriodBreakdownRow> rows;
  final Color color;

  const _RankedBars({required this.rows, required this.color});

  @override
  Widget build(BuildContext context) {
    return AppBarChart(
      data: [
        for (final row in rows)
          ChartDataPoint(name: row.label, value: row.value),
      ],
      fallbackColor: color,
      swapAxes: true,
      dataOrder: ChartDataOrder.highestFirst,
      itemLimit: 10,
      valueFormatter: (v) => NumberFormat.compact().format(v),
      tooltipData: {
        for (final row in rows)
          row.label: {
            'Employees': row.count,
            'Gross': payPeriodMoney(row.gross),
          },
      },
      emptyLabel: 'No records to rank.',
    );
  }
}

// ── Needs attention ──────────────────────────────────────────────────────────

class _NeedsAttention extends StatelessWidget {
  final PayPeriodDashboard dashboard;

  const _NeedsAttention({required this.dashboard});

  @override
  Widget build(BuildContext context) {
    final kpis = dashboard.kpis;
    final alerts = dashboard.alerts;
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _CountChip(
              label: 'Awaiting Disbursement',
              count: kpis.unpaidCount,
              color: kpis.unpaidCount > 0 ? Colors.orange : Colors.blueGrey,
              icon: Icons.hourglass_empty_rounded,
            ),
            _CountChip(
              label: 'Disbursed',
              count: kpis.paidCount,
              color: Colors.green,
              icon: Icons.check_circle_outline_rounded,
            ),
            _CountChip(
              label: 'Payroll Runs',
              count: kpis.runCount,
              color: AppTheme.primaryColor,
              icon: Icons.description_outlined,
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text('OPEN ITEMS', style: theme.textTheme.labelMedium),
        const SizedBox(height: 8),
        if (alerts.isEmpty)
          Text(
            'Nothing needs attention in this period.',
            style: theme.textTheme.bodySmall,
          )
        else
          for (int i = 0; i < alerts.length; i++) ...[
            _AlertRow(alert: alerts[i]),
            if (i < alerts.length - 1)
              Divider(height: 14, color: theme.dividerColor.withAlpha(120)),
          ],
      ],
    );
  }
}

class _CountChip extends StatelessWidget {
  final String label;
  final int count;
  final Color color;
  final IconData icon;

  const _CountChip({
    required this.label,
    required this.count,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: ShapeDecoration(
        color: color.withAlpha(30),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: color.withAlpha(80)),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          Icon(icon, size: 16, color: color),
          Flexible(
            child: Text(
              label,
              style: theme.textTheme.labelLarge,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Text(
            '$count',
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _AlertRow extends StatelessWidget {
  final PayPeriodAlert alert;

  const _AlertRow({required this.alert});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = alert.isUrgent
        ? AppTheme.dangerColor
        : payPeriodVariantColor(alert.level);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Expanded(child: Text(alert.message, style: theme.textTheme.bodySmall)),
        GenericChip(
          label: alert.isUrgent ? 'Action needed' : 'Review',
          color: color,
          fontSize: theme.textTheme.labelLarge?.fontSize,
        ),
      ],
    );
  }
}

// ── Earnings / deductions ────────────────────────────────────────────────────

/// `label … amount` rows. Records are `(label, amount)`.
class _AmountList extends StatelessWidget {
  final List<(String, double)> rows;
  final String emptyText;
  final String? caption;

  const _AmountList({
    required this.rows,
    required this.emptyText,
    this.caption,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (rows.isEmpty) {
      return Text(emptyText, style: theme.textTheme.bodySmall);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (caption != null) ...[
          Text(caption!, style: theme.textTheme.labelLarge),
          const SizedBox(height: 8),
        ],
        for (int i = 0; i < rows.length; i++) ...[
          Row(
            children: [
              Expanded(
                child: Text(rows[i].$1, style: theme.textTheme.bodySmall),
              ),
              const SizedBox(width: 12),
              Text(
                payPeriodMoney(rows[i].$2),
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          if (i < rows.length - 1)
            Divider(height: 14, color: theme.dividerColor.withAlpha(120)),
        ],
      ],
    );
  }
}

// ── Recovery ─────────────────────────────────────────────────────────────────

class _RecoveryTiles extends StatelessWidget {
  final PayPeriodRecovery recovery;

  const _RecoveryTiles({required this.recovery});

  @override
  Widget build(BuildContext context) {
    return KpiGrid(
      tiles: [
        AnalyticsKpiTile(
          icon: Icons.request_quote_outlined,
          label: 'Loan Recovery Due This Period',
          value: payPeriodMoney(recovery.loanDue),
          detail: '${recovery.loanCount} loan(s)',
          color: Colors.orange,
          showBorder: true,
          onTap: () => AppRoutes.navigatorKey.currentState?.pushNamed(
            AppRoutes.loanReports,
          ),
        ),
        AnalyticsKpiTile(
          icon: Icons.account_balance_wallet_outlined,
          label: 'Advance Recovery Due This Period',
          value: payPeriodMoney(recovery.advanceDue),
          detail: '${recovery.advanceCount} advance(s)',
          color: Colors.orange,
          showBorder: true,
          onTap: () => AppRoutes.navigatorKey.currentState?.pushNamed(
            AppRoutes.salaryAdvanceReports,
          ),
        ),
      ],
    );
  }
}
