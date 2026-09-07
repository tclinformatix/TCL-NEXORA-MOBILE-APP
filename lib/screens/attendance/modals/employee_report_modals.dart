import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../models/attendance/attendance_records_models.dart';
import '../../../providers/attendanceProviders/attendance_record_provider.dart';
import '../../../repositories/attendanceRepositories/attendance_record_repository.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/color_resolver.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../../../widgets/general/text_item_display_widgets.dart';
import '../widgets/analytics_kpi_tile.dart';
import 'export_report_modals.dart';

class EmployeeReportTypeModal extends StatelessWidget {
  final AttendanceRecordListItemModel attendanceEmployee;
  const EmployeeReportTypeModal({super.key, required this.attendanceEmployee});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AttendanceRecordProvider>();
    return ExportMainModal(
      icon: Icons.person_rounded,
      modalTitle: 'Select Report Type',
      exportModalHeader: IconTitleSubtitleObject(
        icon: Icons.person_rounded,
        color: Colors.blue,
        title: attendanceEmployee.employeeName,
        widgetSubtitle: RichText(
          text: TextSpan(
            style: Theme.of(context).textTheme.labelLarge,
            children: [
              WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                child: GenericChip(
                  label: 'ID: ${attendanceEmployee.employee}',
                  color: Colors.grey,
                ),
              ),
              if (attendanceEmployee.designation != null) ...[
                TextSpan(text: ' • ${attendanceEmployee.designation}'),
              ],
              if (attendanceEmployee.employeeDepartment != null) ...[
                TextSpan(text: ' • ${attendanceEmployee.employeeDepartment}'),
              ],
            ],
          ),
        ),
      ),
      description:
          'Choose the type of attendance report you want to view for this employee',
      exportButtons: [
        ExportTypeButton(
          uiData: IconTitleSubtitleObject(
            icon: Icons.calendar_month_rounded,
            color: Colors.blue,
            title: 'Daily Report',
            subtitle:
                'View details for ${DateFormat('EEEE, MMM dd, yyyy').format(provider.selectedDate)}',
          ),
          onTap: () async {
            await showModalBottomSheet<void>(
              context: context,
              useSafeArea: true,
              isScrollControlled: true,
              builder: (_) => EmployeeDailyReportModal(
                attendanceEmployee: attendanceEmployee,
                companyId: provider.selectedCompany!.id,
                reportDate: provider.selectedDate,
              ),
            );
          },
        ),
        ExportTypeButton(
          uiData: IconTitleSubtitleObject(
            icon: Icons.event_note,
            color: Colors.green,
            title: 'Weekly Report',
            subtitle:
                'Weekly summary containing ${DateFormat('MMM dd').format(provider.selectedDate)}',
          ),
          onTap: () async {
            await showModalBottomSheet<void>(
              context: context,
              useSafeArea: true,
              isScrollControlled: true,
              builder: (_) => EmployeePeriodReportModal(
                attendanceEmployee: attendanceEmployee,
                companyId: provider.selectedCompany!.id,
                reportDate: provider.selectedDate,
                monthly: false,
              ),
            );
          },
        ),
        ExportTypeButton(
          uiData: IconTitleSubtitleObject(
            icon: Icons.calendar_month_rounded,
            color: Colors.amber,
            title: 'Monthly Report',
            subtitle:
                'Monthly report for ${DateFormat('MMMM yyyy').format(provider.selectedDate)}',
          ),
          onTap: () async {
            await showModalBottomSheet<void>(
              context: context,
              useSafeArea: true,
              isScrollControlled: true,
              builder: (_) => EmployeePeriodReportModal(
                attendanceEmployee: attendanceEmployee,
                companyId: provider.selectedCompany!.id,
                reportDate: provider.selectedDate,
                monthly: true,
              ),
            );
          },
        ),
        ExportTypeButton(
          uiData: IconTitleSubtitleObject(
            icon: Icons.history,
            color: Colors.teal,
            title: 'Custom Range',
            subtitle: 'Export custom range with PDF/Excel options',
          ),
          onTap: () async {
            await showModalBottomSheet<void>(
              context: context,
              useSafeArea: true,
              isScrollControlled: true,
              builder: (_) => EmployeeCustomRangeExportModal(
                attendanceEmployee: attendanceEmployee,
                companyId: provider.selectedCompany!.id,
                companyName: provider.selectedCompany!.name,
                initialDate: provider.selectedDate,
              ),
            );
          },
        ),
      ],
    );
  }
}

