import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/general/text_item_display_widgets.dart';
import 'package:provider/provider.dart';

import '../../models/payroll/pay_period_models.dart';
import '../../providers/payrollProviders/pay_period_details_provider.dart';
import '../../theme/app_theme.dart';
import '../../widgets/general/chips.dart';
import '../../routes/app_routes.dart';
import 'utils/pay_period_utils.dart';

/// A centred explanation for a tab with nothing to list. Scrollable, so the
/// pull-to-refresh still works on it.
class _TabMessage extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;

  const _TabMessage({
    required this.icon,
    required this.title,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) => ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          SizedBox(
            height: constraints.maxHeight,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 60),
                    const SizedBox(height: 12),
                    Text(
                      title,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      message,
                      style: theme.textTheme.bodySmall,
                      textAlign: TextAlign.center,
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

// ── Runs ─────────────────────────────────────────────────────────────────────

/// Every payroll run in the period, as the web's Runs table. The Payroll Run
/// feature is not in the app yet, so opening one is a placeholder.
class PayPeriodRunsTab extends StatelessWidget {
  final Future<void> Function() onRefresh;

  const PayPeriodRunsTab({super.key, required this.onRefresh});

  @override
  Widget build(BuildContext context) {
    final runs = context.watch<PayPeriodDetailsProvider>().dashboard?.runs;
    if (runs == null) return const SizedBox.shrink();

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: runs.isEmpty
          ? const _TabMessage(
              icon: Icons.description_outlined,
              title: 'No Payroll Runs',
              message:
                  'No payroll run has been created for this pay period yet.',
            )
          : ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              itemCount: runs.length,
              itemBuilder: (context, index) => PayPeriodRunCard(
                run: runs[index],
                onTap: () => AppRoutes.navigatorKey.currentState?.pushNamed(
                  AppRoutes.payrollRunDetails,
                  arguments: runs[index].id,
                ),
              ),
            ),
    );
  }
}

/// One payroll run of the period: name and status, the locations it covers, and
/// its four totals.
class PayPeriodRunCard extends StatelessWidget {
  final PayPeriodRun run;
  final VoidCallback? onTap;

  const PayPeriodRunCard({super.key, required this.run, this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 6,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 8,
                children: [
                  Expanded(
                    child: Text(
                      run.runName,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  SolidColorChip(
                    label: payPeriodRunStatusLabel(run.status),
                    color: payPeriodVariantColor(run.statusVariant),
                    fontSize: theme.textTheme.labelLarge?.fontSize,
                  ),
                ],
              ),
              Row(
                spacing: 6,
                children: [
                  Icon(
                    Icons.place_outlined,
                    size: 16,
                    color: theme.textTheme.labelLarge?.color,
                  ),
                  Expanded(
                    child: Text(
                      run.locationsLabel,
                      style: theme.textTheme.labelLarge,
                    ),
                  ),
                ],
              ),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                decoration: ShapeDecoration(
                  color: Colors.blueGrey.withAlpha(40),
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: Wrap(
                  spacing: 30,
                  runSpacing: 2,
                  children: [
                    TitleValueText(
                      title: 'Employees:',
                      value: '${run.totalEmployees}',
                      style: theme.textTheme.labelLarge,
                    ),
                    TitleValueText(
                      title: 'Gross:',
                      value: payPeriodMoney(run.totalGrossPay),
                      style: theme.textTheme.labelLarge,
                    ),
                    TitleValueText(
                      title: 'Deductions:',
                      value: payPeriodMoney(run.totalDeductions),
                      style: theme.textTheme.labelLarge,
                    ),
                    TitleValueText(
                      title: 'Net:',
                      value: payPeriodMoney(run.totalNetPay),
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.bold,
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

// ── Disbursements ────────────────────────────────────────────────────────────

/// Paid vs unpaid per location — which batch still has to be sent.
class PayPeriodDisbursementsTab extends StatelessWidget {
  final Future<void> Function() onRefresh;

  const PayPeriodDisbursementsTab({super.key, required this.onRefresh});

  @override
  Widget build(BuildContext context) {
    final rows = context
        .watch<PayPeriodDetailsProvider>()
        .dashboard
        ?.disbursement;
    if (rows == null) return const SizedBox.shrink();

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: rows.isEmpty
          ? const _TabMessage(
              icon: Icons.payments_outlined,
              title: 'Nothing To Disburse',
              message: 'Nothing has been calculated for this period yet.',
            )
          : ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              itemCount: rows.length,
              itemBuilder: (context, index) =>
                  PayPeriodDisbursementCard(row: rows[index]),
            ),
    );
  }
}

class PayPeriodDisbursementCard extends StatelessWidget {
  final PayPeriodDisbursementRow row;

  const PayPeriodDisbursementCard({super.key, required this.row});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final owes = row.unpaidAmount > 0;

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            Row(
              spacing: 6,
              children: [
                const Icon(
                  Icons.place_outlined,
                  size: 18,
                  color: AppTheme.primaryColor,
                ),
                Expanded(
                  child: Text(
                    row.label,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            Row(
              spacing: 10,
              children: [
                Expanded(
                  child: _Figure(
                    icon: Icons.check_circle_outline_rounded,
                    label: 'Paid',
                    count: row.paid,
                    amount: row.paidAmount,
                    color: Colors.green,
                  ),
                ),
                Expanded(
                  child: _Figure(
                    icon: Icons.hourglass_empty_rounded,
                    label: 'Unpaid',
                    count: row.unpaid,
                    amount: row.unpaidAmount,
                    color: owes ? Colors.orange : Colors.blueGrey,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  final IconData icon;
  final String label;
  final int count;
  final double amount;
  final Color color;

  const _Figure({
    required this.icon,
    required this.label,
    required this.count,
    required this.amount,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: ShapeDecoration(
        color: color.withAlpha(24),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: color.withAlpha(70)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 2,
        children: [
          Row(
            spacing: 4,
            children: [
              Icon(icon, size: 15, color: color),
              Text('$label · $count', style: theme.textTheme.labelLarge),
            ],
          ),
          Text(
            payPeriodMoney(amount),
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
