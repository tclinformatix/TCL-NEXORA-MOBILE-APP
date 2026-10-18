import 'package:material_ui/material_ui.dart';

import '../../models/reports/report_catalogue_models.dart';
import '../../routes/app_routes.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../reports/report_catalogue_screen.dart';

import 'package:provider/provider.dart';
import '../../providers/common_properties_provider.dart';
import '../reports/report_screen.dart';

class SalaryAdvanceReportsScreen extends StatelessWidget {
  final ReportCatalogueSelection? onReportSelected;

  const SalaryAdvanceReportsScreen({super.key, this.onReportSelected});

  @override
  Widget build(BuildContext context) {
    void openReport(BuildContext context, ReportCatalogueItem report) {
      if (onReportSelected != null) {
        onReportSelected!(context, report);
        return;
      }
      AppRoutes.navigatorKey.currentState?.pushNamed(
        AppRoutes.salaryAdvanceReport,
        arguments: report,
      );
    }

    return ReportCatalogueScreen(
      title: 'Salary Advance Reports',
      currentRoute: AppRoutes.salaryAdvanceReports,
      permissionFeature: PermissionFeature.salaryAdvanceReports,
      catalogueEndpoint: ApiEndpoints.salaryAdvanceReportsCatalogue,
      backend: BackendSource.hrm,
      onReportSelected: openReport,
    );
  }
}


class SalaryAdvanceReportScreen extends StatelessWidget {

  const SalaryAdvanceReportScreen({super.key,});

  @override
  Widget build(BuildContext context) {
    final companyId = context.select<CommonPropertiesProvider, int?>(
          (provider) => provider.company?.id,
    );
    final report = ModalRoute.of(context)?.settings.arguments as ReportCatalogueItem;

    return ReportScreen(
      report: report,
      currentRoute: AppRoutes.salaryAdvanceReports,
      permissionFeature: PermissionFeature.salaryAdvanceReports,
      companyId: companyId,
      utilsEndpoint: ApiEndpoints.salaryAdvanceReportsUtils,
      previewEndpoint: ApiEndpoints.salaryAdvanceReportPreview(report.slug),
      pdfEndpoint: ApiEndpoints.salaryAdvanceReportPdf(report.slug),
      excelEndpoint: ApiEndpoints.salaryAdvanceReportExcel(report.slug),
      backend: BackendSource.hrm,
    );
  }
}