class EmployeeDailyReportModal extends StatefulWidget {
  final AttendanceRecordListItemModel attendanceEmployee;
  final int companyId;
  final DateTime reportDate;

  const EmployeeDailyReportModal({
    super.key,
    required this.attendanceEmployee,
    required this.companyId,
    required this.reportDate,
  });

  @override
  State<EmployeeDailyReportModal> createState() =>
      _EmployeeDailyReportModalState();
}

class _EmployeeDailyReportModalState extends State<EmployeeDailyReportModal> {
  late Future<EmployeeDailyReportModel> _report;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _report = context.read<AttendanceRecordProvider>().fetchEmployeeDailyReport(
      companyId: widget.companyId,
      employeeId: widget.attendanceEmployee.employee,
      date: widget.reportDate,
    );
  }

  @override
  Widget build(BuildContext context) {
    return _EmployeeReportSheet(
      title: 'Employee Daily Report',
      icon: Icons.calendar_month_rounded,
      onExport: (excel) => _downloadEmployeeReport(
        context,
        employee: widget.attendanceEmployee.employee,
        companyId: widget.companyId,
        date: widget.reportDate,
        type: excel
            ? AttendanceRecordType.dailyExcel
            : AttendanceRecordType.dailyPdf,
      ),
      child: FutureBuilder<EmployeeDailyReportModel>(
        future: _report,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return _ReportErrorView(
              error: snapshot.error.toString(),
              onRetry: () => setState(_load),
            );
          }
          final report = snapshot.requireData;
          final attendance = report.attendanceData;
          return ListView(
            padding: const EdgeInsets.symmetric(vertical: 16),
            children: [
              _EmployeeReportHeader(
                employee: report.employeeInfo,
                overview: {
                  'Date': DateFormat('MMM dd, yyyy').format(report.date),
                  'Day': report.weekday,
                  'Status': _displayStatus(attendance.status),
                },
                status: attendance.status,
              ),
              const SizedBox(height: 16),
              _ReportSection(
                title: 'Daily Attendance Details',
                child: Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    _ReportInfoCard(
                      label: 'Check In',
                      value: attendance.clockIn,
                      detail: attendance.checkInLocation,
                      icon: Icons.login_rounded,
                      color: Colors.blue,
                    ),
                    _ReportInfoCard(
                      label: 'Check Out',
                      value: attendance.clockOut,
                      detail: attendance.checkOutLocation,
                      icon: Icons.logout_rounded,
                      color: Colors.green,
                    ),
                    _ReportInfoCard(
                      label: 'Work Summary',
                      value:
                          '${attendance.totalWorkedHours.toStringAsFixed(2)}h',
                      detail:
                          'Regular: ${attendance.regularHours.toStringAsFixed(2)}h | Overtime: ${attendance.overtimeHours.toStringAsFixed(2)}h',
                      icon: Icons.schedule_rounded,
                      color: Colors.amber,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _ReportSection(
                title: 'Attendance Notes',
                icon: Icons.notes_rounded,
                child: RichText(
                  text: TextSpan(
                    text: attendance.notes.trim().isEmpty
                        ? 'No attendance notes.'
                        : attendance.notes,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class EmployeePeriodReportModal extends StatefulWidget {
  final AttendanceRecordListItemModel attendanceEmployee;
  final int companyId;
  final DateTime reportDate;
  final bool monthly;

  const EmployeePeriodReportModal({
    super.key,
    required this.attendanceEmployee,
    required this.companyId,
    required this.reportDate,
    required this.monthly,
  });

  @override
  State<EmployeePeriodReportModal> createState() =>
      _EmployeePeriodReportModalState();
}

class _EmployeePeriodReportModalState extends State<EmployeePeriodReportModal> {
  late Future<EmployeePeriodReportModel> _report;

  void _load() {
    _report = context
        .read<AttendanceRecordProvider>()
        .fetchEmployeePeriodReport(
          companyId: widget.companyId,
          employeeId: widget.attendanceEmployee.employee,
          date: widget.reportDate,
          monthly: widget.monthly,
        );
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final label = widget.monthly ? 'Monthly' : 'Weekly';
    return _EmployeeReportSheet(
      title: 'Employee $label Report',
      icon: Icons.event_note_rounded,
      onExport: (excel) => _downloadEmployeeReport(
        context,
        employee: widget.attendanceEmployee.employee,
        companyId: widget.companyId,
        date: widget.reportDate,
        type: widget.monthly
            ? (excel
                  ? AttendanceRecordType.monthlyExcel
                  : AttendanceRecordType.monthlyPdf)
            : (excel
                  ? AttendanceRecordType.weeklyExcel
                  : AttendanceRecordType.weeklyPdf),
      ),
      child: FutureBuilder<EmployeePeriodReportModel>(
        future: _report,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return _ReportErrorView(
              error: snapshot.error.toString(),
              onRetry: () => setState(_load),
            );
          }
          return _PeriodReportBody(
            report: snapshot.requireData,
            monthly: widget.monthly,
          );
        },
      ),
    );
  }
}

class _PeriodReportBody extends StatelessWidget {
  final EmployeePeriodReportModel report;
  final bool monthly;

  const _PeriodReportBody({required this.report, required this.monthly});

  @override
  Widget build(BuildContext context) {
    final period = report.reportPeriod;
    final summary = report.summary;
    final time = report.timeSummary;
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 16),
      children: [
        _EmployeeReportHeader(
          employee: report.employeeInfo,
          overview: {
            'Period':
                '${DateFormat('yyyy-MM-dd').format(period.fromDate)} - ${DateFormat('yyyy-MM-dd').format(period.toDate)}',
            'Working Days': '${period.workingDays}',
            'Attendance': summary.attendancePercentage,
          },
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 900
                ? 6
                : constraints.maxWidth >= 520
                ? 3
                : 2;
            final width = (constraints.maxWidth - (columns - 1) * 10) / columns;
            final values = [
              (
                'Present Days',
                '${summary.presentDays}',
                Colors.green,
                Icons.check_circle_outline_rounded,
              ),
              (
                'Late Days',
                '${summary.lateDays}',
                Colors.amber,
                Icons.access_time_rounded,
              ),
              (
                'Absent Days',
                '${summary.absentDays}',
                AppTheme.dangerColor,
                Icons.cancel_outlined,
              ),
              (
                'Half Days',
                '${summary.halfDays}',
                Colors.cyan,
                Icons.timelapse_rounded,
              ),
              (
                'On Leave',
                '${summary.onLeaveDays}',
                Colors.blueGrey,
                Icons.event_busy_rounded,
              ),
              (
                'Total Hours',
                '${time.totalWorkedHours.toStringAsFixed(2)}h',
                Colors.blue,
                Icons.schedule_rounded,
              ),
            ];
            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: values
                  .map(
                    (item) => SizedBox(
                      width: width,
                      child: AnalyticsKpiTile(
                        icon: item.$4,
                        label: item.$1,
                        value: item.$2,
                        color: item.$3,
                      ),
                    ),
                  )
                  .toList(),
            );
          },
        ),
        const SizedBox(height: 16),
        _ReportSection(
          title: '${monthly ? 'Monthly' : 'Weekly'} Attendance Overview',
          icon: Icons.bar_chart_rounded,
          child: _AttendanceOverviewChart(
            present: summary.presentDays,
            late: summary.lateDays,
            absent: summary.absentDays,
          ),
        ),
        const SizedBox(height: 16),
        _ReportSection(
          title: 'Work Hours Summary',
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _ReportInfoCard(
                label: 'Total Work Hours',
                value: '${time.totalWorkedHours.toStringAsFixed(2)}h',
                icon: Icons.schedule_rounded,
                color: Colors.blue,
              ),
              _ReportInfoCard(
                label: 'Average Daily Hours',
                value: '${time.averageDailyHours.toStringAsFixed(2)}h',
                icon: Icons.update_rounded,
                color: Colors.green,
              ),
              _ReportInfoCard(
                label: 'Overtime Hours',
                value: '${time.totalOvertimeHours.toStringAsFixed(2)}h',
                icon: Icons.hourglass_bottom_rounded,
                color: Colors.amber,
              ),
            ],
          ),
        ),
        if (report.holidayDetails.holidayList.isNotEmpty) ...[
          const SizedBox(height: 16),

          _ReportSection(
            title: 'Holidays (${report.holidayDetails.totalHolidays})',
            child: ListView.separated(
              physics: const NeverScrollableScrollPhysics(),
              shrinkWrap: true,
              itemBuilder: (context, index) {
                final holiday = report.holidayDetails.holidayList[index];
                return Container(
                  decoration: ShapeDecoration(
                    shape: RoundedSuperellipseBorder(
                      side: BorderSide(
                        color: Theme.of(context).dividerColor.withAlpha(80),
                      ),
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                    child: Row(
                      spacing: 6,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppTheme.secondaryColor.withAlpha(40),
                          ),
                          child: const Icon(
                            Icons.beach_access_outlined,
                            color: AppTheme.secondaryColor,
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                holiday.name,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              Text(
                                '${DateFormat('yyyy-MM-dd').format(holiday.date)} (${holiday.type})',
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
              separatorBuilder: (context, index) {
                return const SizedBox(height: 8);
              },
              itemCount: report.holidayDetails.holidayList.length,
            ),
          ),
        ],
        const SizedBox(height: 16),
        _ReportSection(
          title: 'Daily Attendance Details',
          child: Column(
            children: report.attendance
                .map((day) => _DailyAttendanceCard(day: day))
                .toList(),
          ),
        ),
      ],
    );
  }
}

class EmployeeCustomRangeExportModal extends StatefulWidget {
  final AttendanceRecordListItemModel attendanceEmployee;
  final int companyId;
  final String companyName;
  final DateTime initialDate;

  const EmployeeCustomRangeExportModal({
    super.key,
    required this.attendanceEmployee,
    required this.companyId,
    required this.companyName,
    required this.initialDate,
  });

  @override
  State<EmployeeCustomRangeExportModal> createState() =>
      _EmployeeCustomRangeExportModalState();
}

class _EmployeeCustomRangeExportModalState
    extends State<EmployeeCustomRangeExportModal> {
  DateTime? _startDate;
  DateTime? _endDate;

  Future<void> _pickDate(bool start) async {
    final now = DateUtils.dateOnly(DateTime.now());
    final seed = widget.initialDate.isAfter(now) ? now : widget.initialDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: start
          ? (_startDate ?? _endDate ?? seed)
          : (_endDate ?? _startDate ?? seed),
      // Neither date can be in the future; the range must stay ordered, so the
      // start is capped at the end (if set) and the end is floored at the start.
      firstDate: start ? DateTime(2000) : (_startDate ?? DateTime(2000)),
      lastDate: start ? (_endDate ?? now) : now,
    );
    if (picked == null) return;
    setState(() {
      if (start) {
        _startDate = picked;
      } else {
        _endDate = picked;
      }
    });
  }

  Future<void> _export(bool excel) async {
    if (_startDate == null || _endDate == null) {
      CustomToast.showToast(
        'Select both start and end dates.',
        type: ToastType.warning,
      );
      return;
    }
    if (_endDate!.isBefore(_startDate!)) {
      CustomToast.showToast(
        'End date cannot be before start date.',
        type: ToastType.warning,
      );
      return;
    }
    final provider = context.read<AttendanceRecordProvider>();
    provider.setAttendanceReportCompanyId(widget.companyId);
    provider.setAttendanceReportEmployeeId(widget.attendanceEmployee.employee);
    provider.setAttendanceReportDateFrom(_startDate);
    provider.setAttendanceReportDateTo(_endDate);
    await provider.downloadAttendanceReport(
      excel
          ? AttendanceRecordType.customRangeExcel
          : AttendanceRecordType.customRangePdf,
    );
  }

  @override
  Widget build(BuildContext context) {
    return _EmployeeReportSheet(
      title: 'Custom Range Export - Employee',
      icon: Icons.calendar_month_rounded,
      onExport: _export,
      child: ListView(
        padding: const EdgeInsets.symmetric(vertical: 16),
        children: [
          const Icon(
            Icons.person_outline_rounded,
            color: Colors.blue,
            size: 54,
          ),
          const SizedBox(height: 12),
          Text(
            'Export Employee Custom Range Report',
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.blueGrey.withAlpha(40),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              children: [
                TitleValueEquitablySpaced(
                  title: 'Company:',
                  value: widget.companyName,
                ),
                const SizedBox(height: 12),
                TitleValueEquitablySpaced(
                  title: 'Employee:',
                  value: widget.attendanceEmployee.employee,
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth >= 520
                  ? (constraints.maxWidth - 16) / 2
                  : constraints.maxWidth;
              return Wrap(
                spacing: 16,
                runSpacing: 16,
                children: [
                  SizedBox(
                    width: width,
                    child: DateSelectionField(
                      label: 'Start Date',
                      value: _startDate,
                      onTap: () => _pickDate(true),
                      onClear: () => setState(() => _startDate = null),
                    ),
                  ),
                  SizedBox(
                    width: width,
                    child: DateSelectionField(
                      label: 'End Date',
                      value: _endDate,
                      onTap: () => _pickDate(false),
                      onClear: () => setState(() => _endDate = null),
                    ),
                  ),
                ],
              );
            },
          ),
          if (_startDate != null && _endDate != null) ...[
            const SizedBox(height: 16),
            ModalNoteCard(note: selectedRangeNote(_startDate!, _endDate!)),
          ],
        ],
      ),
    );
  }
}

class _EmployeeReportSheet extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget child;
  final Future<void> Function(bool excel)? onExport;

  const _EmployeeReportSheet({
    required this.title,
    required this.icon,
    required this.child,
    this.onExport,
  });

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AttendanceRecordProvider>();
    final loading = provider.attendanceReportStatus == DataUiStatus.loading;
    final popupMenu = GlobalKey<PopupMenuButtonState>();
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 8,
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: CustomScrollView(
          physics: const NeverScrollableScrollPhysics(),
          slivers: [
            ModalHeaderSliverAppBar(
              icon: icon,
              title: title,
              onClose: () => Navigator.pop(context),
            ),
            SliverFillRemaining(
              child: Column(
                children: [
                  Expanded(child: child),
                  const Divider(height: 1),
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      spacing: 12,
                      children: [
                        OutlinedButton(
                          onPressed: loading
                              ? null
                              : () => Navigator.pop(context),
                          style: OutlinedButton.styleFrom(
                            shape: RoundedSuperellipseBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Text('Close'),
                        ),
                        if (onExport != null)
                          PopupMenuButton(
                            position: PopupMenuPosition.under,
                            key: popupMenu,
                            enabled: !loading,
                            child: ElevatedButton.icon(
                              onPressed: loading
                                  ? null
                                  : () => popupMenu.currentState
                                        ?.showButtonMenu(),
                              icon: loading
                                  ? const SizedBox.square(
                                      dimension: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.download_rounded),
                              label: const Text('Export'),
                            ),
                            itemBuilder: (context) => [
                              if (provider.hasExportPermission)
                                PopupMenuItem(
                                  onTap: () => onExport!(false),
                                  child: const ListTile(
                                    leading: Icon(
                                      Icons.insert_drive_file_rounded,
                                      color: Colors.red,
                                    ),
                                    title: Text('Export PDF'),
                                  ),
                                ),
                              if (provider.hasExcelExportPermission)
                                PopupMenuItem(
                                  onTap: () => onExport!(true),
                                  child: const ListTile(
                                    leading: Icon(
                                      Icons.insert_drive_file_rounded,
                                      color: Colors.green,
                                    ),
                                    title: Text('Export Excel'),
                                  ),
                                ),
                            ],
                          ),
                      ],
                    ),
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

Future<void> _downloadEmployeeReport(
  BuildContext context, {
  required String employee,
  required int companyId,
  required DateTime date,
  required AttendanceRecordType type,
}) async {
  final provider = context.read<AttendanceRecordProvider>();
  provider.setAttendanceReportCompanyId(companyId);
  provider.setAttendanceReportEmployeeId(employee);
  provider.setAttendanceReportDate(date);
  await provider.downloadAttendanceReport(type);
}

class _EmployeeReportHeader extends StatelessWidget {
  final ReportEmployeeInfoModel employee;
  final Map<String, String> overview;
  final String? status;

  const _EmployeeReportHeader({
    required this.employee,
    required this.overview,
    this.status,
  });

  @override
  Widget build(BuildContext context) {
    final initials = employee.fullName
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part[0].toUpperCase())
        .join();
    final identity = ExportModalHeader(
      exportModalHeader: IconTitleSubtitleObject(
        textIcon: initials,
        color: Colors.blue,
        title: employee.fullName,
        widgetSubtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            RichText(
              text: TextSpan(
                style: Theme.of(context).textTheme.labelLarge,
                children: [
                  WidgetSpan(
                    alignment: PlaceholderAlignment.middle,
                    child: GenericChip(
                      label: 'ID: ${employee.employeeId}',
                      color: AppTheme.primaryColor,
                    ),
                  ),
                  if (employee.department != null) ...[
                    TextSpan(text: ' • ${employee.department}'),
                  ],
                ],
              ),
            ),
            IconLeadingRow(
              icon: Icons.business_rounded,
              textChild: employee.company,
              textStyle: Theme.of(context).textTheme.labelLarge,
            ),
          ],
        ),
      ),
    );
    final overviewWidget = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _ReportSection(
          title: 'Report Overview',
          child: SizedBox(
            child: SizedBox(
              child: SizedBox(
                width: double.infinity,
                child: Wrap(
                  spacing: 24,
                  runSpacing: 8,
                  alignment: WrapAlignment.spaceBetween,
                  children: overview.entries.map((entry) {
                    final isStatus = status != null && entry.key == 'Status';
                    if (isStatus) {
                      return LabelValueText(
                        label: entry.key,
                        widgetValue: GenericChip(
                          label: entry.value,
                          color: ColorResolver.attendanceStatusColor(
                            entry.value.toLowerCase(),
                          ),
                        ),
                      );
                    }
                    return LabelValueText(label: entry.key, value: entry.value);
                  }).toList(),
                ),
              ),
            ),
          ),
        ),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [identity, const SizedBox(height: 12), overviewWidget],
    );
  }
}

class _ReportSection extends StatelessWidget {
  final String title;
  final IconData? icon;
  final Widget child;

  const _ReportSection({required this.title, required this.child, this.icon});

  @override
  Widget build(BuildContext context) => Container(
    decoration: _reportCardDecoration(context),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18, color: Colors.blue),
                const SizedBox(width: 6),
              ],
              Text(
                title,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Padding(padding: const EdgeInsets.all(12), child: child),
      ],
    ),
  );
}

class _AttendanceOverviewChart extends StatelessWidget {
  final int present;
  final int late;
  final int absent;

  const _AttendanceOverviewChart({
    required this.present,
    required this.late,
    required this.absent,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final bars = <({String label, int value, Color color})>[
      (label: 'Present', value: present, color: Colors.green),
      (label: 'Late', value: late, color: Colors.amber),
      (label: 'Absent', value: absent, color: AppTheme.dangerColor),
    ];
    final maxValue = bars.map((b) => b.value).fold(0, (a, b) => a > b ? a : b);
    final maxY = (maxValue == 0 ? 1 : maxValue) * 1.2;

    return SizedBox(
      height: 220,
      child: BarChart(
        BarChartData(
          alignment: BarChartAlignment.spaceAround,
          maxY: maxY,
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              tooltipBorder: const BorderSide(color: Colors.blueGrey),
              getTooltipColor: (group) =>
                  Theme.of(context).colorScheme.surfaceContainerHighest,
              getTooltipItem: (group, _, rod, __) => BarTooltipItem(
                '${bars[group.x].label}\n',
                textTheme.bodySmall!.copyWith(fontWeight: FontWeight.bold),
                children: [
                  TextSpan(
                    text: '${bars[group.x].value} days',
                    style: textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            getDrawingHorizontalLine: (_) => FlLine(
              color: Theme.of(context).dividerColor.withAlpha(80),
              strokeWidth: 1,
            ),
          ),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            rightTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 28,
                getTitlesWidget: (value, meta) {
                  if (value != value.roundToDouble()) {
                    return const SizedBox.shrink();
                  }
                  return Text(
                    value.toInt().toString(),
                    style: textTheme.labelMedium,
                  );
                },
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 28,
                getTitlesWidget: (value, meta) {
                  final index = value.toInt();
                  if (index < 0 || index >= bars.length) {
                    return const SizedBox.shrink();
                  }
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(bars[index].label, style: textTheme.bodySmall),
                  );
                },
              ),
            ),
          ),
          barGroups: [
            for (var i = 0; i < bars.length; i++)
              BarChartGroupData(
                x: i,
                barRods: [
                  BarChartRodData(
                    toY: bars[i].value.toDouble(),
                    color: bars[i].color,
                    width: 28,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(6),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _ReportInfoCard extends StatelessWidget {
  final String label;
  final String value;
  final String? detail;
  final IconData icon;
  final Color color;

  const _ReportInfoCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.detail,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.blueGrey.withAlpha(40),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 6),
              Expanded(child: Text(label, style: textTheme.labelLarge)),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            value,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          if (detail != null) ...[
            const SizedBox(height: 5),
            Text(detail!, style: Theme.of(context).textTheme.labelLarge),
          ],
        ],
      ),
    );
  }
}

class _DailyAttendanceCard extends StatelessWidget {
  final WeeklyMonthlyAttendanceDataModel day;
  const _DailyAttendanceCard({required this.day});

  Widget checkInOutDetailsRow(
    BuildContext context, {
    required String title,
    required String time,
    required String location,
  }) {
    final iconSize = Theme.of(context).textTheme.labelLarge?.fontSize;
    final textStyle = Theme.of(
      context,
    ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold);
    return LabelValueText(
      label: title,
      widgetValue: Column(
        children: [
          IconLeadingRow(
            icon: Icons.access_time_filled_rounded,
            textChild: time,
            iconSize: iconSize,
            textStyle: textStyle,
          ),
          IconLeadingRow(
            icon: Icons.location_on,
            textChild: location,
            iconSize: iconSize,
            textStyle: textStyle,
          ),
        ],
      ),
    );
  }

  Widget iconAvatar(
    BuildContext context, {
    required IconData icon,
    required Color color,
    EdgeInsets padding = const EdgeInsets.all(4),
    double iconSize = 14,
  }) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withAlpha(40),
      ),
      child: Icon(icon, size: iconSize, color: color),
    );
  }

  Widget notesContainer({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: ShapeDecoration(
        color: Colors.blueGrey.withAlpha(40),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      child: child,
    );
  }

  Widget mainBody(BuildContext context) {
    return Column(
      spacing: 6,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.only(bottom: 6),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: Theme.of(context).dividerColor.withAlpha(120),
              ),
            ),
          ),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 6,
            runSpacing: 4,
            children: [
              Row(
                spacing: 6,
                mainAxisSize: MainAxisSize.min,
                children: [
                  DualLabelChip(
                    label1: DateFormat('yyyy-MM-dd').format(day.date),
                    label2: day.weekday,
                    label1color: Colors.grey,
                    label2color: AppTheme.primaryColor,
                    textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (day.isHoliday) ...[
                    Tooltip(
                      message: 'Holiday',
                      child: iconAvatar(
                        context,
                        icon: Icons.beach_access_rounded,
                        color: AppTheme.secondaryColor,
                      ),
                    ),
                  ],
                  if (day.isWeekend) ...[
                    Tooltip(
                      message: 'Weekend',
                      child: iconAvatar(
                        context,
                        icon: Icons.weekend_rounded,
                        color: Colors.blueGrey,
                      ),
                    ),
                  ],
                ],
              ),
              GenericChip(
                label: day.status,
                color: ColorResolver.attendanceStatusColor(
                  day.status.toLowerCase(),
                ),
              ),
            ],
          ),
        ),

        Row(
          spacing: 8,
          children: [
            Expanded(
              child: checkInOutDetailsRow(
                context,
                title: 'Check In',
                time: day.clockIn,
                location: day.checkInLocation,
              ),
            ),

            Expanded(
              child: checkInOutDetailsRow(
                context,
                title: 'Check Out',
                time: day.clockOut,
                location: day.checkOutLocation,
              ),
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final notesStyle = Theme.of(context).textTheme.labelLarge;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedSuperellipseBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Theme.of(context).dividerColor.withAlpha(80)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Column(
          spacing: 6,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            mainBody(context),

            if (day.notes.isNotEmpty) ...[
              notesContainer(
                child: LabelValueText(
                  label: 'Notes: ',
                  textStyle: notesStyle,
                  widgetValue: ReadMoreText(
                    text: day.notes,
                    truncateThreshold: 50,
                    onReadMore: () {
                      showDialog(
                        context: context,
                        builder: (context) {
                          return SimpleDialog(
                            contentPadding: const EdgeInsets.all(24),
                            children: [
                              mainBody(context),
                              const SizedBox(height: 12),
                              notesContainer(
                                child: LabelValueText(
                                  label: 'Notes: ',
                                  textStyle: notesStyle,
                                  widgetValue: RichText(
                                    text: TextSpan(
                                      text: day.notes,
                                      style: notesStyle,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              Align(
                                alignment: AlignmentGeometry.centerRight,
                                child: OutlinedButton(
                                  onPressed: () => Navigator.pop(context),
                                  child: const Text('Close'),
                                ),
                              ),
                            ],
                          );
                        },
                      );
                    },
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class ReadMoreText extends StatefulWidget {
  final String text;
  final int truncateThreshold;
  final TextStyle? style;
  final VoidCallback onReadMore;
  const ReadMoreText({
    super.key,
    required this.text,
    required this.truncateThreshold,
    this.style,
    required this.onReadMore,
  });

  @override
  State<ReadMoreText> createState() => _ReadMoreTextState();
}

class _ReadMoreTextState extends State<ReadMoreText> {
  late TapGestureRecognizer _tapRecognizer;

  @override
  void initState() {
    super.initState();
    _tapRecognizer = TapGestureRecognizer()..onTap = widget.onReadMore;
  }

  @override
  void dispose() {
    super.dispose();
    _tapRecognizer.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textStyle = widget.style ?? Theme.of(context).textTheme.labelLarge;
    String truncatedText = widget.text
        .replaceAll('\n', ' ')
        .replaceAll('  ', ' ');
    if (widget.text.length > widget.truncateThreshold) {
      truncatedText = truncatedText.substring(0, widget.truncateThreshold);
    }
    return RichText(
      text: TextSpan(
        style: textStyle,
        children: [
          TextSpan(text: truncatedText),
          if (widget.text.length > truncatedText.length) ...[
            TextSpan(
              text: ' ...See More',
              style: textStyle?.copyWith(
                color: AppTheme.primaryColor,
                fontWeight: FontWeight.bold,
              ),
              recognizer: _tapRecognizer,
            ),
          ],
        ],
      ),
    );
  }
}

class _ReportErrorView extends StatelessWidget {
  final String error;
  final VoidCallback onRetry;
  const _ReportErrorView({required this.error, required this.onRetry});

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.error_outline_rounded,
            color: AppTheme.dangerColor,
            size: 40,
          ),
          const SizedBox(height: 12),
          Text(
            error.replaceFirst('Exception: ', ''),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Retry'),
          ),
        ],
      ),
    ),
  );
}

BoxDecoration _reportCardDecoration(BuildContext context) => BoxDecoration(
  border: Border.all(color: Theme.of(context).dividerColor.withAlpha(120)),
  borderRadius: BorderRadius.circular(8),
);

String _displayStatus(String status) => status
    .toLowerCase()
    .split(RegExp(r'[_\s]+'))
    .where((word) => word.isNotEmpty)
    .map((word) => '${word[0].toUpperCase()}${word.substring(1)}')
    .join(' ');
