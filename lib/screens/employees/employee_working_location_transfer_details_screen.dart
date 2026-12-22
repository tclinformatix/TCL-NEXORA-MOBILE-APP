import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';

import '../../modals/audit_history_by_id_modal.dart';
import '../../providers/employeeProviders/employee_working_location_transfers_provider.dart';
import '../../providers/employeeProviders/working_location_transfer_details_providers.dart';
import '../../repositories/employeeRepositories/working_location_transfer_repository.dart';
import '../../theme/app_theme.dart';
import '../../widgets/general/expandable_fab.dart';
import 'working_location_transfer_details_screen.dart';

/// Details page for one employee's working location transfer, as HR sees it. The
/// page itself is [WorkingLocationTransferDetailsScreen], shared with My Working
/// Location Transfer Requests; this adds the per-record audit history
/// (`audit-view`, a FAB action).
class EmployeeWorkingLocationTransferDetailsScreen extends StatelessWidget {
  final WorkingLocationTransferDetailsArgs args;

  const EmployeeWorkingLocationTransferDetailsScreen({
    super.key,
    required this.args,
  });

  void _openHistory(BuildContext context) {
    showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => Consumer<EmployeeWorkingLocationTransferDetailsProvider>(
        builder: (context, current, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () =>
              current.fetchHistoryById(args.transferId.toString(), force: true),
          title: 'Working Location Transfer History',
          moduleHeaderWidget: Text(
            current.details?.employee.displayName ?? 'Transfer',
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

  @override
  Widget build(BuildContext context) {
    final provider = context
        .watch<EmployeeWorkingLocationTransferDetailsProvider>();
    return WorkingLocationTransferDetailsScreen(
      provider: provider,
      transferId: args.transferId,
      companyId: args.companyId,
      refreshList: context
          .read<EmployeeWorkingLocationTransfersProvider>()
          .refreshAfterChange,
      locationSource: context.read<EmployeeWorkingLocationTransferRepository>(),
      forHr: true,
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
