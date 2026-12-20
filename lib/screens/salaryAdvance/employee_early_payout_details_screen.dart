import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';

import '../../modals/audit_history_by_id_modal.dart';
import '../../providers/salaryAdvanceProviders/employee_early_payout_details_provider.dart';
import '../../providers/salaryAdvanceProviders/employee_early_payouts_provider.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../widgets/general/details_app_bar_actions.dart';
import '../../widgets/general/expandable_fab.dart';
import 'early_payout_details_screen.dart';

/// Details page for one employee's early payout request, as HR sees it. The
/// page itself is [EarlyPayoutDetailsScreen], shared with My Early Payouts; this
/// adds the per-record audit history (`audit-view`, a FAB action) and Mark as
/// Paid (an app-bar action, gated on the response's `can_mark_as_paid` — the doc
/// lists no permission for it). Signatories open from an app-bar icon.
class EmployeeEarlyPayoutDetailsScreen extends StatelessWidget {
  final int requestId;

  const EmployeeEarlyPayoutDetailsScreen({super.key, required this.requestId});

  void _openHistory(BuildContext context) {
    showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => Consumer<EmployeeEarlyPayoutDetailsProvider>(
        builder: (context, current, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () =>
              current.fetchHistoryById(requestId, force: true),
          title: 'Early Payout History',
          moduleHeaderWidget: Text(
            current.historyById?.moduleData?.employeeName ??
                current.details?.employee.fullName ??
                'Early Payout',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          data: current.historyById,
          status: current.historyStatus,
          error: current.historyError,
        ),
      ),
    );
  }

  Future<void> _markAsPaid(
    BuildContext context,
    EmployeeEarlyPayoutDetailsProvider provider,
    Future<void> Function() refreshList,
  ) async {
    if (!await confirmEarlyPayoutMarkAsPaid(context) || !context.mounted) {
      return;
    }
    if (await provider.markAsPaid(requestId)) await refreshList();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<EmployeeEarlyPayoutDetailsProvider>();
    final refreshList = context
        .read<EmployeeEarlyPayoutsProvider>()
        .refreshAfterChange;
    return EarlyPayoutDetailsScreen(
      provider: provider,
      requestId: requestId,
      refreshList: refreshList,
      showEmployeeInForm: true,
      onOpenEmergencyRecord: (recordId) =>
          AppRoutes.navigatorKey.currentState?.pushNamed(
            AppRoutes.emergencyAdvancePayoutDetails,
            arguments: recordId,
          ),
      extraAppBarActions: [
        if (provider.details?.canMarkAsPaid == true)
          DetailsBarAction(
            label: 'Mark as Paid',
            icon: Icons.done_all_rounded,
            color: Colors.green,
            onPressed: () => _markAsPaid(context, provider, refreshList),
          ),
      ],
      extraFabActions: [
        if (provider.hasAuditViewPermission)
          ActionButton(
            onPressed: () => _openHistory(context),
            icon: Icons.history_rounded,
            color: AppTheme.secondaryColor,
            tooltip: 'View Audit History',
          ),
      ],
    );
  }
}
