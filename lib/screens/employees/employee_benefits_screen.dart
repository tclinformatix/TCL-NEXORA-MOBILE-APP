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

/// What makes the shared pay-item screens Employee Benefits: the words, routes
/// and feature key (`employee-allowances`; the web calls the page "Employee
/// Benefits" and the type "Benefit / Allowance Type").
const employeeBenefitsConfig = EmployeePayItemConfig(
  kind: EmployeePayItemKind.benefit,
  feature: PermissionFeature.employeeAllowances,
  title: 'Employee Benefits',
  modelName: 'Employee Benefit',
  singular: 'Benefit',
  typeLabel: 'Benefit Type',
  listRoute: AppRoutes.employeeBenefits,
  detailsRoute: AppRoutes.employeeBenefitDetails,
  modelHistoryEndpoint: ApiEndpoints.employeeBenefitModelHistory,
  icon: Icons.card_giftcard_rounded,
  typeIcon: Icons.redeem_rounded,
  searchHint: 'Search by employee ID, name or benefit...',
  bulkIntro: 'Assign benefits to employees of ',
);

/// Employee Benefits (`employee-allowances`): the allowances each employee
/// carries. The screen is the shared [EmployeePayItemsScreen]; this names its
/// provider and bulk upload repository.
class EmployeeBenefitsScreen extends StatelessWidget {
  const EmployeeBenefitsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return EmployeePayItemsScreen<EmployeeBenefitsProvider>(
      config: employeeBenefitsConfig,
      bulkRepositoryOf: (context) =>
          context.read<EmployeeBenefitBulkRepository>(),
    );
  }
}

/// One employee benefit, opened from the list with the id and the list's
/// company ([EmployeePayItemDetailsArgs]).
class EmployeeBenefitDetailsScreen extends StatelessWidget {
  final EmployeePayItemDetailsArgs args;

  const EmployeeBenefitDetailsScreen({super.key, required this.args});

  @override
  Widget build(BuildContext context) {
    return EmployeePayItemDetailsScreen<
      EmployeeBenefitDetailsProvider,
      EmployeeBenefitsProvider
    >(config: employeeBenefitsConfig, args: args);
  }
}
