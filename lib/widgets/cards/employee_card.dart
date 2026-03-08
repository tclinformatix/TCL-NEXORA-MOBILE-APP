import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:nexora/providers/employeeProviders/employee_provider.dart';
import 'package:provider/provider.dart';
import '../../models/employee_model.dart';
import '../../theme/app_theme.dart';
import '../dialogs/employee_attendance_reports_dialog.dart';

class EmployeeCard extends StatelessWidget {
  final EmployeeModel employee;
  final int? actionButtonCount;
  final BuildContext? context;

  const EmployeeCard({super.key, required this.context, required this.employee, this.actionButtonCount = 3});

  List<EmployeeCardAction> getActions(EmployeeModel employee) {

    return [
      if (context!.select<EmployeeProvider, bool>((p) => p.hasExportPermission))...[
        EmployeeCardAction(
          icon: Icons.visibility_outlined,
          color: Colors.white,
          label: 'View Employee',
          onPressed: (context) {},
        ),
      ],

      if (context!.select<EmployeeProvider, bool>((p) => p.hasEditPermission))...[
        EmployeeCardAction(
          icon: Icons.edit_document,
          color: AppTheme.primaryColor,
          label: 'Edit Employee',
          onPressed: (context) {},
        ),
      ],

      if (context!.select<EmployeeProvider, bool>((p) => p.hasViewPermission))...[
        EmployeeCardAction(
          icon: Icons.analytics_outlined,
          color: Colors.cyan,
          label: 'Attendance Reports',
          onPressed: (context) => showDialog(
            useSafeArea: true,
            context: context,
            builder: (context) => EmployeeAttendanceReportsDialog(employee: employee,),
          ),
        ),
      ],

      if (context!.select<EmployeeProvider, bool>((p) => p.hasExportPermission))...[
        EmployeeCardAction(
          icon: Icons.upload_file_outlined,
          color: Colors.cyan,
          label: 'Export Payroll Statement',
          onPressed: (context) {},
        ),
      ],

      if (context!.select<EmployeeProvider, bool>((p) => p.hasCreatePermission))...[
        EmployeeCardAction(
          icon: Icons.person_add,
          color: Colors.orange,
          label: 'Create User Account',
          onPressed: (context) {},
        ),
      ],

      if (context!.select<EmployeeProvider, bool>((p) => p.hasDeletePermission))...[
        EmployeeCardAction(
          icon: Icons.delete_rounded,
          color: AppTheme.dangerColor,
          label: 'Delete Employee',
          onPressed: (context) {},
        ),
      ],

    ];
  }

