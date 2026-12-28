import 'package:material_ui/material_ui.dart';

import '../../../models/salaryAppraisal/salary_appraisal_record_models.dart';
import '../../../models/salary/salary_type_common_models.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/text_item_display_widgets.dart';
import '../../salary/utils/salary_type_utils.dart';
import 'salary_increment_utils.dart';

/// Helpers shared by the Employee Promotion and Appraisals and Automated
/// Salary Appraisals screens, sheets and cards.

Color salaryAppraisalTypeColor(String type) => switch (type.toLowerCase()) {
  salaryAppraisalIncrement => Colors.green,
  salaryAppraisalDecrement => AppTheme.dangerColor,
  // The salary stays (a promotion or demotion on the same pay).
  salaryAppraisalNoChange => Colors.blueGrey,
  _ => Colors.grey,
};

IconData salaryAppraisalTypeIcon(String type) => switch (type.toLowerCase()) {
  salaryAppraisalIncrement => Icons.trending_up_rounded,
  salaryAppraisalDecrement => Icons.trending_down_rounded,
  _ => Icons.sync_alt_rounded,
};

/// Pending is waiting on HR, approved is done, rejected is closed.
Color salaryAppraisalApprovalColor(String status) =>
    switch (status.toLowerCase()) {
      'pending' => Colors.orange,
      'approved' => Colors.green,
      'rejected' => AppTheme.dangerColor,
      _ => Colors.grey,
    };

/// The colour of one of [hrSalaryAppraisalStatuses]. Applied is on the
/// employee's record; scheduled is waiting for its effective date.
Color hrSalaryAppraisalStatusColor(String? status) => switch (status) {
  hrSalaryAppraisalApplied => Colors.green,
  hrSalaryAppraisalScheduled => Colors.blueGrey,
  _ => salaryAppraisalApprovalColor(status ?? ''),
};

/// "—" for no status.
String hrSalaryAppraisalStatusLabel(String? status) {
  if (status == null) return '—';
  return salaryTypeChoiceLabel(hrSalaryAppraisalStatuses, status);
}

/// The label of an approval status from [choices] (the utils list), falling
/// back to the built-in names so a row still reads before utils has answered.
String salaryAppraisalApprovalLabel(
  String status, {
  List<SalaryTypeChoice> choices = defaultSalaryAppraisalApprovalStatuses,
}) {
  final known = salaryTypeChoiceLabel(choices, status);
  if (known != status) return known;
  return salaryTypeChoiceLabel(defaultSalaryAppraisalApprovalStatuses, status);
}

/// `"+10%"` for an increment, `"-5%"` for a decrement.
String formatAppraisalChange(double value, {required bool decrement}) =>
    '${decrement ? '-' : '+'}${formatSalaryTypePercentage(value)}';

/// `"+৳4,000.00"` / `"-৳4,000.00"`: the money a salary moves by.
String formatAppraisalChangeAmount(double value, {required bool decrement}) =>
    '${decrement ? '-' : '+'}${formatIncrementAmount(value)}';

/// The empty list: "nothing here" or, when a filter or the search is what
/// emptied it, "no results", with an optional [action] (create an appraisal).
class SalaryAppraisalEmptySliver extends StatelessWidget {
  final bool filtered;
  final String emptyMessage;
  final Widget? action;

