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

class AttendanceReportsScreen extends StatelessWidget {
  final ReportCatalogueSelection? onReportSelected;

  const AttendanceReportsScreen({super.key, this.onReportSelected});

  @override
  Widget build(BuildContext context) {
    void openReport(BuildContext context, ReportCatalogueItem report) {
      if (onReportSelected != null) {
        onReportSelected!(context, report);
        return;
      }
      AppRoutes.navigatorKey.currentState?.pushNamed(
        AppRoutes.attendanceReport,
        arguments: report,
      );
    }

    return ReportCatalogueScreen(
      title: 'Attendance Reports',
      currentRoute: AppRoutes.attendanceReports,
      permissionFeature: PermissionFeature.attendanceReports,
      catalogueEndpoint: ApiEndpoints.attendanceReportsCatalogue,
      backend: BackendSource.hrm,
      onReportSelected: openReport,
    );
  }
}


class AttendanceReportScreen extends StatelessWidget {

  const AttendanceReportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final companyId = context.select<CommonPropertiesProvider, int?>(
          (provider) => provider.company?.id,
    );
    final report = ModalRoute.of(context)?.settings.arguments as ReportCatalogueItem;

    return ReportScreen(
      report: report,
      currentRoute: AppRoutes.attendanceReports,
      permissionFeature: PermissionFeature.attendanceReports,
      companyId: companyId,
      utilsEndpoint: ApiEndpoints.attendanceReportsUtils,
      previewEndpoint: ApiEndpoints.attendanceReportPreview(report.slug),
      pdfEndpoint: ApiEndpoints.attendanceReportPdf(report.slug),
      excelEndpoint: ApiEndpoints.attendanceReportExcel(report.slug),
      backend: BackendSource.hrm,
    );
  }
}