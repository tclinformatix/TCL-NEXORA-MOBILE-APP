import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';

import '../../modals/audit_history_by_id_modal.dart';
import '../../providers/offboardingProviders/employee_resignation_details_provider.dart';
import '../../providers/offboardingProviders/employee_resignations_provider.dart';
import '../../repositories/offboardingRepositories/employee_resignation_repository.dart';
import '../../theme/app_theme.dart';
import '../../widgets/general/expandable_fab.dart';
import 'resignation_details_screen.dart';

/// Details page for one employee's resignation request, as HR sees it. The page
/// itself is [ResignationDetailsScreen], shared with My Resignation Requests;
/// this adds the per-record audit history (`audit-view`, a FAB action).
class EmployeeResignationDetailsScreen extends StatelessWidget {
  final int resignationId;

  const EmployeeResignationDetailsScreen({
    super.key,
    required this.resignationId,
  });

  void _openHistory(BuildContext context) {
    showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => Consumer<EmployeeResignationDetailsProvider>(
        builder: (context, current, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () =>
              current.fetchHistoryById(resignationId, force: true),
          title: 'Resignation History',
          moduleHeaderWidget: Text(
            current.details?.employee.displayName ?? 'Resignation',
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
    final provider = context.watch<EmployeeResignationDetailsProvider>();
    return ResignationDetailsScreen(
      provider: provider,
      resignationId: resignationId,
      refreshList: context
          .read<EmployeeResignationsProvider>()
          .refreshAfterChange,
      policySource: context.read<EmployeeResignationRepository>(),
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
