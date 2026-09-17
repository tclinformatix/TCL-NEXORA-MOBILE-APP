import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../models/salaryAdvance/salary_advance_management_models.dart';
import '../../../providers/salaryAdvanceProviders/salary_advance_management_provider.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/charts/app_charts.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../utils/salary_advance_utils.dart';

final NumberFormat _axisFormat = NumberFormat.decimalPattern();

String _axisValue(num v) => _axisFormat.format(v);

/// "Advance Overview" — `GET /salary-advances/dashboard/company-summary/`.
/// Mirrors the web frontend's Overview section (KPI tiles, status/trend/
/// department/purpose charts, a forward-recovery trend, and two
/// attention-needed lists), built from this app's shared chart wrappers
/// (`lib/widgets/charts/app_charts.dart`) rather than raw fl_chart.
///
/// The reference web screenshots' donut center ("Total Raised" / a
/// fundraising-style "94.9%") and the bar charts' "893.3K"-style abbreviated
/// value labels look like leftovers from a fundraising-dashboard template
/// that was never fully re-labeled for salary advances — this modal uses
/// this app's own `AppDonutChart` default center (label + total) and plain
/// comma-formatted numbers instead of replicating either.
class SalaryAdvanceOverviewModal extends StatefulWidget {
  final int companyId;

  const SalaryAdvanceOverviewModal({super.key, required this.companyId});

  @override
  State<SalaryAdvanceOverviewModal> createState() =>
      _SalaryAdvanceOverviewModalState();
}

class _SalaryAdvanceOverviewModalState
    extends State<SalaryAdvanceOverviewModal> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<SalaryAdvanceManagementProvider>().fetchOverview(
        companyId: widget.companyId,
        force: true,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<SalaryAdvanceManagementProvider>(
      builder: (context, provider, _) {
        return SafeArea(
          child: SizedBox(
            height: MediaQuery.sizeOf(context).height * 0.94,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: CustomScrollView(
                slivers: [
                  ModalHeaderSliverAppBar(
                    icon: Icons.insights_rounded,
                    title: 'Advance Overview',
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

  Widget _buildBody(
    BuildContext context,
    SalaryAdvanceManagementProvider provider,
  ) {
    if (provider.overviewStatus == DataUiStatus.initial ||
        provider.overviewStatus == DataUiStatus.loading) {
      return const SizedBox(
        height: 420,
        child: Center(child: CircularProgressIndicator()),
      );
    }

    final overview = provider.overview;
    if (provider.overviewStatus == DataUiStatus.error || overview == null) {
      return SizedBox(
        height: 300,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 12,
            children: [
              Text(
                provider.overviewError ?? 'Failed to load advance overview',
                textAlign: TextAlign.center,
              ),
              ElevatedButton(
                onPressed: () => provider.fetchOverview(
                  companyId: widget.companyId,
                  force: true,
                ),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    return _OverviewContent(overview: overview);
  }
}

class _OverviewContent extends StatelessWidget {
  final SalaryAdvanceOverviewResponse overview;

  const _OverviewContent({required this.overview});

  @override
  Widget build(BuildContext context) {
    final kpis = overview.kpis;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _KpiWrap(
          tiles: [
            _KpiTile(
              icon: Icons.account_balance_wallet_outlined,
              label: 'Total Outstanding',
              value: formatAmount(kpis.outstanding),
              detail:
                  '${kpis.openCount} advance(s) still being repaid by ${kpis.borrowerCount} employee(s)',
              color: AppTheme.primaryColor,
            ),
            _KpiTile(
              icon: Icons.upload_outlined,
              label: 'Disbursed',
              value: formatAmount(kpis.disbursed),
              detail: 'Lifetime',
              color: AppTheme.secondaryColor,
            ),
            _KpiTile(
              icon: Icons.download_outlined,
              label: 'Recovered',
              value: formatAmount(kpis.collected),
              detail: '${kpis.collectionRate.toStringAsFixed(1)}% collected',
              color: Colors.green,
            ),
            _KpiTile(
              icon: Icons.warning_amber_rounded,
              label: 'In Arrears',
              value: formatAmount(kpis.arrearsAmount),
              detail: '${kpis.arrearsCount} behind on repayment',
              color: AppTheme.dangerColor,
            ),
            _KpiTile(
              icon: Icons.event_outlined,
              label: 'Due Next Period',
              value: formatAmount(kpis.dueNextPeriod),
              detail: kpis.nextPeriodName,
              color: Colors.blue,
            ),
          ],
        ),
        const SizedBox(height: 16),

        _SectionCard(
          title: 'Advances by Status',
          icon: Icons.pie_chart_outline_rounded,
          child: _StatusDonut(byStatus: overview.byStatus),
        ),
        const SizedBox(height: 16),

        _SectionCard(
          title: 'Disbursed vs Recovered',
          icon: Icons.show_chart_rounded,
          child: _DisbursedVsRecoveredChart(trend: overview.trend),
        ),
        const SizedBox(height: 16),

        _SectionCard(
          title: 'Outstanding by Department',
          icon: Icons.groups_outlined,
          child: _LabelValueBarChart(
            data: overview.byDepartment,
            fallbackColor: AppTheme.primaryColor,
          ),
        ),
        const SizedBox(height: 16),

        _SectionCard(
          title: 'Borrowed by Purpose',
          icon: Icons.sell_outlined,
          child: _LabelValueBarChart(
            data: overview.byPurpose,
            fallbackColor: Colors.teal,
          ),
        ),
        const SizedBox(height: 16),

        _SectionCard(
          title: 'Committed Recovery Ahead',
          icon: Icons.event_available_outlined,
          child: _ForwardTrendChart(forward: overview.forward),
        ),
        const SizedBox(height: 16),

        _SectionCard(
          title: 'Needs Attention',
          icon: Icons.notification_important_outlined,
          child: _NeedsAttentionSection(kpis: kpis, arrears: overview.arrears),
        ),
        const SizedBox(height: 16),

        _SectionCard(
          title: 'Awaiting Approval',
          icon: Icons.hourglass_empty_rounded,
          child: _AwaitingApprovalSection(pending: overview.pending),
        ),
      ],
    );
  }
}

// ── KPI tiles ──────────────────────────────────────────────────────────────

class _KpiTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final String? detail;
  final Color color;

  const _KpiTile({
    required this.icon,
    required this.label,
    required this.value,
    this.detail,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        border: Border(left: BorderSide(color: color, width: 4)),
        borderRadius: BorderRadius.circular(12),
        color: Theme.of(context).brightness == Brightness.dark
            ? color.withAlpha(20)
            : color.withAlpha(12),
      ),
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.labelLarge,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                decoration: ShapeDecoration(
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  color: color.withAlpha(40),
                ),
                padding: const EdgeInsets.all(6),
                child: Icon(icon, size: 17, color: color),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          if (detail != null && detail!.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(
              detail!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelMedium,
            ),
          ],
        ],
      ),
    );
  }
}

class _KpiWrap extends StatelessWidget {
  final List<Widget> tiles;

  const _KpiWrap({required this.tiles});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 700 ? 3 : 2;
        const gap = 12.0;
        final itemWidth =
            (constraints.maxWidth - (columns - 1) * gap) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final tile in tiles) SizedBox(width: itemWidth, child: tile),
          ],
        );
      },
    );
  }
}