  const SalaryAppraisalEmptySliver({
    super.key,
    required this.filtered,
    required this.emptyMessage,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                filtered
                    ? Icons.search_off_rounded
                    : Icons.price_change_rounded,
                size: 60,
              ),
              const SizedBox(height: 12),
              Text(
                filtered ? 'No Results Found' : 'No Salary Appraisals',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                filtered
                    ? 'Try adjusting your search or filters.'
                    : emptyMessage,
                style: theme.textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              if (!filtered && action != null) ...[
                const SizedBox(height: 16),
                action!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// One salary appraisal in a list: whose it is, what it does to the salary and
/// when it applies. HR's own show where their approval stands (and, once
/// approved, whether they are applied or scheduled); [automated] shows the
/// approval status the policy's appraisals wait on instead.
/// "Engineer → Senior Engineer", or null when the appraisal moves nobody.
String? _designationMove(SalaryAppraisalListItem record) {
  final next = record.finalDesignationTitle?.trim() ?? '';
  final current = record.currentDesignationTitle?.trim() ?? '';
  if (next.isEmpty || next == current) return null;
  return '${current.isEmpty ? '—' : current} → $next';
}

class SalaryAppraisalListCard extends StatelessWidget {
  final SalaryAppraisalListItem record;
  final List<SalaryTypeChoice> approvalStatuses;
  final bool automated;
  final VoidCallback? onTap;

  /// The menu's "View History"; absent (so is the menu) when null.
  final VoidCallback? onViewHistory;

  const SalaryAppraisalListCard({
    super.key,
    required this.record,
    this.approvalStatuses = defaultSalaryAppraisalApprovalStatuses,
    this.automated = false,
    this.onTap,
    this.onViewHistory,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final chipFontSize = theme.textTheme.labelLarge?.fontSize;
    final hasMenu = onViewHistory != null;
    final employee = record.employee;
    final typeColor = salaryAppraisalTypeColor(record.appraisalType);
    final statusLabel = automated
        ? salaryAppraisalApprovalLabel(
            record.approvalStatus,
            choices: approvalStatuses,
          )
        : hrSalaryAppraisalStatusLabel(
            record.signatoryStatus ?? record.workflowStatus,
          );
    final statusColor = automated
        ? salaryAppraisalApprovalColor(record.approvalStatus)
        : hrSalaryAppraisalStatusColor(
            record.signatoryStatus ?? record.workflowStatus,
          );

    return InkWell(
      onTap: onTap,
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Padding(
          padding: EdgeInsets.fromLTRB(8, hasMenu ? 0 : 8, hasMenu ? 0 : 8, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(top: hasMenu ? 8 : 0, right: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        spacing: 2,
                        children: [
                          SizedBox(
                            width: double.infinity,
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 2,
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                GenericChip(
                                  label: employee?.employeeId.isNotEmpty == true
                                      ? employee!.employeeId
                                      : 'Appraisal #${record.id}',
                                  color: AppTheme.secondaryColor,
                                  fontSize: chipFontSize,
                                ),
                                SolidColorChip(
                                  label: statusLabel,
                                  color: statusColor,
                                  fontSize: chipFontSize,
                                ),
                              ],
                            ),
                          ),
                          Text(
                            employee?.displayName ?? 'Appraisal #${record.id}',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (hasMenu)
                    PopupMenuButton(
                      itemBuilder: (context) => [
                        PopupMenuItem(
                          onTap: onViewHistory,
                          child: const Text('View History'),
                        ),
                      ],
                    ),
                ],
              ),

              if (employee != null)
                Text(
                  [
                    employee.designation,
                    employee.department,
                  ].where((e) => e.isNotEmpty).join(' • '),
                  style: theme.textTheme.labelLarge,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),

              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(right: 8, top: 2, bottom: 2),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: ShapeDecoration(
                  color: Colors.blueGrey.withAlpha(40),
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: Wrap(
                  spacing: 30,
                  children: [
                    TitleValueText(
                      title: 'Change:',
                      value: formatAppraisalChange(
                        record.changeBy,
                        decrement: record.isDecrement,
                      ),
                      style: theme.textTheme.labelLarge,
                    ),
                    TitleValueText(
                      title: 'Salary:',
                      value:
                          '${formatIncrementAmount(record.currentSalary)}'
                          ' → ${formatIncrementAmount(record.finalSalary)}',
                      style: theme.textTheme.labelLarge,
                    ),
                    TitleValueText(
                      title: 'Effective:',
                      value: formatIncrementPeriod(
                        record.effectiveFrom,
                        record.effectiveTo,
                      ),
                      style: theme.textTheme.labelLarge,
                    ),
                  ],
                ),
              ),

              if (_designationMove(record) != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4, right: 8),
                  child: TitleValueText(
                    title: 'Designation:',
                    value: _designationMove(record)!,
                    style: theme.textTheme.labelLarge,
                  ),
                ),

              Padding(
                padding: const EdgeInsets.only(top: 4, right: 8),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    // A promotion or demotion says what changes beyond the pay.
                    if (salaryActionChangesDesignation(record.actionType))
                      GenericChip(
                        label: record.actionTypeDisplay,
                        color: Colors.indigo,
                        fontSize: chipFontSize,
                      ),
                    GenericChip(
                      label: record.appraisalTypeDisplay.isEmpty
                          ? 'Appraisal'
                          : record.appraisalTypeDisplay,
                      color: typeColor,
                      fontSize: chipFontSize,
                    ),
                    // Where the top chip is the approval, whether it is on the
                    // record is a second fact.
                    if (!automated &&
                        record.signatoryStatus != null &&
                        record.workflowStatus != null)
                      GenericChip(
                        label: hrSalaryAppraisalStatusLabel(
                          record.workflowStatus,
                        ),
                        color: hrSalaryAppraisalStatusColor(
                          record.workflowStatus,
                        ),
                        fontSize: chipFontSize,
                      ),
                    if (automated && record.isApplied)
                      GenericChip(
                        label: 'Applied',
                        color: Colors.green,
                        fontSize: chipFontSize,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
