import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/providers/attendanceProviders/attendance_record_provider.dart';
import 'package:nexora/providers/employeeProviders/employees_provider.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:provider/provider.dart';

import '../../repositories/attendanceRepositories/attendance_record_repository.dart';
import '../../utils/common_primitives.dart';

/// Whose attendance report is built: the employee and the company they are
/// listed under (the report endpoints are scoped on both).
class AttendanceReportTarget {
  final String employeeId;
  final String fullName;
  final int? companyId;

  const AttendanceReportTarget({
    required this.employeeId,
    required this.fullName,
    required this.companyId,
  });
}

class EmployeeAttendanceReportsDialog extends StatelessWidget {
  final AttendanceReportTarget employee;
  const EmployeeAttendanceReportsDialog({super.key, required this.employee});

  @override
  Widget build(BuildContext context) {
    return Consumer<AttendanceRecordProvider>(
      builder: (context, attendanceRecordProvider, child) {
        return Dialog(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text("Attendance Reports", style: Theme.of(context).textTheme.bodyLarge,)),

                    IconButton(
                      onPressed: () {
                        Navigator.pop(context);
                      },
                      icon: const Icon(Icons.close),
                    )
                  ],
                ),

                const SizedBox(height: 16,),

                ListTile(
                  onTap: () {
                    showModalBottomSheet(
                      // useSafeArea: true,
                      isScrollControlled: true,
                      context: context,
                      requestFocus: false,
                      builder: (context) => AttendanceTypeMenu(employee: employee,),
                    );
                  },
                  leading: const Icon(Icons.calendar_month_rounded),
                  title: const Text("View Reports"),
                  titleTextStyle: Theme.of(context).textTheme.bodySmall,
                ),

                const Divider(height: 30,),

                Text("Quick Exports", style: Theme.of(context).textTheme.bodyLarge,),

                const SizedBox(height: 16,),

                attendanceRecordProvider.attendanceReportStatus == DataUiStatus.loading ?
                const Center(child: CircularProgressIndicator()) :
                Row(
                  children: [
                    Expanded(child: _SquareButton(
                      icon: Icons.insert_drive_file_rounded,
                      label: "Today's PDF",
                      onPressed: () {
                        attendanceRecordProvider.setAttendanceReportCompanyId(employee.companyId);
                        attendanceRecordProvider.setAttendanceReportEmployeeId(employee.employeeId);
                        attendanceRecordProvider.setAttendanceReportDate(DateTime.now().toLocal());
                        attendanceRecordProvider.downloadAttendanceReport(AttendanceRecordType.dailyPdf);
                      },
                    )),
                    if (context.select<EmployeesProvider, bool>((p) => p.hasExcelExportPermission))...[
                      const SizedBox(width: 16,),
                      Expanded(child: _SquareButton(
                        icon: Icons.table_chart,
                        label: "Monthly Excel",
                        onPressed: () {
                          attendanceRecordProvider.setAttendanceReportCompanyId(employee.companyId);
                          attendanceRecordProvider.setAttendanceReportEmployeeId(employee.employeeId);
                          attendanceRecordProvider.setAttendanceReportDate(DateTime.now().toLocal());
                          attendanceRecordProvider.downloadAttendanceReport(AttendanceRecordType.monthlyExcel);
                        },
                      )),
                    ],
                  ],
                )
              ],
            ),
          ),
        );
      }
    );
  }
}

class AttendanceTypeMenu extends StatelessWidget {
  final AttendanceReportTarget employee;
  const AttendanceTypeMenu({super.key, required this.employee});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 16),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppBar(
                actionsPadding: EdgeInsets.zero,
                shape: Border(bottom: BorderSide(color: Theme.of(context).dividerColor)),
                leading: const Icon(Icons.calendar_month_rounded),
                leadingWidth: 20,
                title: const Text("Select Attendance Report Type", maxLines: 2,),
                titleTextStyle: Theme.of(context).textTheme.bodyMedium,
                backgroundColor: Colors.transparent,
                actions: [
                  IconButton(
                    onPressed: () {
                      Navigator.pop(context);
                    },
                    icon: const Icon(Icons.close),
                  )
                ]
              ),
                
              Column(
                children: [
                  const SizedBox(height: 8,),

                  const Icon(
                    CupertinoIcons.person_crop_circle_badge_checkmark,
                    size: 60,
                    color: AppTheme.primaryColor,
                  ),

                  const SizedBox(height: 16,),

                  Text("Employee: ${employee.fullName}", style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600
                  )),

                  const SizedBox(height: 8,),

                  Text(
                    "Choose the type of attendance report you want to view",
                    style: Theme.of(context).textTheme.bodySmall,
                    textAlign: TextAlign.center,
                  ),

                  const SizedBox(height: 16,),

                  GridView(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 16,
                      mainAxisSpacing: 16,
                    ),
                    children: [
                      ReportTypeSelectorCard(
                        icon: Icons.calendar_today_outlined,
                        color: AppTheme.primaryColor,
                        title: "Daily Report",
                        subtitle: "View today's attendance details",
                        onPressed: () {},
                      ),
                      ReportTypeSelectorCard(
                        icon: Icons.calendar_view_week_outlined,
                        color: Colors.orange,
                        title: "Weekly Report",
                        subtitle: "View current week summary",
                        onPressed: () {},
                      ),
                      ReportTypeSelectorCard(
                        icon: Icons.calendar_month_outlined,
                        color: AppTheme.primaryColor,
                        title: "Monthly Report",
                        subtitle: "View current month report",
                        onPressed: () {},
                      ),
                      ReportTypeSelectorCard(
                        icon: Icons.edit_calendar_outlined,
                        color: Colors.cyan,
                        title: "Custom Range",
                        subtitle: "Export custom date range",
                        onPressed: () {},
                      ),
                    ],
                  ),

                ],
              )
            ],
                
          ),
        ),
      ),
    );
  }
}

class ReportTypeSelectorCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final void Function() onPressed;

  const ReportTypeSelectorCard({
    super.key,
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return GridTile(
      child: InkWell(
        customBorder: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        onTap: onPressed,
        child: Container(
          decoration: ShapeDecoration(
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: Theme.of(context).dividerColor, strokeAlign: BorderSide.strokeAlignCenter),
            ),
            // color: Theme.of(context).colorScheme.surfaceContainerHighest.withAlpha(80),
          ),
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 26, color: color,),
              const SizedBox(height: 8,),
              Text(title, style: Theme.of(context).textTheme.bodyMedium,),
              const SizedBox(height: 4,),
              Text(subtitle, style: Theme.of(context).textTheme.labelLarge, textAlign: TextAlign.center,),
            ],
          ),
        ),
      ),
    );
  }
}


class _SquareButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final void Function()? onPressed;

  const _SquareButton({required this.icon, required this.label, this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      triggerMode: TooltipTriggerMode.longPress,
      child: InkWell(
        overlayColor: Theme.of(context).outlinedButtonTheme.style?.overlayColor,
        customBorder: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
        onTap: onPressed,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: ShapeDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest.withAlpha(120),
            shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 30, color: onPressed != null ? Colors.grey.withAlpha(180) : null,),
              const SizedBox(height: 8,),
              Text(label, style: Theme.of(context).textTheme.bodySmall,),
            ],
          ),
        ),
      ),
    );
  }
}