// ── Section shell ──────────────────────────────────────────────────────────

class _SectionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget child;

  const _SectionCard({
    required this.title,
    required this.icon,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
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
              Icon(icon, size: 19, color: AppTheme.primaryColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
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

// ── Charts ──────────────────────────────────────────────────────────────────

class _StatusDonut extends StatelessWidget {
  final List<SalaryAdvanceOverviewStatusSlice> byStatus;

  const _StatusDonut({required this.byStatus});

  @override
  Widget build(BuildContext context) {
    final points = byStatus
        .map(
          (s) => ChartDataPoint(
            name: s.label,
            value: double.tryParse(s.value) ?? 0,
            color: overviewVariantColor(s.variant),
          ),
        )
        .toList(growable: false);

    return AppDonutChart(
      data: points,
      fallbackColor: Colors.grey,
      valueFormatter: (v) => _axisValue(v),
    );
  }
}

class _DisbursedVsRecoveredChart extends StatelessWidget {
  final List<SalaryAdvanceOverviewTrendPoint> trend;

  const _DisbursedVsRecoveredChart({required this.trend});

  @override
  Widget build(BuildContext context) {
    if (trend.isEmpty) {
      return const SizedBox(
        height: 240,
        child: Center(child: Text('No trend data available')),
      );
    }
    return AppMultiTrendChart(
      categories: trend.map((t) => t.period).toList(growable: false),
      series: [
        ChartSeries(
          name: 'Disbursed',
          color: AppTheme.primaryColor,
          values: trend
              .map((t) => double.tryParse(t.disbursed) ?? 0)
              .toList(growable: false),
        ),
        ChartSeries(
          name: 'Recovered',
          color: Colors.green,
          values: trend
              .map((t) => double.tryParse(t.collected) ?? 0)
              .toList(growable: false),
        ),
      ],
      showArea: true,
      valueFormatter: (v) => _axisValue(v),
    );
  }
}

class _LabelValueBarChart extends StatelessWidget {
  final List<SalaryAdvanceOverviewLabelValue> data;
  final Color fallbackColor;

  const _LabelValueBarChart({required this.data, required this.fallbackColor});

  @override
  Widget build(BuildContext context) {
    return AppBarChart(
      data: [
        for (final d in data)
          ChartDataPoint(name: d.label, value: double.tryParse(d.value) ?? 0),
      ],
      fallbackColor: fallbackColor,
      swapAxes: true,
      dataOrder: ChartDataOrder.highestFirst,
      itemLimit: 8,
      valueFormatter: (v) => _axisValue(v),
    );
  }
}

class _ForwardTrendChart extends StatelessWidget {
  final List<SalaryAdvanceOverviewForwardPoint> forward;

  const _ForwardTrendChart({required this.forward});

  @override
  Widget build(BuildContext context) {
    return AppTrendChart(
      data: [
        for (final f in forward)
          ChartDataPoint(name: f.period, value: double.tryParse(f.amount) ?? 0),
      ],
      fallbackColor: Colors.blue,
      showArea: true,
      showDots: true,
      valueFormatter: (v) => _axisValue(v),
    );
  }
}

// ── Lists ────────────────────────────────────────────────────────────────────

class _NeedsAttentionSection extends StatelessWidget {
  final SalaryAdvanceOverviewKpis kpis;
  final List<SalaryAdvanceOverviewArrearsItem> arrears;

  const _NeedsAttentionSection({required this.kpis, required this.arrears});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _AttentionStat(
              label: 'In Arrears',
              count: kpis.arrearsCount,
              color: AppTheme.dangerColor,
              icon: Icons.warning_amber_rounded,
            ),
            _AttentionStat(
              label: 'Awaiting Approval',
              count: kpis.pendingCount,
              color: Colors.orange,
              icon: Icons.hourglass_empty_rounded,
            ),
            _AttentionStat(
              label: 'Being Repaid',
              count: kpis.openCount,
              color: Colors.blue,
              icon: Icons.autorenew_rounded,
            ),
          ],
        ),
        if (arrears.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(
            'FURTHEST BEHIND',
            style: Theme.of(context).textTheme.labelMedium,
          ),
          const SizedBox(height: 8),
          for (final item in arrears) _ArrearsRow(item: item),
        ],
      ],
    );
  }
}

