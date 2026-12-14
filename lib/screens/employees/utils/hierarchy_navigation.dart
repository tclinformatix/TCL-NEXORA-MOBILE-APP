import 'dart:async';
import 'package:material_ui/material_ui.dart';

import '../../../models/employee/employee_details_models.dart';
import '../../../models/employee/employee_hierarchy_models.dart';
import '../../../providers/employeeProviders/employee_reporting_provider.dart';
import '../../../repositories/employeeRepositories/employee_hierarchy_repository.dart';
import '../../../routes/app_routes.dart';
import 'org_chart_panel.dart';

/// Opens the employee's page on its Reporting tab, which is where someone who
/// taps a name on a chart or a reporting line is trying to get to. Completes when
/// the page is closed.
Future<void> openEmployeeReporting(String employeeId) async {
  await AppRoutes.navigatorKey.currentState?.pushNamed(
    AppRoutes.employeesEmployeeDetails,
    arguments: EmployeeDetailsArgs(
      employeeId,
      section: EmployeeSection.reporting,
    ),
  );
}

/// "Open profile" for a card on a chart; none for the employee the page is
/// already about.
OrgChartNodeAction openProfileAction(HierarchyGraphNode node) {
  return OrgChartNodeAction(
    label: 'Open profile',
    icon: Icons.badge_rounded,
    onPressed: () => openEmployeeReporting(node.id),
  );
}

/// Shows one employee's managers and reports full screen, from a reporting line.
/// The chart's provider lives as long as the page does.
Future<void> showEmployeeChartFullScreen(
  BuildContext context, {
  required EmployeeHierarchyRepository repository,
  required int companyId,
  required String employeeId,
  required String employeeName,
}) async {
  final provider = EmployeeReportingProvider(
    repository: repository,
    companyId: companyId,
    employeeId: employeeId,
  );
  unawaited(provider.load());
  await OrgChartFullScreenPage.open(
    context,
    chart: provider,
    title: 'Reporting Chart',
    subtitle: employeeName,
    emptyText: 'No reporting lines have been set up for this employee yet.',
    nodeActions: (node) => [if (node.id != employeeId) openProfileAction(node)],
  );
  provider.dispose();
}
