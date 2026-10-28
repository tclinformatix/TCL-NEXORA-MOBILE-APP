import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/employee/employee_pay_item_models.dart';
import '../../providers/employeeProviders/employee_pay_item_details_provider.dart';
import '../../providers/employeeProviders/employee_pay_items_provider.dart';
import '../../repositories/employeeRepositories/employee_bulk_repository.dart';
import '../../routes/app_routes.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import 'employee_pay_item_details_screen.dart';
import 'employee_pay_items_screen.dart';
import 'utils/employee_pay_item_utils.dart';

/// What makes the shared pay-item screens Employee Deductions: the words, routes
/// and feature key (`employee-deductions`).
const employeeDeductionsConfig = EmployeePayItemConfig(
  kind: EmployeePayItemKind.deduction,
  feature: PermissionFeature.employeeDeductions,
  title: 'Employee Deductions',
  modelName: 'Employee Deduction',
  singular: 'Deduction',
  typeLabel: 'Deduction Type',
  listRoute: AppRoutes.employeeDeductions,
  detailsRoute: AppRoutes.employeeDeductionDetails,
  modelHistoryEndpoint: ApiEndpoints.employeeDeductionModelHistory,
  icon: Icons.remove_circle_outline_rounded,
  typeIcon: Icons.money_off_csred_rounded,
  searchHint: 'Search by employee ID, name or deduction...',
  bulkIntro: 'Assign deductions to employees of ',
);

/// Employee Deductions (`employee-deductions`): the deductions each employee
/// carries. The screen is the shared [EmployeePayItemsScreen]; this names its
/// provider and bulk upload repository.
class EmployeeDeductionsScreen extends StatelessWidget {
  const EmployeeDeductionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return EmployeePayItemsScreen<EmployeeDeductionsProvider>(
      config: employeeDeductionsConfig,
      bulkRepositoryOf: (context) =>
          context.read<EmployeeDeductionBulkRepository>(),
    );
  }
}

/// One employee deduction, opened from the list with the id and the list's
/// company ([EmployeePayItemDetailsArgs]).
class EmployeeDeductionDetailsScreen extends StatelessWidget {
  final EmployeePayItemDetailsArgs args;

  const EmployeeDeductionDetailsScreen({super.key, required this.args});

  @override
  Widget build(BuildContext context) {
    return EmployeePayItemDetailsScreen<
      EmployeeDeductionDetailsProvider,
      EmployeeDeductionsProvider
    >(config: employeeDeductionsConfig, args: args);
  }
}
