import 'package:material_ui/material_ui.dart';

import '../../../theme/app_status_colors.dart';
import '../../../models/offboarding/termination_models.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/text_item_display_widgets.dart';
import '../../../widgets/layout/master_detail_layout.dart';
import 'offboarding_widgets.dart';

/// List card for one termination: its type and status, the employee, the reason,
/// who initiated it and the dates that matter (initiated, last working day,
/// effective). The menu holds "View History" when the user may see it.
class TerminationListCard extends StatelessWidget {
  final TerminationListItemModel termination;
  final Map<String, String>? statusLabels;
  final VoidCallback onTap;
  final VoidCallback? onViewHistory;

  const TerminationListCard({
    super.key,
    required this.termination,
    required this.onTap,
    this.statusLabels,
    this.onViewHistory,
    this.selected = false,
  });

  /// Open in the details pane beside the list.
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final hasActions = onViewHistory != null;
    final employee = termination.employee;
    return Semantics(
      selected: selected,
      child: InkWell(
        onTap: onTap,
        child: Card(
          shape: MasterDetailLayout.selectedCardShape(context, selected),
          margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 0, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(
                          top: 10,
                          right: hasActions ? 4 : 10,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 4,
                          children: [
                            SizedBox(
                              width: double.infinity,
                              child: Wrap(
                                spacing: 12,
                                runSpacing: 4,
                                alignment: WrapAlignment.spaceBetween,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  GenericChip(
                                    label: termination.typeLabel.isEmpty
                                        ? 'Termination #${termination.id}'
                                        : termination.typeLabel,
                                    color: AppTheme.secondaryColor,
                                  ),
                                  OffboardingStatusChip(
                                    status: termination.status,
                                    display: termination.statusDisplay,
                                    labels: statusLabels,
                                  ),
                                ],
                              ),
                            ),
                            if (employee.fullName.isNotEmpty)
                              Text(
                                employee.displayName,
                                style: textTheme.bodySmall?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            if (employee.department.isNotEmpty ||
                                employee.designation.isNotEmpty)
                              Text(
                                [
                                  employee.designation,
                                  employee.department,
                                ].where((part) => part.isNotEmpty).join(' • '),
                                style: textTheme.labelLarge,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                          ],
                        ),
                      ),
                    ),
                    if (onViewHistory != null)
                      PopupMenuButton<void>(
                        padding: EdgeInsets.zero,
                        itemBuilder: (context) => [
                          PopupMenuItem(
                            onTap: onViewHistory,
                            child: const Text('View History'),
                          ),
                        ],
                      ),
                  ],
                ),
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(right: 10),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: ShapeDecoration(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    color: context.statusColors.fill(StatusTone.neutral),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      TitleValueText(
                        title: 'Reason:',
                        value: offboardingOrDash(termination.reasonLabel),
                        style: textTheme.labelLarge,
                      ),
                      TitleValueText(
                        title: 'Initiated By:',
                        value: offboardingOrDash(termination.initiatedByLabel),
                        style: textTheme.labelLarge,
                      ),
                      Wrap(
                        spacing: 24,
                        runSpacing: 2,
                        children: [
                          TitleValueText(
                            title: 'Initiated:',
                            value: formatOffboardingDate(
                              termination.initiationDate,
                            ),
                            style: textTheme.labelLarge,
                          ),
                          TitleValueText(
                            title: 'Last Day:',
                            value: formatOffboardingDate(
                              termination.lastWorkingDay,
                            ),
                            style: textTheme.labelLarge,
                          ),
                        ],
                      ),
                      Wrap(
                        spacing: 24,
                        runSpacing: 2,
                        children: [
                          TitleValueText(
                            title: 'Effective:',
                            value: formatOffboardingDate(
                              termination.effectiveDate,
                            ),
                            style: textTheme.labelLarge,
                          ),
                          TitleValueText(
                            title: 'Notice Policy:',
                            value: offboardingOrDash(
                              termination.noticePeriodTypeDisplay,
                            ),
                            style: textTheme.labelLarge,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
