import 'package:material_ui/material_ui.dart';

import '../../providers/salaryAppraisalProviders/salary_appraisal_list_providers.dart';
import '../../routes/app_routes.dart';
import '../../utils/api_endpoints.dart';
import 'salary_appraisal_records_screen.dart';

/// Automated Salary Appraisals (`auto-created-appraisals`): the appraisals the
/// yearly policy created for the company's employees, each waiting for HR to
/// approve or reject it — a paginated list with a search and Company /
/// Employee / Appraisal Type / Approval Status filters and the audit history.
///
/// The list is [SalaryAppraisalRecordsScreen], which Employee Salary Appraisal
/// Management shares. Nothing is created by hand here, and the decision, like
/// every other change, is made on the details page.
class AutoSalaryAppraisalScreen extends StatelessWidget {
  const AutoSalaryAppraisalScreen({super.key});

  static const _config = SalaryAppraisalRecordsConfig(
    title: 'Automated Salary Appraisals',
    route: AppRoutes.autoSalaryAppraisals,
    detailsRoute: AppRoutes.autoSalaryAppraisalDetails,
    modelHistoryEndpoint: ApiEndpoints.autoSalaryAppraisalModelHistory,
    historyTitle: 'Automated Salary Appraisal',
    statusFilterLabel: 'Approval Status',
    statusFilterDefault: 'All Approval Statuses',
    automated: true,
    emptyMessage:
        'The yearly policy has not created any salary appraisals for this '
        'company yet.',
  );

  @override
  Widget build(BuildContext context) {
    return const SalaryAppraisalRecordsScreen<AutoSalaryAppraisalProvider>(
      config: _config,
    );
  }
}
