import 'package:flutter/material.dart';

import '../../routes/app_routes.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../reports/report_catalogue_screen.dart';

class LeaveReportsScreen extends StatelessWidget {
  final ReportCatalogueSelection? onReportSelected;

  const LeaveReportsScreen({super.key, this.onReportSelected});

  @override
  Widget build(BuildContext context) {
    return ReportCatalogueScreen(
      title: 'Leave Reports',
      currentRoute: AppRoutes.leaveReports,
      permissionFeature: PermissionFeature.leaveReports,
      catalogueEndpoint: ApiEndpoints.leaveReportsCatalogue,
      backend: BackendSource.hrm,
      onReportSelected: onReportSelected,
    );
  }
}
