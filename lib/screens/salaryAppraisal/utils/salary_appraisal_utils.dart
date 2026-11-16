import 'package:material_ui/material_ui.dart';

import '../../../models/salary/bonus_record_models.dart'
    show BonusEmployeeOption;
import '../../../widgets/general/chips.dart';
import '../../salary/utils/salary_type_utils.dart';

/// Helpers shared by the Salary Appraisal screens and sheets.

/// `"5%"` / `"7.5%"`: a policy keeps at most two decimals, trailing zeros
/// dropped.
String formatAppraisalPercentage(double value) =>
    formatSalaryTypePercentage(value);

/// `"+10%"`: an increment is always a rise.
String formatAppraisalIncrement(double value) =>
    '+${formatSalaryTypePercentage(value)}';

/// `"1 July"`: the day and month a yearly run happens on.
String formatAppraisalSchedule(int day, String monthName) => '$day $monthName';

/// An employee in a picker's option list: name and code, then designation and
/// department.
class SalaryAppraisalEmployeeOptionRow extends StatelessWidget {
  final BonusEmployeeOption employee;

  const SalaryAppraisalEmployeeOptionRow({super.key, required this.employee});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final subtitle = [
      employee.designationName,
      employee.departmentName,
    ].where((e) => e != null && e.isNotEmpty).join(' • ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 6,
          children: [
            Text(
              employee.fullName.isEmpty
                  ? employee.employeeId
                  : employee.fullName,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            GenericChip(
              label: employee.employeeId,
              color: Colors.grey,
              fontSize: theme.textTheme.labelMedium?.fontSize,
            ),
          ],
        ),
        if (subtitle.isNotEmpty)
          Text(
            subtitle,
            style: theme.textTheme.labelLarge,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
      ],
    );
  }
}
