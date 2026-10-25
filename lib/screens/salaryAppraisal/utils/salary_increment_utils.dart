import 'package:material_ui/material_ui.dart';

import '../../../models/salaryAppraisal/salary_increment_models.dart';
import '../../../models/salary/salary_type_common_models.dart';
import '../../../theme/app_theme.dart';
import '../../salary/utils/salary_structure_utils.dart';
import '../../salary/utils/salary_type_utils.dart';

/// Helpers shared by the Employee Salary Increment Management and My Salary
/// Increment Requests screens, sheets and cards.

/// Route arguments of a salary increment details page. The company can't be
/// read from the response, but the edit form needs it to list the designations,
/// structures, locations and departments that may be chosen.
class SalaryIncrementDetailsArgs {
  final int requestId;
  final int? companyId;

  const SalaryIncrementDetailsArgs({required this.requestId, this.companyId});
}

Color salaryIncrementStatusColor(String status) =>
    switch (status.toLowerCase()) {
      salaryIncrementDraft => Colors.blueGrey,
      salaryIncrementPending => Colors.orange,
      salaryIncrementApproved => Colors.green,
      salaryIncrementRejected => AppTheme.dangerColor,
      salaryIncrementCancelled => Colors.grey,
      _ => Colors.grey,
    };

/// The status's label from [choices] (the utils list), falling back to the
/// built-in names so a row still reads before utils has answered.
String salaryIncrementStatusLabel(
  String status, {
  List<SalaryTypeChoice> choices = defaultSalaryIncrementStatuses,
}) {
  final known = salaryTypeChoiceLabel(choices, status);
  if (known != status) return known;
  return salaryTypeChoiceLabel(defaultSalaryIncrementStatuses, status);
}

/// `"+10%"`, with at most two decimals.
String formatIncrementPercentage(double value) =>
    '+${formatSalaryTypePercentage(value)}';

/// `"৳40,000.00"`, or `"৳250.00 / hr"` for an hourly rate.
String formatIncrementAmount(double? value, {bool hourly = false}) =>
    formatSalaryStructureAmount(value, hourly: hourly);

/// `"22 Jul 2026 → 21 Jul 2027"`, `"22 Jul 2026 → open-ended"` or `—`.
String formatIncrementPeriod(DateTime? from, DateTime? to) {
  if (from == null) return '—';
  final start = formatSalaryStructureDate(from);
  return '$start → ${to == null ? 'open-ended' : formatSalaryStructureDate(to)}';
}
