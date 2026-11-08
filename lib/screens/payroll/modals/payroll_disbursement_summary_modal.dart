import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/general/kpi_grid.dart';
import 'package:provider/provider.dart';

import '../../../models/payroll/payroll_disbursement_models.dart';
import '../../../providers/payrollProviders/payroll_disbursement_provider.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../../attendance/widgets/analytics_kpi_tile.dart';
import '../utils/payroll_disbursement_utils.dart';
import '../utils/payroll_disbursement_widgets.dart';

/// The queue's KPI totals under the current filters, as a bottom sheet: what
/// is waiting, how many salaries are half-paid, what a hold is stopping, what
/// has been paid, and what finance has not yet posted. The questions asked
/// before opening any run.
///
/// [onOpenHolds] makes the "On Hold" tile open the hold register.
class PayrollDisbursementSummarySheet extends StatelessWidget {
  final VoidCallback? onOpenHolds;

  const PayrollDisbursementSummarySheet({super.key, this.onOpenHolds});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PayrollDisbursementProvider>();
    final summary = provider.summary;
    final status = provider.summaryStatus;

    final Widget body;
    if (status == DataUiStatus.error && summary == null) {
      body = Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: Column(
          children: [
            Text(
              provider.summaryError ?? 'Failed to load the totals',
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: provider.fetchSummary,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry'),
            ),
          ],
        ),
      );
    } else if (summary == null) {
      body = const SizedBox(
        height: 320,
        child: GenericSkeletonLoader(itemCount: 3, itemHeight: 90),
      );
    } else {
      body = _SummaryBody(
        summary: summary,
        companyName: provider.selectedCompany?.name,
        onOpenHolds: onOpenHolds,
      );
    }

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.only(left: 16, right: 16, top: 8, bottom: 8),
        child: CustomScrollView(
          shrinkWrap: true,
          slivers: [
            ModalHeaderSliverAppBar(
              icon: Icons.insights_rounded,
              title: 'Disbursement Overview',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.only(top: 12, bottom: 8),
              sliver: SliverToBoxAdapter(child: body),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryBody extends StatelessWidget {
  final PayrollDisbursementSummary summary;
  final String? companyName;
  final VoidCallback? onOpenHolds;

  const _SummaryBody({
    required this.summary,
    required this.companyName,
    required this.onOpenHolds,
  });

  @override
  Widget build(BuildContext context) {
    final tiles = <Widget>[
      AnalyticsKpiTile(
        icon: Icons.payments_outlined,
        label: 'Ready to Pay',
        value: payrollMoney(summary.readyTotal),
        detail:
            '${summary.readyCount} salaries across ${summary.runCount} run(s)',
        color: AppTheme.primaryColor,
        showBorder: true,
      ),
      AnalyticsKpiTile(
        icon: Icons.pie_chart_outline_rounded,
        label: 'Part-paid',
        value: '${summary.partialCount}',
        detail: 'Salaries paid in part, rest still owed',
        color: Colors.orange,
        showBorder: true,
      ),
      AnalyticsKpiTile(
        icon: Icons.front_hand_outlined,
        label: 'On Hold',
        value: payrollMoney(summary.heldAmount),
        detail: '${summary.heldCount} salary hold(s)',
        color: AppTheme.dangerColor,
        showBorder: true,
        onTap: onOpenHolds,
      ),
      AnalyticsKpiTile(
        icon: Icons.check_circle_outline_rounded,
        label: 'Paid So Far',
        value: payrollMoney(summary.paidTotal),
        detail: 'of ${payrollMoney(summary.netTotal)} net payroll',
        color: Colors.green,
        showBorder: true,
      ),
      AnalyticsKpiTile(
        icon: Icons.description_outlined,
        label: 'Awaiting Posting',
        value: '${summary.awaitingPostingCount}',
        detail:
            '${payrollMoney(summary.awaitingPostingAmount)} in vouchers '
            'finance has not posted',
        color: Colors.blue,
        showBorder: true,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (companyName != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              companyName!,
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ),
        KpiGrid(
          baseRatio: 1.2,
          tiles: tiles
        ),
        const SizedBox(height: 14),
        PayrollProgressSummary(
          netTotal: summary.netTotal,
          paidTotal: summary.paidTotal,
          heldAmount: summary.heldAmount,
          partialCount: summary.partialCount,
          heldCount: summary.heldCount,
        ),
        const SizedBox(height: 8),
        const PayrollNote(
          icon: Icons.info_outline_rounded,
          text:
              'A run is queued once it is approved and leaves once every '
              'salary in it is paid in full. A held salary keeps its run here '
              'until the hold is released and it is paid.',
        ),
      ],
    );
  }
}
