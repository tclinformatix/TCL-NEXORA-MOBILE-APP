import 'package:material_ui/material_ui.dart';

import '../../../theme/app_status_colors.dart';
import '../../../models/offboarding/resignation_models.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/text_item_display_widgets.dart';
import '../../../widgets/layout/master_detail_layout.dart';
import 'offboarding_widgets.dart';

/// List card for one resignation request: the reason and status, the employee (HR
/// only), the submission date, last working day and notice policy.
///
/// Shared by My Resignation Requests (every row is the signed-in employee, so the
/// defaults suffice) and Employee Resignation Management, which sets
/// [showEmployee] to say whose resignation it is and [onViewHistory] to add a
/// "View History" popup menu.
class ResignationListCard extends StatelessWidget {
  final ResignationListItemModel resignation;
  final Map<String, String>? statusLabels;
  final VoidCallback onTap;
  final bool showEmployee;
  final VoidCallback? onViewHistory;

  const ResignationListCard({
    super.key,
    required this.resignation,
    required this.onTap,
    this.statusLabels,
    this.showEmployee = false,
    this.onViewHistory,
    this.selected = false,
  });

  /// Open in the details pane beside the list.
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final hasActions = onViewHistory != null;
    final employee = resignation.employee;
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
                                    label: resignation.reasonLabel.isEmpty
                                        ? 'Resignation #${resignation.id}'
                                        : resignation.reasonLabel,
                                    color: AppTheme.secondaryColor,
                                  ),
                                  OffboardingStatusChip(
                                    status: resignation.status,
                                    display: resignation.statusDisplay,
                                    labels: statusLabels,
                                  ),
                                ],
                              ),
                            ),
                            if (showEmployee && employee.fullName.isNotEmpty)
                              Text(
                                employee.displayName,
                                style: textTheme.bodySmall?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            if (showEmployee &&
                                (employee.department.isNotEmpty ||
                                    employee.designation.isNotEmpty))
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
                      Wrap(
                        spacing: 24,
                        runSpacing: 2,
                        children: [
                          TitleValueText(
                            title: 'Submitted:',
                            value: formatOffboardingDate(
                              resignation.submissionDate,
                            ),
                            style: textTheme.labelLarge,
                          ),
                          TitleValueText(
                            title: 'Last Day:',
                            value: formatOffboardingDate(
                              resignation.lastWorkingDay,
                            ),
                            style: textTheme.labelLarge,
                          ),
                        ],
                      ),
                      TitleValueText(
                        title: 'Notice Policy:',
                        value: offboardingOrDash(
                          resignation.noticePeriodTypeDisplay,
                        ),
                        style: textTheme.labelLarge,
                      ),
                    ],
                  ),
                ),
                if (resignation.createdByHr)
                  Align(
                    alignment: Alignment.centerRight,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: GenericChip(
                        label: 'Filed by HR',
                        color: AppStatusColors.base(StatusTone.warning),
                        labelStyle: textTheme.labelMedium?.copyWith(
                          color: context.statusColors.text(StatusTone.warning),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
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
