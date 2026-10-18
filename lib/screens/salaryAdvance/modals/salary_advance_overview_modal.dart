import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:nexora/widgets/general/chips.dart';
import 'package:nexora/widgets/general/text_item_display_widgets.dart';
import 'package:provider/provider.dart';

import '../../../models/salaryAdvance/salary_advance_management_models.dart';
import '../../../providers/salaryAdvanceProviders/salary_advance_management_provider.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/cards/sections.dart';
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
///
/// The body is [BorrowingOverviewModal], shared with the Loan Overview (the
/// backend serves both from one dashboard builder).
class SalaryAdvanceOverviewModal extends StatelessWidget {
  final int companyId;

  const SalaryAdvanceOverviewModal({super.key, required this.companyId});

  @override
  Widget build(BuildContext context) {
    final provider = context.read<SalaryAdvanceManagementProvider>();
    return BorrowingOverviewModal(
      title: 'Advance Overview',
      noun: 'advance',
      nounPlural: 'Advances',
      listenable: provider,
      status: () => provider.overviewStatus,
      error: () => provider.overviewError,
      overview: () => provider.overview,
      load: () => provider.fetchOverview(companyId: companyId, force: true),
    );
  }
}

/// The company dashboard of a lending module — salary advances or loans: the
/// same KPI tiles and charts, worded for the [noun]. [listenable] is the
/// provider that owns the answer; [status], [error] and [overview] read it
/// afresh on every change, and [load] (re)fetches it.
class BorrowingOverviewModal extends StatefulWidget {
  final String title;

  /// Singular and plural, as the sentences need them: "advance" / "Advances".
  final String noun;
  final String nounPlural;

  /// Loans are split by type as well (`by_type`); advances have none.
  final bool showByType;
  final Listenable listenable;
  final DataUiStatus Function() status;
  final String? Function() error;
  final SalaryAdvanceOverviewResponse? Function() overview;
  final Future<void> Function() load;

  const BorrowingOverviewModal({
    super.key,
    required this.title,
    required this.noun,
    required this.nounPlural,
    required this.listenable,
    required this.status,
    required this.error,
    required this.overview,
    required this.load,
    this.showByType = false,
  });

  @override
  State<BorrowingOverviewModal> createState() => _BorrowingOverviewModalState();
}

