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

class PayrollReportsScreen extends StatelessWidget {
  final ReportCatalogueSelection? onReportSelected;

  const PayrollReportsScreen({super.key, this.onReportSelected});

  @override
  Widget build(BuildContext context) {
    void openReport(BuildContext context, ReportCatalogueItem report) {
      if (onReportSelected != null) {
        onReportSelected!(context, report);
        return;
      }
      AppRoutes.navigatorKey.currentState?.pushNamed(
        AppRoutes.payrollReport,
        arguments: report,
      );
    }

    return ReportCatalogueScreen(
      title: 'Payroll Reports',
      currentRoute: AppRoutes.payrollReports,
      permissionFeature: PermissionFeature.payrollReports,
      catalogueEndpoint: ApiEndpoints.payrollReportsCatalogue,
      backend: BackendSource.hrm,
      onReportSelected: openReport,
    );
  }
}


class PayrollReportScreen extends StatelessWidget {

  const PayrollReportScreen({super.key,});

  @override
  Widget build(BuildContext context) {
    final companyId = context.select<CommonPropertiesProvider, int?>(
          (provider) => provider.company?.id,
    );
    final report = ModalRoute.of(context)?.settings.arguments as ReportCatalogueItem;

    return ReportScreen(
      report: report,
      currentRoute: AppRoutes.payrollReports,
      permissionFeature: PermissionFeature.payrollReports,
      companyId: companyId,
      utilsEndpoint: ApiEndpoints.payrollReportsUtils,
      previewEndpoint: ApiEndpoints.payrollReportPreview(report.slug),
      pdfEndpoint: ApiEndpoints.payrollReportPdf(report.slug),
      excelEndpoint: ApiEndpoints.payrollReportExcel(report.slug),
      backend: BackendSource.hrm,
    );
  }
}
