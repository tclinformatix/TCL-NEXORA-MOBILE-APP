import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/reports/report_catalogue_models.dart';
import '../../providers/common_properties_provider.dart';
import '../../routes/app_routes.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../reports/report_screen.dart';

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
