import 'package:material_ui/material_ui.dart';

import '../../../models/leaveManagement/employee_leave_management_models.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/text_item_display_widgets.dart';
import 'employee_leave_management_utils.dart';

/// List card for a leave request. Shared by Employee Leave Management and My
/// Leave Requests — their list items are the same shape (the latter just has
/// no working location). [onViewHistory] adds a "View History" popup menu and
/// is left null where the feature has no audit history.
class EmployeeLeaveRequestListCard extends StatelessWidget {
  final EmployeeLeaveRequestListItemModel request;
  final VoidCallback? onViewHistory;

  const EmployeeLeaveRequestListCard({
    super.key,
    required this.request,
    this.onViewHistory,
  });

  @override
  Widget build(BuildContext context) {
    final hasOptions = onViewHistory != null;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 0, 0, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(top: 10, right: hasOptions ? 0 : 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 2,
                      children: [
                        SizedBox(
                          width: double.infinity,
                          child: Wrap(
                            spacing: 12,
                            runSpacing: 6,
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              GenericChip(
                                label: request.employee.employeeId,
                                color: AppTheme.secondaryColor,
                              ),
                              SolidColorChip(
                                label: request.status,
                                color: employeeLeaveStatusColor(request.status),
                                fontSize: Theme.of(
                                  context,
                                ).textTheme.labelLarge?.fontSize,
                              ),
                            ],
                          ),
                        ),
                        Text(
                          request.employee.fullName,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(fontWeight: FontWeight.bold),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ),

                if (hasOptions)...[
                  PopupMenuButton<void>(
                    itemBuilder: (context) => [
                      if (onViewHistory != null)...[
                        PopupMenuItem(
                          onTap: onViewHistory,
                          child: const Text('View History'),
                        ),
                      ],
                    ],
                  ),
                ],

              ],
            ),
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  if (request.employee.designation.isNotEmpty ||
                      request.employee.department.isNotEmpty ||
                      request.employee.workingLocation.isNotEmpty) ...[
                    IconLeadingRow(
                      icon: Icons.badge_outlined,
                      iconAlignment: CrossAxisAlignment.start,
                      iconSize: Theme.of(
                        context,
                      ).textTheme.labelLarge?.fontSize,
                      textChild: [
                        request.employee.designation,
                        request.employee.department,
                        request.employee.workingLocation,
                      ].where((part) => part.isNotEmpty).join('  •  '),
                      textStyle: Theme.of(context).textTheme.labelLarge,
                    ),
                  ],

                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: ShapeDecoration(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      color: Colors.blueGrey.withAlpha(40),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${request.leavePolicy.leaveType}  •  '
                          '${request.leaveDays} day${request.leaveDays == 1 ? '' : 's'}',
                          style: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        TitleValueText(
                          title: 'Leave Period:',
                          value: employeeLeavePeriod(
                            request.leaveStartDate,
                            request.leaveEndDate,
                          ),
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                      ],
                    ),
                  ),

                  Text(
                    'Created ${formatEmployeeLeaveDateTime(request.createdAt)}'
                    '${request.createdBy.fullName.isEmpty ? '' : ' by ${request.createdBy.fullName}'}',
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
