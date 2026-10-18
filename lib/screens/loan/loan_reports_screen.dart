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

class LoanReportsScreen extends StatelessWidget {
  final ReportCatalogueSelection? onReportSelected;

  const LoanReportsScreen({super.key, this.onReportSelected});

  @override
  Widget build(BuildContext context) {
    void openReport(BuildContext context, ReportCatalogueItem report) {
      if (onReportSelected != null) {
        onReportSelected!(context, report);
        return;
      }
      AppRoutes.navigatorKey.currentState?.pushNamed(
        AppRoutes.loanReports,
        arguments: report,
      );
    }

    return ReportCatalogueScreen(
      title: 'Loan Reports',
      currentRoute: AppRoutes.loanReports,
      permissionFeature: PermissionFeature.loanReports,
      catalogueEndpoint: ApiEndpoints.loanReportsCatalogue,
      backend: BackendSource.hrm,
      onReportSelected: openReport,
    );
  }
}


class LoanReportScreen extends StatelessWidget {

  const LoanReportScreen({super.key,});

  @override
  Widget build(BuildContext context) {
    final companyId = context.select<CommonPropertiesProvider, int?>(
          (provider) => provider.company?.id,
    );
    final report = ModalRoute.of(context)?.settings.arguments as ReportCatalogueItem;

    return ReportScreen(
      report: report,
      currentRoute: AppRoutes.loanReports,
      permissionFeature: PermissionFeature.loanReports,
      companyId: companyId,
      utilsEndpoint: ApiEndpoints.loanReportsUtils,
      previewEndpoint: ApiEndpoints.loanReportPreview(report.slug),
      pdfEndpoint: ApiEndpoints.loanReportPdf(report.slug),
      excelEndpoint: ApiEndpoints.loanReportExcel(report.slug),
      backend: BackendSource.hrm,
    );
  }
}