class _AttentionStat extends StatelessWidget {
  final String label;
  final int count;
  final Color color;
  final IconData icon;

  const _AttentionStat({
    required this.label,
    required this.count,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: ShapeDecoration(
        color: color.withAlpha(24),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: color.withAlpha(90)),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Text(
            '$label  $count',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: color,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class _ArrearsRow extends StatelessWidget {
  final SalaryAdvanceOverviewArrearsItem item;

  const _ArrearsRow({required this.item});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.employee,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
                Text(
                  item.employeeId,
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                formatAmount(item.shortfall),
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: AppTheme.dangerColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                '${item.periodsBehind} period(s) behind · ${item.ageingBucket}',
                style: Theme.of(context).textTheme.labelMedium,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AwaitingApprovalSection extends StatelessWidget {
  final List<SalaryAdvanceOverviewPendingItem> pending;

  const _AwaitingApprovalSection({required this.pending});

  @override
  Widget build(BuildContext context) {
    if (pending.isEmpty) {
      return Text(
        'Nothing awaiting approval.',
        style: Theme.of(context).textTheme.labelLarge,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('OLDEST FIRST', style: Theme.of(context).textTheme.labelMedium),
        const SizedBox(height: 8),
        for (final item in pending) _PendingRow(item: item),
      ],
    );
  }
}

class _PendingRow extends StatelessWidget {
  final SalaryAdvanceOverviewPendingItem item;

  const _PendingRow({required this.item});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.employee,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
                Text(
                  item.employeeId,
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                formatAmount(item.amount),
                style: Theme.of(
                  context,
                ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold),
              ),
              Text(
                '${item.daysWaiting} day(s) waiting · ${item.stage}',
                style: Theme.of(context).textTheme.labelMedium,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
