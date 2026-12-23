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

class DashboardApprovalReportsScreen extends StatelessWidget {
  final ReportCatalogueSelection? onReportSelected;

  const DashboardApprovalReportsScreen({super.key, this.onReportSelected});

  @override
  Widget build(BuildContext context) {
    void openReport(BuildContext context, ReportCatalogueItem report) {
      if (onReportSelected != null) {
        onReportSelected!(context, report);
        return;
      }
      AppRoutes.navigatorKey.currentState?.pushNamed(
        AppRoutes.dashboardApprovalReport,
        arguments: report,
      );
    }

    return ReportCatalogueScreen(
      title: 'Approval Reports',
      currentRoute: AppRoutes.dashboardApprovalReports,
      permissionFeature: PermissionFeature.dashboardApprovalReports,
      catalogueEndpoint: ApiEndpoints.dashboardApprovalReportsCatalogue,
      backend: BackendSource.hrm,
      onReportSelected: openReport,
    );
  }
}

class DashboardApprovalReportScreen extends StatelessWidget {
  const DashboardApprovalReportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final companyId = context.select<CommonPropertiesProvider, int?>(
      (provider) => provider.company?.id,
    );
    final report =
        ModalRoute.of(context)?.settings.arguments as ReportCatalogueItem;

    return ReportScreen(
      report: report,
      currentRoute: AppRoutes.dashboardApprovalReports,
      permissionFeature: PermissionFeature.dashboardApprovalReports,
      companyId: companyId,
      utilsEndpoint: ApiEndpoints.dashboardApprovalReportsUtils,
      previewEndpoint: ApiEndpoints.dashboardApprovalReportPreview(report.slug),
      pdfEndpoint: ApiEndpoints.dashboardApprovalReportPdf(report.slug),
      excelEndpoint: ApiEndpoints.dashboardApprovalReportExcel(report.slug),
      backend: BackendSource.hrm,
    );
  }
}
