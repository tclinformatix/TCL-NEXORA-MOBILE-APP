import '../../utils/unfocus_control.dart';
import 'package:flutter_auto_size_text/flutter_auto_size_text.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/general/app_pickers.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../models/attendance/attendance_records_models.dart';
import '../../models/attendance/attendance_report_edit_models.dart';
import '../../models/attendance/manual_attendance_models.dart';
import '../../providers/attendanceProviders/employee_report_source.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_exception.dart';
import '../../utils/color_resolver.dart';
import '../../widgets/dialogs/confirmation_dialogs.dart';
import '../../widgets/filters/entity_filter_dropdown.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/show_toast_message.dart';
import '../../utils/date_formats.dart';

/// Edits the days of one employee's weekly or monthly attendance report and
/// saves every changed day together, all or nothing. Pushed over the report
/// sheet; pops `true` once saved.
class EmployeeAttendanceEditScreen extends StatefulWidget {
  final EmployeeReportAttendanceEditor editor;
  final int companyId;
  final String employeeId;
  final String employeeName;
  final String periodLabel;
  final List<WeeklyMonthlyAttendanceDataModel> days;
  final List<ManualAttendanceLeavePolicyModel> leavePolicies;

  const EmployeeAttendanceEditScreen({
    super.key,
    required this.editor,
    required this.companyId,
    required this.employeeId,
    required this.employeeName,
    required this.periodLabel,
    required this.days,
    required this.leavePolicies,
  });

  @override
  State<EmployeeAttendanceEditScreen> createState() =>
      _EmployeeAttendanceEditScreenState();
}