  @override
  Widget build(BuildContext context) {
    final status = (employee.status ?? '').trim();
    final statusText = status.isEmpty ? 'N/A' : status;

    return InkWell(
      onTap: () {},
      child: Card(
        elevation: 0,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
          )
        ),
        margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 16),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Column(
                    children: [
                      CircleAvatar(
                        radius: 22,
                        child: employee.photoUrl != null ?
                        CachedNetworkImage(
                          imageUrl: employee.photoUrl!,
                          placeholder: (context, url) => const CircularProgressIndicator(),
                          errorWidget: (context, url, error) {
                            return Text(
                              employee.initials.isEmpty ? 'E' : employee.initials,
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600
                              ),
                            );
                          },
                        ) :
                        Text(
                          employee.initials.isEmpty ? 'E' : employee.initials,
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                // mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    employee.fullName ??
                                        [employee.firstName, employee.middleName, employee.lastName]
                                            .where((e) => e != null && e.isNotEmpty)
                                            .join(' ').trim(),
                                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                        fontWeight: FontWeight.w600
                                    ),
                                  ),

                                  Text(
                                    employee.designationName ?? 'N/A',
                                    style: Theme.of(context).textTheme.labelLarge,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 4),


                            PopupMenuButton(
                              style: IconButton.styleFrom(visualDensity: VisualDensity.compact, shape: const CircleBorder(),),
                              position: PopupMenuPosition.under,
                              offset: const Offset(0, 6),
                              tooltip: 'More',
                              itemBuilder: (context) => getActions(employee).map((e) {
                                return PopupMenuItem(
                                  onTap: () {
                                    e.onPressed(context);
                                  },
                                  child: ListTile(
                                    leading: Icon(e.icon),
                                    title: Text(e.label),
                                  ),
                                );
                              }).toList(),
                            ),
                          ],
                        ),
                        _IdStatusChip(id: employee.employeeId, status: statusText),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest.withAlpha(150),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          InfoRow(
                            icon: Icons.account_tree_rounded,
                            value: employee.departmentName != null && employee.departmentName!.isNotEmpty ?
                            employee.departmentName! : "N/A",
                          ),
                          const SizedBox(height: 2),
                          InfoRow(
                            icon: Icons.phone,
                            value: employee.contactNumber != null && employee.contactNumber!.isNotEmpty ?
                                    employee.contactNumber! : "N/A",
                          ),
                          const SizedBox(height: 2),
                          InfoRow(
                            icon: Icons.email_rounded,
                            value: employee.email != null && employee.email!.isNotEmpty ?
                            employee.email! : "N/A",
                          ),
                          const SizedBox(height: 2),
                          InfoRow(
                            icon: Icons.location_on_rounded,
                            value: employee.workingLocationName != null && employee.workingLocationName!.isNotEmpty ?
                            employee.workingLocationName! : "N/A",)
                        ],
                      ),
                    ),

                    Tooltip(
                      message: 'View Employee',
                      triggerMode: TooltipTriggerMode.longPress,
                      child: CircleAvatar(
                        backgroundColor: Colors.grey.withAlpha(40),
                        child: const Icon(Icons.arrow_forward_ios_rounded),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 6),

              // Align(
              //   alignment: AlignmentDirectional.centerEnd,
              //   child: Wrap(
              //     alignment: WrapAlignment.end,
              //     runAlignment: WrapAlignment.end,
              //     crossAxisAlignment: WrapCrossAlignment.center,
              //     spacing: 8,
              //     runSpacing: 6,
              //     children: [
              //       ...actions.take(actionButtonCount ?? actions.length).map((e) {
              //         return IconButton.filled(
              //           onPressed: e.onPressed,
              //           style: IconButton.styleFrom(
              //             backgroundColor: e.color.withAlpha(30),
              //             foregroundColor: e.color,
              //             shape: const CircleBorder(),
              //           ),
              //           tooltip: e.label,
              //           visualDensity: VisualDensity.comfortable,
              //           icon: Icon(e.icon,),
              //         );
              //       }).toList(),
              //
              //       if(actionButtonCount != null && actionButtonCount! < actions.length)...[
              //         PopupMenuButton(
              //           style: IconButton.styleFrom(visualDensity: VisualDensity.comfortable, shape: const CircleBorder(),),
              //           position: PopupMenuPosition.under,
              //           tooltip: 'More',
              //           itemBuilder: (context) => actions.skip(actionButtonCount!).map((e) {
              //             return PopupMenuItem(
              //               onTap: e.onPressed,
              //               child: ListTile(
              //                 leading: Icon(e.icon),
              //                 title: Text(e.label),
              //               ),
              //             );
              //           }).toList(),
              //         ),
              //       ],
              //     ],
              //   ),
              // )
            ],
          ),
        ),
      ),
    );
  }
}

class EmployeeCardAction {
  final IconData icon;
  final Color color;
  final String label;
  final void Function(BuildContext context) onPressed;

  const EmployeeCardAction({
    required this.icon,
    required this.color,
    required this.label,
    required this.onPressed,
  });
}

class InfoRow extends StatelessWidget {
  final IconData icon;
  final String value;

  const InfoRow({
    super.key,
    required this.icon,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 15,),
          const SizedBox(width: 6),
          Flexible(child: Text(value, style: Theme.of(context).textTheme.labelLarge,)),
        ]);
  }
}

class _StatusChip extends StatelessWidget {
  final String status;

  const _StatusChip({required this.status});

  @override
  Widget build(BuildContext context) {
    Color? bg = EmployeeModel.statusColors[status];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg ?? Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        status,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(color: Colors.white),
      ),
    );
  }
}

class _IdStatusChip extends StatelessWidget {
  final String id;
  final String status;

  const _IdStatusChip({required this.id, required this.status});

  @override
  Widget build(BuildContext context) {
    Color? bg = EmployeeModel.statusColors[status];

    return Row(
      children: [
        Container(
          decoration: BoxDecoration(
            color: Colors.grey.withAlpha(127),
            borderRadius: const BorderRadius.only(topLeft: Radius.circular(5), bottomLeft: Radius.circular(5)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          child: Text(
            id,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(color: Colors.white),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: bg ?? Theme.of(context).colorScheme.surfaceContainerHighest.withAlpha(150),
            borderRadius: const BorderRadius.only(topRight: Radius.circular(5), bottomRight: Radius.circular(5)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          child: Text(
            status,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(color: Colors.white),
          ),
        ),
      ],
    );
  }
}