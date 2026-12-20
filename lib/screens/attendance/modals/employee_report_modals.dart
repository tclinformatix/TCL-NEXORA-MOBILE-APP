import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import 'package:nexora/widgets/general/app_pickers.dart';

import '../../../models/attendance/attendance_records_models.dart';
import '../../../providers/attendanceProviders/employee_report_source.dart';
import '../../../repositories/attendanceRepositories/attendance_record_repository.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/color_resolver.dart';
import '../../../widgets/charts/app_charts.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../../../widgets/general/text_item_display_widgets.dart';
import '../employee_attendance_edit_screen.dart';
import '../widgets/analytics_kpi_tile.dart';
import '../widgets/pending_request_chips.dart';
import '../widgets/punch_list.dart';
import 'export_report_modals.dart';
import '../../../utils/date_formats.dart';

/// The sheet that asks which report of an employee to open: daily, weekly,
/// monthly or a custom range export. [source] says where the reports come from
/// (Attendance Records, or the Employee Details page); [allowDateChange] lets
/// the user pick the day, for a page that has no date of its own.
class EmployeeReportTypeModal extends StatefulWidget {
  final EmployeeReportSubject subject;
  final EmployeeReportSource source;
  final bool allowDateChange;

  const EmployeeReportTypeModal({
    super.key,
    required this.subject,
    required this.source,
    this.allowDateChange = false,
  });

  @override
  State<EmployeeReportTypeModal> createState() =>
      _EmployeeReportTypeModalState();
}

class _EmployeeReportTypeModalState extends State<EmployeeReportTypeModal> {
  late DateTime _date = widget.source.reportDate;

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showAppDatePicker(
      context: context,
      initialDate: _date.isAfter(now) ? now : _date,
      firstDate: DateTime(2000),
      lastDate: now,
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _open(Widget Function(int companyId) builder) async {
    final companyId = widget.source.reportCompanyId;
    if (companyId == null) {
      CustomToast.showToast(
        'No company is selected for the report.',
        type: ToastType.warning,
      );
      return;
    }
    await showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (_) => builder(companyId),
    );
  }

  @override
  Widget build(BuildContext context) {
    final subject = widget.subject;
    final source = widget.source;
    return ExportMainModal(
      icon: Icons.person_rounded,
      modalTitle: 'Select Report Type',
      exportModalHeader: IconTitleSubtitleObject(
        icon: Icons.person_rounded,
        color: Colors.blue,
        title: subject.name,
        widgetSubtitle: RichText(
          text: TextSpan(
            style: Theme.of(context).textTheme.labelLarge,
            children: [
              WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                child: GenericChip(
                  label: 'ID: ${subject.employeeId}',
                  color: Colors.grey,
                ),
              ),
              if (subject.designation != null) ...[
                TextSpan(text: ' • ${subject.designation}'),
              ],
              if (subject.department != null) ...[
                TextSpan(text: ' • ${subject.department}'),
              ],
            ],
          ),
        ),
      ),
      description:
          'Choose the type of attendance report you want to view for this employee',
      extra: widget.allowDateChange
          ? DateSelectionField(
              label: 'Report Date',
              value: _date,
              onTap: _pickDate,
            )
          : null,
      exportButtons: [
        ExportTypeButton(
          uiData: IconTitleSubtitleObject(
            icon: Icons.calendar_month_rounded,
            color: Colors.blue,
            title: 'Daily Report',
            subtitle:
                'View details for ${dateFormat('EEEE, MMM dd, yyyy').format(_date)}',
          ),
          onTap: () => _open(
            (companyId) => EmployeeDailyReportModal(
              subject: subject,
              source: source,
              companyId: companyId,
              reportDate: _date,
            ),
          ),
        ),
        ExportTypeButton(
          uiData: IconTitleSubtitleObject(
            icon: Icons.event_note,
            color: Colors.green,
            title: 'Weekly Report',
            subtitle:
                'Weekly summary containing ${dateFormat('MMM dd').format(_date)}',
          ),
          onTap: () => _open(
            (companyId) => EmployeePeriodReportModal(
              subject: subject,
              source: source,
              companyId: companyId,
              reportDate: _date,
              monthly: false,
            ),
          ),
        ),
        ExportTypeButton(
          uiData: IconTitleSubtitleObject(
            icon: Icons.calendar_month_rounded,
            color: Colors.amber,
            title: 'Monthly Report',
            subtitle:
                'Monthly report for ${dateFormat('MMMM yyyy').format(_date)}',
          ),
          onTap: () => _open(
            (companyId) => EmployeePeriodReportModal(
              subject: subject,
              source: source,
              companyId: companyId,
              reportDate: _date,
              monthly: true,
            ),
          ),
        ),
        ExportTypeButton(
          uiData: IconTitleSubtitleObject(
            icon: Icons.history,
            color: Colors.teal,
            title: 'Custom Range',
            subtitle: 'Export custom range with PDF/Excel options',
          ),
          onTap: () => _open(
            (companyId) => EmployeeCustomRangeExportModal(
              subject: subject,
              source: source,
              companyId: companyId,
              companyName: source.reportCompanyName ?? '',
              initialDate: _date,
            ),
          ),
        ),
      ],
    );
  }
}

