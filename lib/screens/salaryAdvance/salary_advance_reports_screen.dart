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

/// The Emergency Advance & Early Payouts reports: one report — the Emergency
/// Payout Register — out of the salary advance catalogue, opened behind the
/// emergency module's own permission, so the people who work emergency records
/// can report on them without the whole advance report hub.
class EmergencyPayoutReportsScreen extends StatelessWidget {
  /// The register's slug in the advance catalogue.
  static const String registerSlug = 'emergency-payout-register';

  const EmergencyPayoutReportsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ReportCatalogueScreen(
      title: 'Emergency Payout Reports',
      currentRoute: AppRoutes.emergencyAdvancePayoutReports,
      permissionFeature: PermissionFeature.emergencyAdvancePayout,
      catalogueEndpoint: ApiEndpoints.salaryAdvanceReportsCatalogue,
      backend: BackendSource.hrm,
      reportFilter: (report) => report.slug == registerSlug,
      onReportSelected: (context, report) {
        AppRoutes.navigatorKey.currentState?.pushNamed(
          AppRoutes.emergencyAdvancePayoutReport,
          arguments: report,
        );
      },
    );
  }
}

/// One emergency report, filtered, previewed and exported like the advance
/// reports (the same endpoints, either module's permission opens it).
class EmergencyPayoutReportScreen extends StatelessWidget {
  const EmergencyPayoutReportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final companyId = context.select<CommonPropertiesProvider, int?>(
      (provider) => provider.company?.id,
    );
    final report =
        ModalRoute.of(context)?.settings.arguments as ReportCatalogueItem;

    return ReportScreen(
      report: report,
      currentRoute: AppRoutes.emergencyAdvancePayoutReports,
      permissionFeature: PermissionFeature.emergencyAdvancePayout,
      // The module has no export action; the server lets its viewers export.
      exportAction: PermissionAction.view,
      companyId: companyId,
      utilsEndpoint: ApiEndpoints.salaryAdvanceReportsUtils,
      previewEndpoint: ApiEndpoints.salaryAdvanceReportPreview(report.slug),
      pdfEndpoint: ApiEndpoints.salaryAdvanceReportPdf(report.slug),
      excelEndpoint: ApiEndpoints.salaryAdvanceReportExcel(report.slug),
      backend: BackendSource.hrm,
    );
  }
}

class SalaryAdvanceReportScreen extends StatelessWidget {
  const SalaryAdvanceReportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final companyId = context.select<CommonPropertiesProvider, int?>(
      (provider) => provider.company?.id,
    );
    final report =
        ModalRoute.of(context)?.settings.arguments as ReportCatalogueItem;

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
