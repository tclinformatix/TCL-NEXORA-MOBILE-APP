import '../../../models/employee/employee_common_models.dart';
import '../../../models/salary/salary_type_common_models.dart';

/// Helpers shared by the Employee Salary Structure screens and sheet. Money, the
/// salary type and the status chip reuse `salary_structure_utils.dart` and
/// `salary_type_utils.dart` of the Salary screens.

/// The status filter: an active assignment is the one in force.
const List<SalaryTypeFlagOption> employeeSalaryStatusOptions = [
  SalaryTypeFlagOption(true, 'Active'),
  SalaryTypeFlagOption(false, 'Inactive'),
];

/// `"12 Mar 2025 – Present"` for an open assignment, else the closing date.
String employeeSalaryPeriodLabel(DateTime? from, DateTime? to) {
  final end = to == null ? 'Present' : formatEmployeeDate(to);
  return '${formatEmployeeDate(from)} – $end';
}
