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

class LeaveReportsScreen extends StatelessWidget {
  final ReportCatalogueSelection? onReportSelected;

  const LeaveReportsScreen({super.key, this.onReportSelected});

  @override
  Widget build(BuildContext context) {
    void openReport(BuildContext context, ReportCatalogueItem report) {
      if (onReportSelected != null) {
        onReportSelected!(context, report);
        return;
      }
      AppRoutes.navigatorKey.currentState?.pushNamed(
        AppRoutes.leaveReport,
        arguments: report,
      );
    }

    return ReportCatalogueScreen(
      title: 'Leave Reports',
      currentRoute: AppRoutes.leaveReports,
      permissionFeature: PermissionFeature.leaveReports,
      catalogueEndpoint: ApiEndpoints.leaveReportsCatalogue,
      backend: BackendSource.hrm,
      onReportSelected: openReport,
    );
  }
}


class LeaveReportScreen extends StatelessWidget {

  const LeaveReportScreen({super.key,});

  @override
  Widget build(BuildContext context) {
    final companyId = context.select<CommonPropertiesProvider, int?>(
          (provider) => provider.company?.id,
    );
    final report = ModalRoute.of(context)?.settings.arguments as ReportCatalogueItem;

    return ReportScreen(
      report: report,
      currentRoute: AppRoutes.leaveReports,
      permissionFeature: PermissionFeature.leaveReports,
      companyId: companyId,
      utilsEndpoint: ApiEndpoints.leaveReportsUtils,
      previewEndpoint: ApiEndpoints.leaveReportPreview(report.slug),
      pdfEndpoint: ApiEndpoints.leaveReportPdf(report.slug),
      excelEndpoint: ApiEndpoints.leaveReportExcel(report.slug),
      backend: BackendSource.hrm,
    );
  }
}
