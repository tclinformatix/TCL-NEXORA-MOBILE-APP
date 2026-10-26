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

class EmployeeReportsScreen extends StatelessWidget {
  final ReportCatalogueSelection? onReportSelected;

  const EmployeeReportsScreen({super.key, this.onReportSelected});

  @override
  Widget build(BuildContext context) {
    void openReport(BuildContext context, ReportCatalogueItem report) {
      if (onReportSelected != null) {
        onReportSelected!(context, report);
        return;
      }
      AppRoutes.navigatorKey.currentState?.pushNamed(
        AppRoutes.employeeReport,
        arguments: report,
      );
    }

    return ReportCatalogueScreen(
      title: 'Employee Reports',
      currentRoute: AppRoutes.employeeReports,
      permissionFeature: PermissionFeature.employeeReports,
      catalogueEndpoint: ApiEndpoints.employeeReportsCatalogue,
      backend: BackendSource.hrm,
      onReportSelected: openReport,
    );
  }
}


class EmployeeReportScreen extends StatelessWidget {

  const EmployeeReportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final companyId = context.select<CommonPropertiesProvider, int?>(
          (provider) => provider.company?.id,
    );
    final report = ModalRoute.of(context)?.settings.arguments as ReportCatalogueItem;

    return ReportScreen(
      report: report,
      currentRoute: AppRoutes.employeeReports,
      permissionFeature: PermissionFeature.employeeReports,
      companyId: companyId,
      utilsEndpoint: ApiEndpoints.employeeReportsUtils,
      previewEndpoint: ApiEndpoints.employeeReportPreview(report.slug),
      pdfEndpoint: ApiEndpoints.employeeReportPdf(report.slug),
      excelEndpoint: ApiEndpoints.employeeReportExcel(report.slug),
      backend: BackendSource.hrm,
    );
  }
}