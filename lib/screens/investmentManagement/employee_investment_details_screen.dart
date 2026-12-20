import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';

import '../../modals/audit_history_by_id_modal.dart';
import '../../providers/investmentManagementProviders/employee_investment_details_provider.dart';
import '../../providers/investmentManagementProviders/employee_investments_provider.dart';
import '../../theme/app_theme.dart';
import '../../widgets/general/expandable_fab.dart';
import 'investment_details_screen.dart';

/// Details page for one employee's investment declaration, as HR sees it. The
/// page itself is [InvestmentDetailsScreen], shared with My Investment Requests;
/// this adds the per-record audit history (`audit-view`, a FAB action). HR only
/// watches the Signatories tab.
class EmployeeInvestmentDetailsScreen extends StatelessWidget {
  final int investmentId;

  const EmployeeInvestmentDetailsScreen({
    super.key,
    required this.investmentId,
  });

  void _openHistory(BuildContext context) {
    showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => Consumer<EmployeeInvestmentDetailsProvider>(
        builder: (context, current, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () =>
              current.fetchHistoryById(investmentId, force: true),
          title: 'Investment History',
          moduleHeaderWidget: Text(
            current.historyById?.moduleData?.employeeName ??
                current.details?.employee.fullName ??
                'Investment',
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
    final provider = context.watch<EmployeeInvestmentDetailsProvider>();
    final refreshList = context
        .read<EmployeeInvestmentsProvider>()
        .refreshAfterChange;
    return InvestmentDetailsScreen(
      provider: provider,
      investmentId: investmentId,
      refreshList: refreshList,
      showEmployeeInForm: true,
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
