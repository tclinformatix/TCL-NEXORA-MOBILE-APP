import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import 'package:nexora/widgets/general/app_pickers.dart';

import '../../../providers/attendanceProviders/attendance_record_provider.dart';
import '../../../repositories/attendanceRepositories/attendance_record_repository.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/general/chips.dart';
import '../utils/attendance_records_utils.dart';
import 'export_report_modals.dart';
import '../../../utils/date_formats.dart';

/// Shared Cancel + Export (PDF/Excel) action row for the company report export
/// modals, mirroring the fixed bottom bar of the employee report sheets.
List<Widget> _companyExportActions(
  BuildContext context, {
  required bool loading,
  required bool hasPdf,
  required bool hasExcel,
  bool canExport = true,
  required void Function(bool excel) onExport,
}) {
  final popupMenu = GlobalKey<PopupMenuButtonState>();
  final enabled = !loading && canExport;
  return [
    OutlinedButton(
      onPressed: loading ? null : () => Navigator.pop(context),
      style: OutlinedButton.styleFrom(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      child: const Text('Cancel'),
    ),
    PopupMenuButton(
      key: popupMenu,
      position: PopupMenuPosition.under,
      enabled: enabled,
      itemBuilder: (context) => [
        if (hasPdf)
          PopupMenuItem(
            onTap: () => onExport(false),
            child: const ListTile(
              leading: Icon(
                Icons.insert_drive_file_rounded,
                color: Colors.red,
              ),
              title: Text('Export PDF'),
            ),
          ),
        if (hasExcel)
          PopupMenuItem(
            onTap: () => onExport(true),
            child: const ListTile(
              leading: Icon(
                Icons.insert_drive_file_rounded,
                color: Colors.green,
              ),
              title: Text('Export Excel'),
            ),
          ),
      ],
      child: ElevatedButton.icon(
        onPressed: enabled
            ? () => popupMenu.currentState?.showButtonMenu()
            : null,
        icon: loading
            ? const SizedBox.square(
                dimension: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.download_rounded),
        label: const Text('Export'),
      ),
    ),
  ];
}

class CompanyExportReportModal extends StatelessWidget {
  const CompanyExportReportModal({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AttendanceRecordProvider>();
    return ExportMainModal(
      icon: Icons.business_rounded,
      modalTitle: 'Select Company Report Type',
      exportModalHeader: IconTitleSubtitleObject(
        icon: Icons.business_rounded,
        color: Colors.blue,
        title: provider.selectedCompany!.name,
        widgetSubtitle: SolidColorChip(
          label: 'Company ID: ${provider.selectedCompany!.id}',
          color: AppTheme.secondaryColor,
          fontSize: Theme.of(context).textTheme.labelLarge?.fontSize,
        ),
      ),
      description:
          'Choose the type of attendance report you want to export for this company',
      exportButtons: [
        ExportTypeButton(
          uiData: IconTitleSubtitleObject(
            icon: Icons.calendar_month_rounded,
            color: Colors.blue,
            title: 'Daily Report',
            subtitle:
                'Export details for ${dateFormat('EEEE, MMM dd, yyyy').format(provider.selectedDate)}',
          ),
          onTap: () async {
            await showAppSheet<Map<String, dynamic>>(
              context: context,
              useSafeArea: true,
              isScrollControlled: true,
              requestFocus: false,
              builder: (context) => const ExportCompanyDailyModal(),
            );
          },
        ),
        ExportTypeButton(
          uiData: IconTitleSubtitleObject(
            icon: Icons.event_note,
            color: Colors.green,
            title: 'Monthly - Summarized',
            subtitle:
                'Export monthly summarized report for ${dateFormat('MMMM yyyy').format(provider.selectedDate)}',
          ),
          onTap: () async {
            await showAppSheet<Map<String, dynamic>>(
              context: context,
              useSafeArea: true,
              isScrollControlled: true,
              requestFocus: false,
              builder: (context) => const ExportCompanyMonthlySummarizedModal(),
            );
          },
        ),
        ExportTypeButton(
          uiData: IconTitleSubtitleObject(
            icon: Icons.calendar_month_rounded,
            color: Colors.amber,
            title: 'Monthly - Calendar',
            subtitle:
                'Export monthly calendar grid report for ${dateFormat('MMMM yyyy').format(provider.selectedDate)}',
          ),
          onTap: () async {
            await showAppSheet<Map<String, dynamic>>(
              context: context,
              useSafeArea: true,
              isScrollControlled: true,
              requestFocus: false,
              builder: (context) => const ExportCompanyMonthlyCalendarModal(),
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
            await showAppSheet<Map<String, dynamic>>(
              context: context,
              useSafeArea: true,
              isScrollControlled: true,
              requestFocus: false,
              builder: (context) => const ExportCompanyCustomRangeModal(),
            );
          },
        ),
      ],
    );
  }
}

class ExportCompanyDailyModal extends StatelessWidget {
  const ExportCompanyDailyModal({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AttendanceRecordProvider>();
    final textTheme = Theme.of(context).textTheme;
    final selectedLocationId = provider.selectedLocationId;
    final selectedDepartmentId = provider.selectedDepartmentId;
    final selectedStatus = provider.selectedStatus;

    final selectedLocation = selectedLocationId == null
        ? null
        : provider.filterLocations.firstWhere(
            (location) => location.id == selectedLocationId,
          );
    final selectedDepartment = selectedDepartmentId == null
        ? null
        : provider.filterDepartments.firstWhere(
            (department) => department.id == selectedDepartmentId,
          );

    final locationName = selectedLocation == null
        ? 'All Locations'
        : nameWithCode(selectedLocation.name, selectedLocation.locationCode);
    final departmentName = selectedDepartment == null
        ? 'All Departments'
        : nameWithCode(
            selectedDepartment.name,
            selectedDepartment.departmentCode,
          );
    final statusName = selectedStatus == null
        ? 'All Statuses'
        : provider.statusChoices[selectedStatus] ?? selectedStatus;

    final details = <String, String>{
      'Company': provider.selectedCompany?.name ?? 'N/A',
      'Report Type': 'Daily Attendance',
      'Date': dateFormat('EEEE, MMMM dd, yyyy').format(provider.selectedDate),
      'Location': locationName,
      'Department': departmentName,
      'Status Filter': statusName,
    };

    final loading = provider.attendanceReportStatus == DataUiStatus.loading;

    return ExportReportGenericModal(
      modalTitle: 'Export Company Daily Report',
      icon: Icons.calendar_month_outlined,
      iconColor: Colors.blue,
      title: 'Company Daily Report',
      subTitle: RichText(
        textAlign: TextAlign.center,
        text: TextSpan(
          style: textTheme.bodySmall,
          text: 'Export daily attendance report for ',
          children: [
            TextSpan(
              text: provider.selectedCompany?.name ?? 'N/A',
              style: textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
      details: details,
      modalNote: ModalNote(
        icon: Icons.info_outline_rounded,
        title: 'Export Details',
        note:
            'The exported report will include daily attendance data based on your current filter settings.',
      ),
      actions: _companyExportActions(
        context,
        loading: loading,
        hasPdf: provider.hasExportPermission,
        hasExcel: provider.hasExcelExportPermission,
        onExport: (excel) => context
            .read<AttendanceRecordProvider>()
            .downloadCompanyAttendanceReport(
              type: excel
                  ? CompanyReportType.dailyExcel
                  : CompanyReportType.dailyPdf,
              companyId: provider.selectedCompany!.id,
              date: provider.selectedDate,
            ),
      ),
    );
  }
}

class ExportCompanyMonthlySummarizedModal extends StatelessWidget {
  const ExportCompanyMonthlySummarizedModal({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AttendanceRecordProvider>();
    final textTheme = Theme.of(context).textTheme;
    final selectedLocationId = provider.selectedLocationId;
    final selectedDepartmentId = provider.selectedDepartmentId;
    final selectedStatus = provider.selectedStatus;

    final selectedLocation = selectedLocationId == null
        ? null
        : provider.filterLocations.firstWhere(
            (location) => location.id == selectedLocationId,
          );
    final selectedDepartment = selectedDepartmentId == null
        ? null
        : provider.filterDepartments.firstWhere(
            (department) => department.id == selectedDepartmentId,
          );

    final locationName = selectedLocation == null
        ? 'All Locations'
        : nameWithCode(selectedLocation.name, selectedLocation.locationCode);
    final departmentName = selectedDepartment == null
        ? 'All Departments'
        : nameWithCode(
            selectedDepartment.name,
            selectedDepartment.departmentCode,
          );
    final statusName = selectedStatus == null
        ? 'All Statuses'
        : provider.statusChoices[selectedStatus] ?? selectedStatus;

    final details = <String, String>{
      'Company': provider.selectedCompany?.name ?? 'N/A',
      'Report Type': 'Monthly Summarized',
      'Month': dateFormat('MMMM yyyy').format(provider.selectedDate),
      'Location': locationName,
      'Department': departmentName,
      'Status Filter': statusName,
    };

    final loading = provider.attendanceReportStatus == DataUiStatus.loading;

    return ExportReportGenericModal(
      modalTitle: 'Export Monthly Report - Summarized',
      icon: Icons.event_note_outlined,
      iconColor: Colors.green,
      title: 'Monthly Summarized Report',
      subTitle: RichText(
        textAlign: TextAlign.center,
        text: TextSpan(
          style: textTheme.bodySmall,
          text: 'Export monthly summarized attendance report for ',
          children: [
            TextSpan(
              text: provider.selectedCompany?.name ?? 'N/A',
              style: textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
      details: details,
      modalNote: ModalNote(
        icon: Icons.info_outline_rounded,
        title: 'Export Details',
        note:
            'The exported report will include monthly summarized attendance data based on your current filter settings.',
      ),
      actions: _companyExportActions(
        context,
        loading: loading,
        hasPdf: provider.hasExportPermission,
        hasExcel: provider.hasExcelExportPermission,
        onExport: (excel) => context
            .read<AttendanceRecordProvider>()
            .downloadCompanyAttendanceReport(
              type: excel
                  ? CompanyReportType.monthlySummaryExcel
                  : CompanyReportType.monthlySummaryPdf,
              companyId: provider.selectedCompany!.id,
              date: provider.selectedDate,
            ),
      ),
    );
  }
}

class ExportCompanyMonthlyCalendarModal extends StatelessWidget {
  const ExportCompanyMonthlyCalendarModal({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AttendanceRecordProvider>();
    final textTheme = Theme.of(context).textTheme;
    final selectedLocationId = provider.selectedLocationId;
    final selectedDepartmentId = provider.selectedDepartmentId;
    final selectedStatus = provider.selectedStatus;

    final selectedLocation = selectedLocationId == null
        ? null
        : provider.filterLocations.firstWhere(
            (location) => location.id == selectedLocationId,
          );
    final selectedDepartment = selectedDepartmentId == null
        ? null
        : provider.filterDepartments.firstWhere(
            (department) => department.id == selectedDepartmentId,
          );

    final locationName = selectedLocation == null
        ? 'All Locations'
        : nameWithCode(selectedLocation.name, selectedLocation.locationCode);
    final departmentName = selectedDepartment == null
        ? 'All Departments'
        : nameWithCode(
            selectedDepartment.name,
            selectedDepartment.departmentCode,
          );
    final statusName = selectedStatus == null
        ? 'All Statuses'
        : provider.statusChoices[selectedStatus] ?? selectedStatus;

    final details = <String, String>{
      'Company': provider.selectedCompany?.name ?? 'N/A',
      'Report Type': 'Monthly Calendar',
      'Month': dateFormat('MMMM yyyy').format(provider.selectedDate),
      'Location': locationName,
      'Department': departmentName,
      'Status Filter': statusName,
    };

    final loading = provider.attendanceReportStatus == DataUiStatus.loading;

    return ExportReportGenericModal(
      modalTitle: 'Export Monthly Report - Calendar',
      icon: Icons.calendar_month_outlined,
      iconColor: Colors.amber,
      title: 'Monthly Calendar Report',
      subTitle: RichText(
        textAlign: TextAlign.center,
        text: TextSpan(
          style: textTheme.bodySmall,
          text: 'Export monthly calendar attendance report for ',
          children: [
            TextSpan(
              text: provider.selectedCompany?.name ?? 'N/A',
              style: textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
      details: details,
      modalNote: ModalNote(
        icon: Icons.info_outline_rounded,
        title: 'Export Details',
        note:
            'The exported report will include monthly calendar attendance data based on your current filter settings.',
      ),
      actions: _companyExportActions(
        context,
        loading: loading,
        hasPdf: provider.hasExportPermission,
        hasExcel: provider.hasExcelExportPermission,
        onExport: (excel) => context
            .read<AttendanceRecordProvider>()
            .downloadCompanyAttendanceReport(
              type: excel
                  ? CompanyReportType.monthlyCalendarExcel
                  : CompanyReportType.monthlyCalendarPdf,
              companyId: provider.selectedCompany!.id,
              date: provider.selectedDate,
            ),
      ),
    );
  }
}

class ExportCompanyCustomRangeModal extends StatefulWidget {
  const ExportCompanyCustomRangeModal({super.key});

  @override
  State<ExportCompanyCustomRangeModal> createState() =>
      _ExportCompanyCustomRangeModalState();
}

class _ExportCompanyCustomRangeModalState
    extends State<ExportCompanyCustomRangeModal> {
  DateTime? _startDate;
  DateTime? _endDate;

  Future<void> _pickDate(bool start) async {
    final now = DateUtils.dateOnly(DateTime.now());
    final picked = await showAppDatePicker(
      context: context,
      initialDate: start
          ? (_startDate ?? _endDate ?? now)
          : (_endDate ?? _startDate ?? now),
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
    if (_startDate == null || _endDate == null) return;
    final provider = context.read<AttendanceRecordProvider>();
    await provider.downloadCompanyAttendanceReport(
      type: excel
          ? CompanyReportType.customRangeExcel
          : CompanyReportType.customRangePdf,
      companyId: provider.selectedCompany!.id,
      startDate: _startDate,
      endDate: _endDate,
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AttendanceRecordProvider>();
    final loading = provider.attendanceReportStatus == DataUiStatus.loading;
    final selectedLocationId = provider.selectedLocationId;
    final selectedDepartmentId = provider.selectedDepartmentId;

    final selectedLocation = selectedLocationId == null
        ? null
        : provider.filterLocations.firstWhere(
            (location) => location.id == selectedLocationId,
          );
    final selectedDepartment = selectedDepartmentId == null
        ? null
        : provider.filterDepartments.firstWhere(
            (department) => department.id == selectedDepartmentId,
          );

    final locationName = selectedLocation == null
        ? 'All Locations'
        : nameWithCode(selectedLocation.name, selectedLocation.locationCode);
    final departmentName = selectedDepartment == null
        ? 'All Departments'
        : nameWithCode(
            selectedDepartment.name,
            selectedDepartment.departmentCode,
          );

    final details = <String, String>{
      'Company': provider.selectedCompany?.name ?? 'N/A',
      'Location': locationName,
      'Department': departmentName,
    };

    return ExportReportGenericModal(
      modalTitle: 'Custom Range Export - Company',
      icon: Icons.history,
      iconColor: Colors.teal,
      title: 'Export Company Custom Range Report',
      details: details,
      modalNote: (_startDate != null && _endDate != null)
          ? selectedRangeNote(_startDate!, _endDate!)
          : null,
      actions: _companyExportActions(
        context,
        loading: loading,
        hasPdf: provider.hasExportPermission,
        hasExcel: provider.hasExcelExportPermission,
        canExport: _startDate != null && _endDate != null,
        onExport: _export,
      ),
      child: LayoutBuilder(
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
    );
  }
}
