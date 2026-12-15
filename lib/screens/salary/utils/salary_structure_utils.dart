import 'package:material_ui/material_ui.dart';

import '../../../models/salary/salary_structure_models.dart';
import '../../../models/salary/salary_type_common_models.dart';
import '../../../theme/app_theme.dart';
import 'salary_type_utils.dart';
import '../../../utils/date_formats.dart';

/// Helpers shared by the Salary Structure screens and sheets.

/// `"৳40,000.00"`, or `"৳250.00 / hr"` for an hourly rate; `—` without a figure.
String formatSalaryStructureAmount(double? amount, {bool hourly = false}) {
  if (amount == null) return '—';
  final text = formatSalaryTypeAmount(amount);
  return hourly ? '$text / hr' : text;
}

String formatSalaryStructureDate(DateTime? date) {
  if (date == null) return '—';
  return dateFormat('dd MMM yyyy').format(date);
}

/// The salary type's label from [choices] (the utils list), falling back to the
/// built-in names so a row still reads before utils has answered.
String salaryStructureTypeLabel(
  String salaryType, {
  List<SalaryTypeChoice> choices = defaultSalaryStructureTypes,
}) {
  final known = salaryTypeChoiceLabel(choices, salaryType);
  if (known != salaryType) return known;
  return isHourlySalaryType(salaryType) ? 'Hourly Rate' : 'Base Salary';
}

Color salaryStructureTypeColor(bool hourly) =>
    hourly ? Colors.orange : AppTheme.primaryColor;

/// What a structure pays, labelled by its type: `"Base Salary"` / `"Hourly
/// Rate"` for the field and the figure for the value.
String salaryStructureAmountLabel(bool hourly) =>
    hourly ? 'Hourly Rate' : 'Base Salary';

/// Whether a base salary sits inside its grade's range, the way the backend
/// checks it. An hourly rate is checked server-side only (the month depends on
/// the company's working hours).
String? validateBaseSalaryAgainstGrade(
  double salary,
  SalaryStructureGradeOption? grade,
) {
  if (grade == null) return null;
  if (salary < grade.minSalary || salary > grade.maxSalary) {
    return 'Base salary must be within ${formatSalaryTypeAmount(grade.minSalary)}'
        ' and ${formatSalaryTypeAmount(grade.maxSalary)}, the range of '
        '${grade.label}';
  }
  return null;
}

/// `"5 employees"` / `"1 employee"`.
String salaryStructureCountLabel(int count, String noun) =>
    '$count $noun${count == 1 ? '' : 's'}';

/// A centred message for a sheet with nothing to show, with a retry when the
/// failure can be retried.
class SalaryStructureSheetMessage extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;

  const SalaryStructureSheetMessage({
    super.key,
    required this.message,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 320,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 12,
          children: [
            Text(message, textAlign: TextAlign.center),
            if (onRetry != null)
              OutlinedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Try again'),
              ),
          ],
        ),
      ),
    );
  }
}