class EmployeeDailyReportModal extends StatefulWidget {
  final EmployeeReportSubject subject;
  final EmployeeReportSource source;
  final int companyId;
  final DateTime reportDate;

  const EmployeeDailyReportModal({
    super.key,
    required this.subject,
    required this.source,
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
    _report = widget.source.fetchDailyReport(
      companyId: widget.companyId,
      employeeId: widget.subject.employeeId,
      date: widget.reportDate,
    );
  }

  @override
  Widget build(BuildContext context) {
    return _EmployeeReportSheet(
      title: 'Employee Daily Report',
      icon: Icons.calendar_month_rounded,
      source: widget.source,
      onExport: (excel) => _downloadEmployeeReport(
        widget.source,
        employee: widget.subject.employeeId,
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
                  'Date': dateFormat('MMM dd, yyyy').format(report.date),
                  'Day': report.weekday,
                  'Status': _displayStatus(attendance.status),
                },
                status: attendance.status,
              ),
              if (PendingRequestChips.hasAny(
                attendance.leaveDetails,
                attendance.regularizationDetails,
              )) ...[
                const SizedBox(height: 8),
                PendingRequestChips(
                  leave: attendance.leaveDetails,
                  regularization: attendance.regularizationDetails,
                ),
              ],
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
              if (report.punches case final punches?) ...[
                const SizedBox(height: 16),
                _ReportSection(
                  title: 'All Punch Times (${punches.length})',
                  icon: Icons.fingerprint_rounded,
                  child: SizedBox(
                    width: double.infinity,
                    // A failed read must not look like a day nobody punched.
                    child: report.punchError != null
                        ? Text(
                            report.punchError!,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: Colors.orange),
                          )
                        : punches.isEmpty
                        ? Text(
                            'No punch times recorded.',
                            style: Theme.of(context).textTheme.bodySmall,
                          )
                        : PunchList(punches: punches),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class EmployeePeriodReportModal extends StatefulWidget {
  final EmployeeReportSubject subject;
  final EmployeeReportSource source;
  final int companyId;
  final DateTime reportDate;
  final bool monthly;

  const EmployeePeriodReportModal({
    super.key,
    required this.subject,
    required this.source,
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
    _report = widget.source.fetchPeriodReport(
      companyId: widget.companyId,
      employeeId: widget.subject.employeeId,
      date: widget.reportDate,
      monthly: widget.monthly,
    );
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// The "Edit Attendance" action, or null when this report can't be edited:
  /// a read-only source, no `manual-attendance` update right, or no day with a
  /// record (older servers send no editing fields at all).
  VoidCallback? _editAction(EmployeePeriodReportModel report) {
    final Object source = widget.source;
    if (source is! EmployeeReportAttendanceEditor) return null;
    if (!source.canUpdateAttendance) return null;
    if (!report.attendance.any((day) => day.hasRecord)) return null;
    return () => _edit(source, report);
  }

  Future<void> _edit(
    EmployeeReportAttendanceEditor editor,
    EmployeePeriodReportModel report,
  ) async {
    final period = report.reportPeriod;
    final format = DateFormat('MMM dd');
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => EmployeeAttendanceEditScreen(
          editor: editor,
          companyId: widget.companyId,
          employeeId: widget.subject.employeeId,
          employeeName: widget.subject.name,
          periodLabel:
              '${format.format(period.fromDate)} - ${format.format(period.toDate)}',
          days: report.attendance,
          leavePolicies: report.leavePolicies,
        ),
      ),
    );
    // Hours, statuses and the summary are recalculated by the server.
    if (saved == true && mounted) setState(_load);
  }

  @override
  Widget build(BuildContext context) {
    final label = widget.monthly ? 'Monthly' : 'Weekly';
    return _EmployeeReportSheet(
      title: 'Employee $label Report',
      icon: Icons.event_note_rounded,
      source: widget.source,
      onExport: (excel) => _downloadEmployeeReport(
        widget.source,
        employee: widget.subject.employeeId,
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
            onEdit: _editAction(snapshot.requireData),
          );
        },
      ),
    );
  }
}

class _PeriodReportBody extends StatelessWidget {
  final EmployeePeriodReportModel report;
  final bool monthly;
  final VoidCallback? onEdit;

  const _PeriodReportBody({
    required this.report,
    required this.monthly,
    this.onEdit,
  });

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
                '${dateFormat('yyyy-MM-dd').format(period.fromDate)} - ${dateFormat('yyyy-MM-dd').format(period.toDate)}',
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
          icon: Icons.insert_chart_outlined_rounded,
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

          _CollapsibleReportSection(
            title: 'Holidays (${report.holidayDetails.totalHolidays})',
            icon: Icons.beach_access_outlined,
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
                                '${dateFormat('yyyy-MM-dd').format(holiday.date)} (${holiday.type})',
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
          trailing: onEdit == null
              ? null
              : TextButton.icon(
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_rounded, size: 16),
                  label: const Text('Edit Attendance'),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                ),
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
  final EmployeeReportSubject subject;
  final EmployeeReportSource source;
  final int companyId;
  final String companyName;
  final DateTime initialDate;

  const EmployeeCustomRangeExportModal({
    super.key,
    required this.subject,
    required this.source,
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
    final picked = await showAppDatePicker(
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
    await widget.source.downloadReport(
      type: excel
          ? AttendanceRecordType.customRangeExcel
          : AttendanceRecordType.customRangePdf,
      companyId: widget.companyId,
      employeeId: widget.subject.employeeId,
      from: _startDate,
      to: _endDate,
    );
  }

  @override
  Widget build(BuildContext context) {
    return _EmployeeReportSheet(
      source: widget.source,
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
                  value: widget.subject.employeeId,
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
  final EmployeeReportSource source;
  final String title;
  final IconData icon;
  final Widget child;
  final Future<void> Function(bool excel)? onExport;

  const _EmployeeReportSheet({
    required this.source,
    required this.title,
    required this.icon,
    required this.child,
    this.onExport,
  });

  @override
  Widget build(BuildContext context) {
    final popupMenu = GlobalKey<PopupMenuButtonState>();
    return ListenableBuilder(
      listenable: source,
      builder: (context, _) => _sheet(context, popupMenu),
    );
  }

  Widget _sheet(
    BuildContext context,
    GlobalKey<PopupMenuButtonState> popupMenu,
  ) {
    final loading = source.isDownloadingReport;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 8,
          bottom: MediaQuery.viewInsetsOf(context).bottom,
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
                              if (source.canExportPdf)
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
                              if (source.canExportExcel)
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
  EmployeeReportSource source, {
  required String employee,
  required int companyId,
  required DateTime date,
  required AttendanceRecordType type,
}) => source.downloadReport(
  type: type,
  companyId: companyId,
  employeeId: employee,
  date: date,
);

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
  final Widget? trailing;

  const _ReportSection({
    required this.title,
    required this.child,
    this.icon,
    this.trailing,
  });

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
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
              ?trailing,
            ],
          ),
        ),
        const Divider(height: 1),
        Padding(padding: const EdgeInsets.all(12), child: child),
      ],
    ),
  );
}

/// A report section that starts closed. Its header is taller than a
/// [_ReportSection]'s, so that it is not passed over while closed.
class _CollapsibleReportSection extends StatefulWidget {
  final String title;
  final IconData icon;
  final Widget child;

