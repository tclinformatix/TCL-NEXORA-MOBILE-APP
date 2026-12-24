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

/// Procurement Reports (`procurement-reports`): the ERP's report catalogue,
/// in four groups (orders, vendors, receiving and invoicing, spend).
class ProcurementReportsScreen extends StatelessWidget {
  const ProcurementReportsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ReportCatalogueScreen(
      title: 'Procurement Reports',
      currentRoute: AppRoutes.procurementReports,
      permissionFeature: PermissionFeature.procurementReports,
      catalogueEndpoint: ApiEndpoints.procurementReportsCatalogue,
      backend: BackendSource.erp,
      onReportSelected: (context, report) => AppRoutes.navigatorKey.currentState
          ?.pushNamed(AppRoutes.procurementReport, arguments: report),
    );
  }
}

/// One procurement report; the catalogue entry is the route argument.
class ProcurementReportScreen extends StatelessWidget {
  const ProcurementReportScreen({super.key});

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
      currentRoute: AppRoutes.procurementReports,
      permissionFeature: PermissionFeature.procurementReports,
      companyId: null,
      companyReference: ownCompany,
      utilsEndpoint: ApiEndpoints.procurementReportsUtils,
      previewEndpoint: ApiEndpoints.procurementReportPreview(report.slug),
      pdfEndpoint: ApiEndpoints.procurementReportPdf(report.slug),
      excelEndpoint: ApiEndpoints.procurementReportExcel(report.slug),
      lookupEndpoint: ApiEndpoints.procurementReportLookup,
      backend: BackendSource.erp,
    );
  }
}
