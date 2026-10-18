import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../providers/loanProviders/loan_management_provider.dart';
import '../../salaryAdvance/modals/salary_advance_overview_modal.dart';

/// "Loan Overview" — `GET /loan/dashboard/company-summary/`. The web's
/// `BorrowingDashboardSection` serves loans and salary advances from one
/// component, and so does the backend from one dashboard builder, so this is the
/// salary advance overview ([BorrowingOverviewModal]) worded for loans and with
/// the extra "Outstanding by Loan Type" chart.
class LoanOverviewModal extends StatelessWidget {
  final int companyId;

  const LoanOverviewModal({super.key, required this.companyId});

  @override
  Widget build(BuildContext context) {
    final provider = context.read<LoanManagementProvider>();
    return BorrowingOverviewModal(
      title: 'Loan Overview',
      noun: 'loan',
      nounPlural: 'Loans',
      showByType: true,
      listenable: provider,
      status: () => provider.overviewStatus,
      error: () => provider.overviewError,
      overview: () => provider.overview,
      load: () => provider.fetchOverview(companyId: companyId, force: true),
    );
  }
}