class _BorrowingOverviewModalState extends State<BorrowingOverviewModal> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.load();
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.listenable,
      builder: (context, _) {
        return SafeArea(
          child: SizedBox(
            height: MediaQuery.sizeOf(context).height * 0.94,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: CustomScrollView(
                slivers: [
                  ModalHeaderSliverAppBar(
                    icon: Icons.insights_rounded,
                    title: widget.title,
                    onClose: () => Navigator.pop(context),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    sliver: SliverToBoxAdapter(child: _buildBody(context)),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildBody(BuildContext context) {
    final status = widget.status();
    if (status == DataUiStatus.initial || status == DataUiStatus.loading) {
      return const SizedBox(
        height: 420,
        child: Center(child: CircularProgressIndicator()),
      );
    }

    final overview = widget.overview();
    if (status == DataUiStatus.error || overview == null) {
      return SizedBox(
        height: 300,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 12,
            children: [
              Text(
                widget.error() ?? 'Failed to load the ${widget.noun} overview',
                textAlign: TextAlign.center,
              ),
              ElevatedButton(
                onPressed: widget.load,
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    return _OverviewContent(
      overview: overview,
      noun: widget.noun,
      nounPlural: widget.nounPlural,
      showByType: widget.showByType,
    );
  }
}

class _OverviewContent extends StatelessWidget {
  final SalaryAdvanceOverviewResponse overview;
  final String noun;
  final String nounPlural;
  final bool showByType;

  const _OverviewContent({
    required this.overview,
    required this.noun,
    required this.nounPlural,
    required this.showByType,
  });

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
                  '${kpis.openCount} $noun(s) still being repaid by ${kpis.borrowerCount} employee(s)',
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

        SectionCard(
          title: '$nounPlural by Status',
          icon: Icons.pie_chart_outline_rounded,
          child: _StatusDonut(byStatus: overview.byStatus),
        ),
        const SizedBox(height: 16),

        SectionCard(
          title: 'Disbursed vs Recovered',
          icon: Icons.show_chart_rounded,
          child: _DisbursedVsRecoveredChart(trend: overview.trend),
        ),
        const SizedBox(height: 16),

        SectionCard(
          title: 'Outstanding by Department',
          icon: Icons.groups_outlined,
          child: _LabelValueBarChart(
            data: overview.byDepartment,
            fallbackColor: AppTheme.primaryColor,
          ),
        ),
        const SizedBox(height: 16),

        if (showByType) ...[
          SectionCard(
            title: 'Outstanding by Loan Type',
            icon: Icons.category_outlined,
            child: _LabelValueBarChart(
              data: overview.byType,
              fallbackColor: Colors.deepPurple,
            ),
          ),
          const SizedBox(height: 16),
        ],

        SectionCard(
          title: 'Borrowed by Purpose',
          icon: Icons.sell_outlined,
          child: _LabelValueBarChart(
            data: overview.byPurpose,
            fallbackColor: Colors.teal,
          ),
        ),
        const SizedBox(height: 16),

        SectionCard(
          title: 'Committed Recovery Ahead',
          icon: Icons.event_available_outlined,
          child: _ForwardTrendChart(forward: overview.forward),
        ),
        const SizedBox(height: 16),

        SectionCard(
          title: 'Needs Attention',
          icon: Icons.notification_important_outlined,
          titleColor: AppTheme.dangerColor,
          child: _NeedsAttentionSection(kpis: kpis, arrears: overview.arrears),
        ),
        const SizedBox(height: 16),

        SectionCard(
          title: 'Awaiting Approval',
          titleColor: Colors.orange,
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
      valueAxisReservedSize: 70,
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
      valueFormatter: (v) => NumberFormat.compact().format(v),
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
      valueAxisReservedSize: 70,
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
          for (int i = 0; i < arrears.length; i++) ...[
            _KpiRow(
              title: arrears[i].employee,
              subtitle: arrears[i].employeeId,
              value: formatAmount(arrears[i].shortfall),
              valueColor: Colors.orange,
              subvalue:
                  '${arrears[i].periodsBehind} period(s) behind · ${arrears[i].ageingBucket}',
              subvalueColor: AppTheme.dangerColor,
            ),
            if (i < arrears.length - 1) ...[
              Divider(
                height: 6,
                color: Theme.of(context).dividerColor.withAlpha(120),
              ),
            ],
          ],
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
        for (int i = 0; i < pending.length; i++) ...[
          _KpiRow(
            title: pending[i].employee,
            subtitle: pending[i].employeeId,
            value: formatAmount(pending[i].amount),
            subvalue:
                '${pending[i].daysWaiting} day(s) waiting · ${pending[i].stage}',
          ),
          if (i < pending.length - 1) ...[
            Divider(
              height: 6,
              color: Theme.of(context).dividerColor.withAlpha(120),
            ),
          ],
        ],
      ],
    );
  }
}

class _KpiRow extends StatelessWidget {
  final String title;
  final String subtitle;
  final String value;
  final Color valueColor;
  final String subvalue;
  final Color? subvalueColor;

  const _KpiRow({
    required this.title,
    required this.subtitle,
    required this.value,
    this.valueColor = Colors.teal,
    required this.subvalue,
    this.subvalueColor,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        spacing: 2,
        children: [
          TitleValueEquitablySpaced(
            title: title,
            widgetValue: OutlinedChip(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              label: value,
              fontSize: textTheme.labelLarge?.fontSize,
              color: valueColor,
            ),
            style: textTheme.bodySmall?.copyWith(
              color: textTheme.bodyMedium?.color,
              fontWeight: FontWeight.bold,
            ),
          ),

          TitleValueEquitablySpaced(
            title: subtitle,
            value: subvalue,
            valueStyle: textTheme.labelMedium?.copyWith(
              color: subvalueColor,
              fontWeight: FontWeight.bold,
            ),
            style: textTheme.labelMedium,
          ),
        ],
      ),
    );
  }
}
