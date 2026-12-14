import 'package:material_ui/material_ui.dart';

import '../../../models/payroll/payroll_run_records_models.dart';
import '../../../providers/payrollProviders/payroll_run_records_provider.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/general/kpi_grid.dart';
import '../../attendance/widgets/analytics_kpi_tile.dart';
import 'payroll_disbursement_utils.dart';
import 'payroll_run_widgets.dart';

/// The sheet's breakdown, kept out of the way: a bar at the bottom of the
/// screen that says **Breakdown** with a chevron, and a sheet that drags (or
/// is tapped) up over the canvas to show the headline figures, where the money
/// went, and the component breakdown.
///
/// The figures describe the rows on screen, so a search narrows them too.
class PayrollSheetBreakdownPanel extends StatefulWidget {
  final PayrollRunSheetProvider provider;
  final VoidCallback onOpenComponents;

  /// How tall the collapsed bar is.
  final double handleHeight;

  /// The system inset under the screen (the gesture / navigation bar). The
  /// panel reaches the very bottom and keeps its own content above it, so no
  /// gap, and no shadow in one, shows beneath it.
  final double bottomInset;

  const PayrollSheetBreakdownPanel({
    super.key,
    required this.provider,
    required this.onOpenComponents,
    this.handleHeight = kPayrollBreakdownHandle,
    this.bottomInset = 0,
  });

  @override
  State<PayrollSheetBreakdownPanel> createState() =>
      _PayrollSheetBreakdownPanelState();
}

/// The height of the collapsed bar; the canvas keeps this much clear below
/// its last row.
const double kPayrollBreakdownHandle = 52;

