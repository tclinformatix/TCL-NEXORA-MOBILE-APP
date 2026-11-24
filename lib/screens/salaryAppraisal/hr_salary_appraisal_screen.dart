import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../providers/salaryAppraisalProviders/salary_appraisal_list_providers.dart';
import '../../repositories/salaryAppraisalRepositories/salary_appraisal_record_repository.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/common_primitives.dart';
import '../../widgets/general/expandable_fab.dart';
import 'modals/salary_appraisal_record_modals.dart';
import 'salary_appraisal_records_screen.dart';

/// Employee Promotion and Appraisals (`hr-salary-appraisal`): every
/// appraisal HR raised for an employee in a company — a paginated list with a
/// search and Company / Employee / Appraisal Type / Status filters, a create
/// action, the PDF / Excel report and the audit history.
///
/// The list is [SalaryAppraisalRecordsScreen], which Automated Salary
/// Appraisals shares. An appraisal is saved and scheduled when created, so a
/// freshly created one opens straight into its details page, where editing and
/// deleting live.
class HrSalaryAppraisalScreen extends StatelessWidget {
  const HrSalaryAppraisalScreen({super.key});

  static const _config = SalaryAppraisalRecordsConfig(
    title: 'Employee Promotion and Appraisals',
    route: AppRoutes.hrSalaryAppraisal,
    detailsRoute: AppRoutes.hrSalaryAppraisalDetails,
    modelHistoryEndpoint: ApiEndpoints.hrSalaryAppraisalModelHistory,
    historyTitle: 'Employee Promotion and Appraisal',
    statusFilterLabel: 'Status',
    statusFilterDefault: 'All Statuses',
    automated: false,
    emptyMessage: 'There are no promotion/appraisalss for this company.',
  );

  @override
  Widget build(BuildContext context) {
    return SalaryAppraisalRecordsScreen<HrSalaryAppraisalProvider>(
      config: _config,
      appBarActions: _exportActions,
      extraFabActions: (context, provider) => [
        if (_canCreate(provider))
          ActionButton(
            onPressed: () => _openCreate(context, provider),
            icon: Icons.add_rounded,
            color: AppTheme.primaryColor,
            tooltip: 'Create Employee Promotion and Appraisal',
          ),
      ],
      emptyAction: (context, provider) => _canCreate(provider)
          ? ElevatedButton.icon(
              onPressed: () => _openCreate(context, provider),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Create Employee Promotion and Appraisal'),
            )
          : null,
    );
  }

  static bool _canCreate(HrSalaryAppraisalProvider provider) =>
      provider.hasCreatePermission && provider.selectedCompany != null;

  static Future<void> _openCreate(
    BuildContext context,
    HrSalaryAppraisalProvider provider,
  ) async {
    final repository = context.read<HrSalaryAppraisalRepository>();
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => SalaryAppraisalFormModal(
        repository: repository,
        companies: provider.companies,
        appraisalTypes: provider.appraisalTypes,
        defaultCompanyId: provider.selectedCompanyId,
      ),
    );
    if (result == null || !context.mounted) return;
    final createdId = await provider.createRecord(result);
    if (createdId == null || !context.mounted) return;
    AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.hrSalaryAppraisalDetails,
      arguments: createdId,
    );
  }

  /// The report menu: PDF and Excel, each behind its own permission. Both read
  /// the selected company (and employee, when one is picked).
  static List<Widget> _exportActions(
    BuildContext context,
    HrSalaryAppraisalProvider provider,
  ) {
    final canPdf = provider.hasExportPermission;
    final canExcel = provider.hasExcelExportPermission;
    if (!canPdf && !canExcel) return const [];

    if (provider.exportStatus == DataUiStatus.loading) {
      return const [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 14),
          child: Center(
            child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
          ),
        ),
      ];
    }

    return [
      PopupMenuButton<bool>(
        tooltip: 'Export Report',
        icon: const Icon(Icons.file_download_outlined),
        enabled: provider.selectedCompany != null,
        onSelected: (excel) => provider.downloadReport(excel: excel),
        itemBuilder: (_) => [
          if (canPdf)
            const PopupMenuItem(value: false, child: Text('Export PDF')),
          if (canExcel)
            const PopupMenuItem(value: true, child: Text('Export Excel')),
        ],
      ),
    ];
  }
}
