import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/reports/report_catalogue_models.dart';
import '../../providers/authProviders/auth_provider.dart';
import '../../routes/app_routes.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../reports/report_catalogue_screen.dart';
import '../reports/report_screen.dart';

/// Requisition Reports (`requisition-reports`): the ERP's report catalogue.
class RequisitionReportsScreen extends StatelessWidget {
  const RequisitionReportsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ReportCatalogueScreen(
      title: 'Requisition Reports',
      currentRoute: AppRoutes.requisitionReports,
      permissionFeature: PermissionFeature.requisitionReports,
      catalogueEndpoint: ApiEndpoints.requisitionReportsCatalogue,
      backend: BackendSource.erp,
      onReportSelected: (context, report) => AppRoutes.navigatorKey.currentState
          ?.pushNamed(AppRoutes.requisitionReport, arguments: report),
    );
  }
}

/// One requisition report; the catalogue entry is the route argument.
class RequisitionReportScreen extends StatelessWidget {
  const RequisitionReportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final report =
        ModalRoute.of(context)?.settings.arguments as ReportCatalogueItem;
    // The ERP numbers companies its own way and lists them by the HRM id.
    final ownCompany = context.select<AuthProvider, String>(
      (auth) => auth.currentUser?.companyId?.toString() ?? '',
    );

    return ReportScreen(
      report: report,
      currentRoute: AppRoutes.requisitionReports,
      permissionFeature: PermissionFeature.requisitionReports,
      companyId: null,
      companyReference: ownCompany,
      utilsEndpoint: ApiEndpoints.requisitionReportsUtils,
      previewEndpoint: ApiEndpoints.requisitionReportPreview(report.slug),
      pdfEndpoint: ApiEndpoints.requisitionReportPdf(report.slug),
      excelEndpoint: ApiEndpoints.requisitionReportExcel(report.slug),
      lookupEndpoint: ApiEndpoints.requisitionReportLookup,
      backend: BackendSource.erp,
    );
  }
}
