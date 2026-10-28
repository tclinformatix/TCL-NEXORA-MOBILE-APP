import 'package:material_ui/material_ui.dart';

import '../../../models/employee/employee_common_models.dart';
import '../../../models/employee/employee_pay_item_models.dart';
import '../../../models/salary/salary_type_common_models.dart';
import '../../salary/utils/salary_type_utils.dart';

/// What differs between Employee Benefits and Employee Deductions on screen:
/// the words, the icons, the routes and the feature key. The list screen, the
/// details screen and the forms are one implementation each, driven by this.
class EmployeePayItemConfig {
  final EmployeePayItemKind kind;

  /// The permission feature key.
  final String feature;

  /// `Employee Benefits` — the screen's title.
  final String title;

  /// `Employee Benefit` — one record, as the history and the dialogs say it.
  final String modelName;

  /// `Benefit` — the short word on buttons and in messages.
  final String singular;

  /// `Benefit Type`.
  final String typeLabel;

  /// The route of the list (the sidebar entry) and of the details page.
  final String listRoute;
  final String detailsRoute;

  /// The feature's model-history endpoint (`audit-view-model`).
  final String modelHistoryEndpoint;

  final IconData icon;
  final IconData typeIcon;
  final String searchHint;

  /// The lead-in of the bulk upload sheet ("Assign benefits to employees of
  /// <company> from an Excel sheet — one row per employee benefit").
  final String bulkIntro;

  const EmployeePayItemConfig({
    required this.kind,
    required this.feature,
    required this.title,
    required this.modelName,
    required this.singular,
    required this.typeLabel,
    required this.listRoute,
    required this.detailsRoute,
    required this.modelHistoryEndpoint,
    required this.icon,
    required this.typeIcon,
    required this.searchHint,
    required this.bulkIntro,
  });

  String get lowerSingular => singular.toLowerCase();
  bool get isDeduction => kind.isDeduction;
}

/// What the details route is opened with. The details response carries only
/// names, no company id, and nothing in the form needs one on edit — but the
/// list's company is handed over anyway so the page can say which it came from.
class EmployeePayItemDetailsArgs {
  final int id;
  final int companyId;

  const EmployeePayItemDetailsArgs({required this.id, required this.companyId});
}

/// The status filter: an active record is the one in force.
const List<SalaryTypeFlagOption> employeePayItemStatusOptions = [
  SalaryTypeFlagOption(true, 'Active'),
  SalaryTypeFlagOption(false, 'Inactive'),
];

/// `"12 Mar 2025 – Present"` for an open record, else the closing date.
String employeePayItemPeriodLabel(DateTime? from, DateTime? to) {
  final end = to == null ? 'Present' : formatEmployeeDate(to);
  return '${formatEmployeeDate(from)} – $end';
}

/// An amount, or an em dash for none.
String employeePayItemAmount(double? amount) =>
    amount == null ? '—' : formatSalaryTypeAmount(amount);

/// `FIXED` → `Fixed`, `PERCENTAGE` → `Percentage`.
String employeePayItemCalculationLabel(String calculationType) {
  if (calculationType.isEmpty) return 'Fixed';
  final lower = calculationType.toLowerCase();
  return '${lower[0].toUpperCase()}${lower.substring(1)}';
}

bool employeePayItemIsPercentage(String calculationType) =>
    calculationType.toUpperCase() == 'PERCENTAGE';

/// `STATUTORY` → `Statutory`, for the category chip of a deduction.
String employeePayItemCategoryLabel(String? category) {
  if (category == null || category.isEmpty) return 'General';
  final lower = category.toLowerCase().replaceAll('_', ' ');
  return '${lower[0].toUpperCase()}${lower.substring(1)}';
}

Color employeePayItemCategoryColor(String? category) =>
    salaryTypeCategoryColor(category ?? '');

/// The typed amount of a field, or null when it is empty. NaN for text that is
/// not a number.
double? employeePayItemAmountOf(String text) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) return null;
  return double.tryParse(trimmed) ?? double.nan;
}
