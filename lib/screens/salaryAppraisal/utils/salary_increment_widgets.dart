import 'package:material_ui/material_ui.dart';

import '../../../models/salaryAppraisal/salary_increment_models.dart';
import '../../../models/salary/salary_type_common_models.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/text_item_display_widgets.dart';
import 'salary_increment_utils.dart';
import '../../salary/utils/salary_structure_utils.dart';

/// A centred message that fills what is left of a scroll view.
class SalaryIncrementMessageSliver extends StatelessWidget {
  final String message;

  const SalaryIncrementMessageSliver({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(message, textAlign: TextAlign.center),
        ),
      ),
    );
  }
}

/// The empty list: "nothing here" or, when a filter or the search is what
/// emptied it, "no results", with an optional [action] (create a request).
class SalaryIncrementEmptySliver extends StatelessWidget {
  final bool filtered;
  final String emptyMessage;
  final Widget? action;

  const SalaryIncrementEmptySliver({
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
                filtered ? Icons.search_off_rounded : Icons.trending_up_rounded,
                size: 60,
              ),
              const SizedBox(height: 12),
              Text(
                filtered ? 'No Results Found' : 'No Salary Increment Requests',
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

/// One salary increment request in a list: its status and increment, the
/// salary it takes from and to, and when it applies. Used by both Employee
/// Salary Increment Management (HR: [showEmployee] names whose request it is,
/// and the menu offers the record's audit history) and My Salary Increment
/// Requests.
class SalaryIncrementListCard extends StatelessWidget {
  final SalaryIncrementListItem request;
  final List<SalaryTypeChoice> statuses;

  /// HR sees every employee's requests, so the card names the employee.
  final bool showEmployee;
  final VoidCallback? onTap;

  /// The menu's "View History"; absent (so is the menu) when null.
  final VoidCallback? onViewHistory;

  const SalaryIncrementListCard({
    super.key,
    required this.request,
    this.statuses = defaultSalaryIncrementStatuses,
    this.showEmployee = false,
    this.onTap,
    this.onViewHistory,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final chipFontSize = theme.textTheme.labelLarge?.fontSize;
    final hasMenu = onViewHistory != null;
    final employee = request.employee;
    final statusColor = salaryIncrementStatusColor(request.status);

    return InkWell(
      onTap: onTap,
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Padding(
          padding: EdgeInsets.fromLTRB(8, hasMenu ? 0 : 8, hasMenu ? 0 : 8, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            // spacing: 2,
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
                                  label: showEmployee && employee != null
                                      ? employee.employeeId
                                      : 'Request #${request.id}',
                                  color: AppTheme.secondaryColor,
                                  fontSize: chipFontSize,
                                ),
                                SolidColorChip(
                                  label: salaryIncrementStatusLabel(
                                    request.status,
                                    choices: statuses,
                                  ),
                                  color: statusColor,
                                  fontSize: chipFontSize,
                                ),
                              ],
                            ),
                          ),
                          Text(
                            showEmployee && employee != null
                                ? employee.displayName
                                : '${formatIncrementPercentage(request.incrementPercentage)} increment',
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

              if (showEmployee && employee != null)...[
                Text(
                  [
                    employee.designation,
                    employee.department,
                  ].where((e) => e.isNotEmpty).join(' • '),
                  style: theme.textTheme.labelLarge,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],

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
                  // runSpacing: 2,
                  children: [
                    if (showEmployee)
                      TitleValueText(
                        title: 'Increment:',
                        value: formatIncrementPercentage(
                          request.incrementPercentage,
                        ),
                        style: theme.textTheme.labelLarge,
                      ),
                    TitleValueText(
                      title: 'Salary:',
                      value:
                          '${formatIncrementAmount(request.currentSalary)}'
                          ' → ${formatIncrementAmount(request.finalSalary)}',
                      style: theme.textTheme.labelLarge,
                    ),
                    TitleValueText(
                      title: 'Effective:',
                      value: formatSalaryStructureDate(request.effectiveFrom),
                      style: theme.textTheme.labelLarge,
                    ),
                  ],
                ),
              ),

              Padding(
                padding: const EdgeInsets.only(top: 4, right: 8),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    GenericChip(
                      label: request.isApplied ? 'Applied' : 'Not applied',
                      color: request.isApplied ? Colors.green : Colors.grey,
                      fontSize: chipFontSize,
                    ),
                    if (request.createdByHr)
                      GenericChip(
                        label: 'Raised by HR',
                        color: Colors.indigo,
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