class _EmployeeAttendanceEditScreenState
    extends State<EmployeeAttendanceEditScreen> {
  final TextEditingController _remarks = TextEditingController();
  final Map<String, TextEditingController> _dayRemarks = {};
  final Map<String, AttendanceDayDraft> _drafts = {};
  final Map<String, String> _errors = {};

  /// Which days are open. Held here so it survives a card scrolling away.
  final Map<String, ExpansibleController> _expansion = {};
  bool _saving = false;

  @override
  void dispose() {
    _remarks.dispose();
    for (final controller in _dayRemarks.values) {
      controller.dispose();
    }
    for (final controller in _expansion.values) {
      controller.dispose();
    }
    super.dispose();
  }

  ExpansibleController _expansionOf(String key) =>
      _expansion.putIfAbsent(key, ExpansibleController.new);

  String? _lockReason(WeeklyMonthlyAttendanceDataModel day) =>
      reportDayLockReason(day, canUpdate: widget.editor.canUpdateAttendance);

  AttendanceDayDraft _draftOf(WeeklyMonthlyAttendanceDataModel day) =>
      _drafts[reportDayKey(day.date)] ?? AttendanceDayDraft.of(day);

  bool _isChanged(WeeklyMonthlyAttendanceDataModel day) =>
      _lockReason(day) == null && _draftOf(day).differsFrom(day);

  List<WeeklyMonthlyAttendanceDataModel> get _changedDays =>
      widget.days.where(_isChanged).toList(growable: false);

  void _setDraft(String key, AttendanceDayDraft draft) {
    setState(() {
      _drafts[key] = draft;
      _errors.remove(key);
    });
  }

  void _resetDay(String key) {
    setState(() {
      _drafts.remove(key);
      _errors.remove(key);
      _dayRemarks[key]?.clear();
    });
  }

  void _showRowErrors(Map<String, String> errors) {
    setState(() {
      _errors
        ..clear()
        ..addAll(errors);
    });
    for (final key in errors.keys) {
      _expansionOf(key).expand();
    }
  }

  Future<void> _save() async {
    final changed = _changedDays;
    if (changed.isEmpty) return;

    final invalid = <String, String>{};
    for (final day in changed) {
      final error = _draftOf(day).validate(_remarks.text);
      if (error != null) invalid[reportDayKey(day.date)] = error;
    }
    if (invalid.isNotEmpty) {
      _showRowErrors(invalid);
      CustomToast.showToast(
        'Fix ${invalid.length} day(s) before saving',
        type: ToastType.warning,
      );
      return;
    }

    unfocusControl();
    setState(() => _saving = true);
    try {
      final result = await widget.editor.saveAttendanceDays(
        companyId: widget.companyId,
        employeeId: widget.employeeId,
        remarks: _remarks.text.trim(),
        rows: [for (final day in changed) _draftOf(day).toRow(day.date)],
      );
      CustomToast.showToast(
        'Attendance saved: ${result.updated} updated, ${result.created} created',
      );
      if (mounted) Navigator.pop(context, true);
      return;
    } on ApiException catch (e) {
      if (!mounted) return;
      final rowErrors = reportRowErrors(e.details);
      if (rowErrors.isNotEmpty) _showRowErrors(rowErrors);
      CustomToast.showToast(
        rowErrors.isNotEmpty
            ? 'Nothing was saved: ${rowErrors.length} day(s) have errors'
            : e.message ?? 'Failed to save attendance',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    if (mounted) setState(() => _saving = false);
  }

  Future<void> _confirmDiscard() async {
    final discard = await showAppDialog<bool>(
      context: context,
      builder: (dialogContext) => ActionConfirmationDialog(
        icon: Icons.warning_amber_rounded,
        primaryColor: Colors.orange,
        title: 'Discard changes?',
        subtitle: 'Your changes to these days will be lost.',
        isIrreversible: false,
        confirmLabel: 'Discard',
        confirmIcon: Icons.delete_outline_rounded,
        onConfirm: () => Navigator.pop(dialogContext, true),
      ),
    );
    if (discard == true && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final changed = _changedDays.length;
    return PopScope(
      canPop: changed == 0 && !_saving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_saving) _confirmDiscard();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Edit Attendance', style: textTheme.titleMedium),
              AutoSizeText(
                '${widget.employeeName} • ${widget.periodLabel}',
                style: textTheme.labelLarge,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: widget.days.length + 1,
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: CustomTextFormField(
                          controller: _remarks,
                          label: 'Remarks',
                          isRequired: true,
                          hint: 'Why is this attendance being changed?',
                          minLines: 2,
                          maxLines: 4,
                          onChanged: (_) => setState(_errors.clear),
                        ),
                      );
                    }
                    return _dayCard(widget.days[index - 1]);
                  },
                ),
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Row(
                  spacing: 12,
                  children: [
                    Expanded(
                      child: Text(
                        '$changed day${changed == 1 ? '' : 's'} changed',
                        style: textTheme.labelLarge,
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: changed == 0 || _saving ? null : _save,
                      icon: _saving
                          ? const SizedBox.square(
                              dimension: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.save_rounded),
                      label: const Text('Save'),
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

  Widget _dayCard(WeeklyMonthlyAttendanceDataModel day) {
    final key = reportDayKey(day.date);
    final lockReason = _lockReason(day);
    final draft = _draftOf(day);
    final changed = _isChanged(day);
    final error = _errors[key];

    return Card(
      key: ValueKey('attendance-day-$key'),
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedSuperellipseBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: error != null
              ? AppTheme.dangerColor
              : changed
              ? Colors.amber
              : Theme.of(context).dividerColor.withAlpha(80),
          width: error != null || changed ? 1.5 : 1,
        ),
      ),
      child: lockReason != null
          ? _dayHeader(day, draft, error, lockReason: lockReason)
          : Expansible(
              controller: _expansionOf(key),
              headerBuilder: (context, animation) => InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () {
                  final expansion = _expansionOf(key);
                  expansion.isExpanded
                      ? expansion.collapse()
                      : expansion.expand();
                },
                child: _dayHeader(day, draft, error, expansion: animation),
              ),
              bodyBuilder: (context, animation) => Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                child: SizedBox(
                  width: double.infinity,
                  child: _dayEditor(day, key, draft, changed),
                ),
              ),
            ),
    );
  }

  /// A day's summary. A locked one shows why; any other an arrow that turns
  /// with [expansion].
  Widget _dayHeader(
    WeeklyMonthlyAttendanceDataModel day,
    AttendanceDayDraft draft,
    String? error, {
    String? lockReason,
    Animation<double>? expansion,
  }) {
    final textTheme = Theme.of(context).textTheme;
    final locked = lockReason != null;
    final statusLabel = locked
        ? day.status
        : reportAttendanceStatuses[draft.status] ??
              (draft.status.isEmpty ? 'No Record' : draft.status);
    final times = locked
        ? 'In ${day.clockIn}  •  Out ${day.clockOut}'
        : draft.takesTimes
        ? 'In ${_displayTime(draft.checkIn)}  •  '
              'Out ${_displayTime(draft.checkOut)}'
        : 'No check-in or check-out';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          Row(
            spacing: 8,
            children: [
              Expanded(
                child: Text(
                  '${dateFormat('MMM dd').format(day.date)} '
                  '• ${day.weekday}'
                  '${day.isHoliday ? ' • Holiday' : ''}'
                  '${day.isWeekend ? ' • Weekend' : ''}',
                  style: textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              GenericChip(
                label: statusLabel,
                color: ColorResolver.attendanceStatusColor(
                  locked ? day.rawStatus ?? '' : draft.status,
                ),
              ),
            ],
          ),
          Row(
            spacing: 8,
            children: [
              Expanded(child: Text(times, style: textTheme.labelLarge)),
              if (expansion == null)
                const Icon(Icons.lock_outline_rounded, size: 18)
              else
                RotationTransition(
                  turns: Tween<double>(begin: 0, end: 0.5).animate(expansion),
                  child: const Icon(Icons.expand_more_rounded, size: 18),
                ),
            ],
          ),
          if (lockReason != null)
            Text(
              lockReason,
              style: textTheme.labelMedium?.copyWith(
                fontStyle: FontStyle.italic,
              ),
            ),
          if (error != null)
            Text(
              error,
              style: textTheme.labelLarge?.copyWith(
                color: AppTheme.dangerColor,
              ),
            ),
        ],
      ),
    );
  }

  Widget _dayEditor(
    WeeklyMonthlyAttendanceDataModel day,
    String key,
    AttendanceDayDraft draft,
    bool changed,
  ) {
    // The day's own leave may no longer be eligible (this very day used up the
    // balance); it stays selectable so the row stays valid.
    final policies = [
      if (day.leaveId != null &&
          !widget.leavePolicies.any((policy) => policy.id == day.leaveId))
        ManualAttendanceLeavePolicyModel(
          id: day.leaveId!,
          leaveType: day.leaveTypeName ?? 'Current leave',
        ),
      ...widget.leavePolicies,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        EntityFilterDropdown<MapEntry<String, String>>(
          label: 'Status',
          icon: Icons.flag_outlined,
          isRequired: true,
          defaultValue: 'Select Status',
          items: reportAttendanceStatuses.entries.toList(),
          displayText: (entry) => entry.value,
          idOf: (entry) => entry.key,
          selectedId: draft.status.isEmpty ? null : draft.status,
          // Clearing goes back to what the day had.
          onChanged: (id) => _setDraft(
            key,
            id is String
                ? draft.withStatus(id, day)
                : AttendanceDayDraft.of(day).copyWith(remarks: draft.remarks),
          ),
        ),
        if (draft.status == 'on_leave')
          EntityFilterDropdown<ManualAttendanceLeavePolicyModel>(
            label: 'Leave Type',
            icon: Icons.event_busy_outlined,
            isRequired: true,
            defaultValue: 'Select Leave Type',
            items: policies,
            displayText: (policy) => policy.leaveType,
            idOf: (policy) => policy.id,
            selectedId: draft.leaveId,
            onChanged: (id) => _setDraft(key, draft.withLeave(id as int?)),
          ),
        if (draft.takesTimes)
          Row(
            spacing: 12,
            children: [
              Expanded(
                child: _timeField(
                  label: 'Check In',
                  value: draft.checkIn,
                  onPicked: (time) =>
                      _setDraft(key, draft.copyWith(checkIn: time)),
                ),
              ),
              Expanded(
                child: _timeField(
                  label: 'Check Out',
                  value: draft.checkOut,
                  onPicked: (time) =>
                      _setDraft(key, draft.copyWith(checkOut: time)),
                ),
              ),
            ],
          ),
        CustomTextFormField(
          controller: _dayRemarks.putIfAbsent(key, TextEditingController.new),
          label: 'Day Remark',
          hint: 'Optional, instead of the remarks above',
          onChanged: (value) =>
              _setDraft(key, _draftOf(day).copyWith(remarks: value ?? '')),
        ),
        if (changed)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => _resetDay(key),
              icon: const Icon(Icons.undo_rounded, size: 16),
              label: const Text('Reset day'),
            ),
          ),
      ],
    );
  }

  Widget _timeField({
    required String label,
    required String value,
    required ValueChanged<String> onPicked,
  }) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        Text(label, style: textTheme.labelLarge),
        OutlinedButton.icon(
          onPressed: () async {
            final picked = await showAppTimePicker(
              context: context,
              initialTime: _parseTime(value) ?? TimeOfDay.now(),
            );
            if (picked == null || !mounted) return;
            onPicked(
              '${picked.hour.toString().padLeft(2, '0')}:'
              '${picked.minute.toString().padLeft(2, '0')}',
            );
          },
          icon: const Icon(Icons.access_time_rounded, size: 16),
          label: Text(_displayTime(value)),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(44),
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      ],
    );
  }
}

TimeOfDay? _parseTime(String value) {
  final parts = value.split(':');
  if (parts.length < 2) return null;
  final hour = int.tryParse(parts[0]);
  final minute = int.tryParse(parts[1]);
  if (hour == null || minute == null) return null;
  return TimeOfDay(hour: hour, minute: minute);
}

/// `HH:mm` as `hh:mm AM`, or a dash when unset.
String _displayTime(String value) {
  final time = _parseTime(value);
  if (time == null) return '--:--';
  return dateFormat(
    'hh:mm a',
  ).format(DateTime(2000, 1, 1, time.hour, time.minute));
}