  const _CollapsibleReportSection({
    required this.title,
    required this.icon,
    required this.child,
  });

  @override
  State<_CollapsibleReportSection> createState() =>
      _CollapsibleReportSectionState();
}

class _CollapsibleReportSectionState extends State<_CollapsibleReportSection>
    with AutomaticKeepAliveClientMixin {
  final _expansion = ExpansibleController();

  /// Scrolling it out of the report must not close it again.
  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _expansion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Container(
      decoration: _reportCardDecoration(context),
      child: Expansible(
        controller: _expansion,
        headerBuilder: (context, animation) => InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => _expansion.isExpanded
              ? _expansion.collapse()
              : _expansion.expand(),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            child: Row(
              spacing: 8,
              children: [
                Icon(widget.icon, size: 20, color: Colors.blue),
                Expanded(
                  child: Text(
                    widget.title,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                RotationTransition(
                  turns: Tween<double>(begin: 0, end: 0.5).animate(animation),
                  child: const Icon(Icons.keyboard_arrow_down_rounded),
                ),
              ],
            ),
          ),
        ),
        bodyBuilder: (context, animation) => Column(
          children: [
            const Divider(height: 1),
            Padding(padding: const EdgeInsets.all(12), child: widget.child),
          ],
        ),
      ),
    );
  }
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
    return AppBarChart(
      height: 220,
      fallbackColor: AppTheme.primaryColor,
      barWidth: 28,
      xAxisLabelRotation: ChartXAxisLabelRotation.horizontal,
      valueAxisReservedSize: 32,
      valueFormatter: (value) => value.toInt().toString(),
      tooltipData: const {
        'Present': {'Unit': 'days'},
        'Late': {'Unit': 'days'},
        'Absent': {'Unit': 'days'},
      },
      data: [
        ChartDataPoint(name: 'Present', value: present, color: Colors.green),
        ChartDataPoint(name: 'Late', value: late, color: Colors.amber),
        ChartDataPoint(
          name: 'Absent',
          value: absent,
          color: AppTheme.dangerColor,
        ),
      ],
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
                    label1: dateFormat('yyyy-MM-dd').format(day.date),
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

        if (PendingRequestChips.hasAny(
          day.leaveDetails,
          day.regularizationDetails,
        ))
          PendingRequestChips(
            leave: day.leaveDetails,
            regularization: day.regularizationDetails,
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