class _PayrollSheetBreakdownPanelState
    extends State<PayrollSheetBreakdownPanel> {
  final DraggableScrollableController _controller =
      DraggableScrollableController();
  final ValueNotifier<bool> _expanded = ValueNotifier<bool>(false);
  double _min = 0.1;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onSize);
  }

  @override
  void dispose() {
    _controller.removeListener(_onSize);
    _controller.dispose();
    _expanded.dispose();
    super.dispose();
  }

  void _onSize() {
    if (_controller.isAttached) {
      _expanded.value = _controller.size > _min + 0.03;
    }
  }

  void _toggle() {
    if (!_controller.isAttached) return;
    _controller.animateTo(
      _expanded.value ? _min : 0.88,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = constraints.maxHeight;
        if (!height.isFinite || height <= 0) return const SizedBox.shrink();
        _min = ((widget.handleHeight + widget.bottomInset) / height)
            .clamp(0.02, 0.5)
            .toDouble();
        return DraggableScrollableSheet(
          controller: _controller,
          initialChildSize: _min,
          minChildSize: _min,
          maxChildSize: 0.88,
          snap: true,
          builder: (context, scroll) => Material(
            elevation: 10,
            color: Theme.of(context).colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            clipBehavior: Clip.antiAlias,
            child: ListenableBuilder(
              listenable: widget.provider,
              builder: (context, _) => ValueListenableBuilder<bool>(
                valueListenable: _expanded,
                // The bar is a pinned sliver header on the sheet's own scroll
                // controller: dragging the sheet and scrolling its content stay
                // one gesture, and the title stays put while the content moves.
                builder: (context, expanded, _) {
                  return SafeArea(
                    top: false,
                    child: CustomScrollView(
                      controller: scroll,
                      physics: const AlwaysScrollableScrollPhysics(),
                      slivers: [
                        SliverPersistentHeader(
                          pinned: true,
                          delegate: _HandleDelegate(
                            extent: widget.handleHeight,
                            child: Material(
                              color: Theme.of(context).colorScheme.surface,
                              child: _Handle(
                                height: widget.handleHeight,
                                expanded: expanded,
                                onTap: _toggle,
                                subtitle:
                                    '${widget.provider.visibleRows.length} employees',
                              ),
                            ),
                          ),
                        ),
                        if (expanded)
                          SliverToBoxAdapter(
                            child: _Details(
                              provider: widget.provider,
                              onOpenComponents: widget.onOpenComponents,
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }
}

class _HandleDelegate extends SliverPersistentHeaderDelegate {
  final double extent;
  final Widget child;

  const _HandleDelegate({required this.extent, required this.child});

  @override
  double get minExtent => extent;

  @override
  double get maxExtent => extent;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) => child;

  @override
  bool shouldRebuild(covariant _HandleDelegate oldDelegate) => true;
}

class _Handle extends StatelessWidget {
  final double height;
  final bool expanded;
  final VoidCallback onTap;
  final String subtitle;

  const _Handle({
    required this.height,
    required this.expanded,
    required this.onTap,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        height: height,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: theme.dividerColor,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  const Icon(
                    Icons.pie_chart_outline_rounded,
                    size: 18,
                    color: AppTheme.primaryColor,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Breakdown',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      subtitle,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelLarge,
                    ),
                  ),
                  Icon(
                    expanded
                        ? Icons.keyboard_arrow_down_rounded
                        : Icons.keyboard_arrow_up_rounded,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Details extends StatelessWidget {
  final PayrollRunSheetProvider provider;
  final VoidCallback onOpenComponents;

  const _Details({
    required this.provider,
    required this.onOpenComponents,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final totals = provider.totals;
    final breakdown = provider.breakdown;
    final scope = [
      if (provider.locationFilter != null) provider.locationFilter!,
      if (provider.query.trim().isNotEmpty)
        'matching "${provider.query.trim()}"',
    ].join(', ');

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          KpiGrid(
            baseRatio: 1.35,
            tiles: [
              AnalyticsKpiTile(
                icon: Icons.account_balance_wallet_outlined,
                label: 'Total Monthly Salary',
                value: payrollMoney(totals.baseSalary),
                color: const Color(0xFF7B1FA2),
                showBorder: true,
              ),
              AnalyticsKpiTile(
                icon: Icons.credit_card_outlined,
                label: 'Monthly Salary + Benefits',
                value: payrollMoney(totals.grossPay),
                color: const Color(0xFF3F51B5),
                showBorder: true,
              ),
              AnalyticsKpiTile(
                icon: Icons.swap_horiz_rounded,
                label: 'Total Gross Salary',
                value: payrollMoney(totals.totalIncome),
                color: const Color(0xFF00838F),
                showBorder: true,
              ),
              AnalyticsKpiTile(
                icon: Icons.remove_circle_outline_rounded,
                label: 'Total Deduction',
                value: payrollMoney(totals.afterIncome),
                color: const Color(0xFFC2185B),
                showBorder: true,
              ),
              AnalyticsKpiTile(
                icon: Icons.payments_outlined,
                label: 'Total Net Payable',
                value: payrollMoney(totals.net),
                color: const Color(0xFF2E7D32),
                showBorder: true,
              ),
            ],
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              style: payrollCompactOutlinedStyle,
              onPressed: breakdown.employeeCount == 0 ? null : onOpenComponents,
              icon: const Icon(Icons.pie_chart_outline_rounded, size: 16),
              label: const Text('Component Breakdown'),
            ),
          ),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Where the money went${scope.isEmpty ? '' : ' · $scope'}',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          if (!breakdown.reconciles)
            Text(
              'Family subtotals (${payrollMoney(breakdown.familySum)}) differ '
              'from total deductions '
              '(${payrollMoney(breakdown.deductionsTotal)})',
              style: theme.textTheme.labelLarge?.copyWith(
                color: Colors.orange.shade800,
              ),
            ),
          _Section(
            title: 'Earnings',
            rows: breakdown.earnings,
            total: breakdown.earningsTotal,
            totalLabel: 'Total Earnings',
            color: Colors.green,
          ),
          _Section(
            title: 'Unpaid Days (not deducted)',
            rows: breakdown.unpaidDays,
            total: breakdown.unpaidDaysTotal,
            totalLabel: 'Total Not Paid',
            color: Colors.blueGrey,
          ),
          for (final group in breakdown.deductionGroups)
            _Section(
              title: group.label,
              rows: group.rows,
              total: group.subtotal,
              totalLabel: 'Total ${group.label}',
              color: AppTheme.dangerColor,
            ),
          _Section(
            title: 'Carried Forward to Next Period',
            rows: breakdown.carriedForward,
            total: breakdown.carriedForwardTotal,
            totalLabel: 'Total Carried Forward',
            color: Colors.orange.shade800,
          ),
          const Divider(height: 1),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _Figure('Gross Salary', totals.totalIncome, null),
              _Figure(
                'Total Deductions',
                totals.afterIncome,
                AppTheme.dangerColor,
              ),
              _Figure('Net Payable', totals.net, Colors.green),
            ],
          ),
        ],
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  final String label;
  final double amount;
  final Color? color;

  const _Figure(this.label, this.amount, this.color);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: theme.textTheme.labelMedium),
        Text(
          payrollMoney(amount),
          style: theme.textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final List<PayrollBreakdownRow> rows;
  final double total;
  final String totalLabel;
  final Color color;

  const _Section({
    required this.title,
    required this.rows,
    required this.total,
    required this.totalLabel,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: theme.dividerColor),
        borderRadius: BorderRadius.circular(8),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: color.withValues(alpha: 0.10),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Text(
              title,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          for (final row in rows)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(row.label, style: theme.textTheme.labelLarge),
                  ),
                  Text(
                    payrollMoney(row.amount),
                    style: theme.textTheme.labelLarge,
                  ),
                ],
              ),
            ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    totalLabel,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  payrollMoney(total),
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: color,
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
