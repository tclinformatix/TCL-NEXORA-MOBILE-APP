import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/general/app_pickers.dart';

import '../../../models/attendance/manual_attendance_models.dart';
import '../../../providers/attendanceProviders/manual_attendance_provider.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';

/// Create / edit modal for a single employee's manual attendance record.
///
/// The modal validates locally and `Navigator.pop`s a payload map — the
/// caller (`ManualAttendanceScreen`) awaits it and calls
/// `provider.createAttendance` / `provider.updateAttendance`.
class ManualAttendanceFormModal extends StatefulWidget {
  final bool isEdit;

  /// For edit mode: the employee whose record is being edited.
  final ManualAttendanceListItemModel? item;

  const ManualAttendanceFormModal({super.key, required this.isEdit, this.item});

  @override
  State<ManualAttendanceFormModal> createState() =>
      _ManualAttendanceFormModalState();
}

class _ManualAttendanceFormModalState extends State<ManualAttendanceFormModal> {
  final _checkInLocationController = TextEditingController();
  final _checkOutLocationController = TextEditingController();
  final _notesController = TextEditingController();
  final _checkInTimeController = TextEditingController();
  final _checkOutTimeController = TextEditingController();
  final _employeeSearchController = TextEditingController();
  final _dateController = TextEditingController();

  Timer? _employeeSearchDebounce;

  String? _selectedEmployeeId;
  DateTime _date = DateTime.now();
  String? _selectedStatus;
  TimeOfDay? _checkInTime;
  TimeOfDay? _checkOutTime;
  int? _newLeaveId;

  String? _originalStatus;
  int? _originalLeaveId;

  bool get _isOnLeave => _selectedStatus == 'on_leave';

  /// When the modal was opened from a specific row (edit, or "add record" for
  /// an employee with no record yet on the filtered date), the employee and
  /// date are already determined and shown read-only. Only the FAB "Add"
  /// entry (no [widget.item]) offers the employee / date pickers.
  bool get _employeeFixed => widget.item != null;

  @override
  void initState() {
    super.initState();
    _employeeSearchController.addListener(_onEmployeeSearchChanged);

    final provider = context.read<ManualAttendanceProvider>();
    _date = provider.selectedDate;

    final item = widget.item;
    if (item != null) {
      _selectedEmployeeId = item.employeeId;
      final record = item.attendanceRecord;
      if (record != null) {
        _date = DateTime.tryParse(record.date) ?? _date;
        _selectedStatus = record.status.isEmpty ? null : record.status;
        _originalStatus = _selectedStatus;
        _originalLeaveId = record.leave?.id;
        _checkInTime = _toLocalTimeOfDay(record.checkInTime);
        _checkOutTime = _toLocalTimeOfDay(record.checkOutTime);
        _checkInTimeController.text = _formatTimeDisplay(_checkInTime);
        _checkOutTimeController.text = _formatTimeDisplay(_checkOutTime);
        _checkInLocationController.text = record.checkInLocation ?? '';
        _checkOutLocationController.text = record.checkOutLocation ?? '';
        _notesController.text = record.manuallyAttendanceNotes ?? '';
      }
    }

    _dateController.text = _formatDateDisplay(_date);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<ManualAttendanceProvider>().loadFormEntities();
    });
  }

  @override
  void dispose() {
    _checkInLocationController.dispose();
    _checkOutLocationController.dispose();
    _notesController.dispose();
    _checkInTimeController.dispose();
    _checkOutTimeController.dispose();
    _employeeSearchController.dispose();
    _dateController.dispose();
    _employeeSearchDebounce?.cancel();
    super.dispose();
  }

  void _onEmployeeSearchChanged() {
    _employeeSearchDebounce?.cancel();
    _employeeSearchDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context.read<ManualAttendanceProvider>().searchFormEmployees(
        _employeeSearchController.text,
      );
    });
  }

  TimeOfDay? _toLocalTimeOfDay(DateTime? dt) {
    if (dt == null) return null;
    final local = dt.toLocal();
    return TimeOfDay(hour: local.hour, minute: local.minute);
  }

  String _formatTimeDisplay(TimeOfDay? t) {
    if (t == null) return '';
    final hour12 = t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod;
    final h = hour12.toString().padLeft(2, '0');
    final m = t.minute.toString().padLeft(2, '0');
    final period = t.period == DayPeriod.am ? 'AM' : 'PM';
    return '$h:$m $period';
  }

  String _formatTimeForApi(TimeOfDay t) {
    final h = t.hour.toString().padLeft(2, '0');
    final m = t.minute.toString().padLeft(2, '0');
    return '$h:$m:00';
  }

  Future<void> _pickDate() async {
    final picked = await showAppDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      _date = picked;
      _dateController.text = _formatDateDisplay(picked);
    });
  }

  Future<void> _pickCheckInTime() async {
    final picked = await showAppTimePicker(
      context: context,
      initialTime: _checkInTime ?? TimeOfDay.now(),
    );
    if (picked == null) return;
    setState(() {
      _checkInTime = picked;
      _checkInTimeController.text = _formatTimeDisplay(picked);
    });
  }

  Future<void> _pickCheckOutTime() async {
    final picked = await showAppTimePicker(
      context: context,
      initialTime: _checkOutTime ?? TimeOfDay.now(),
    );
    if (picked == null) return;
    setState(() {
      _checkOutTime = picked;
      _checkOutTimeController.text = _formatTimeDisplay(picked);
    });
  }

  void _submit(ManualAttendanceProvider provider) {
    if (_selectedEmployeeId == null || _selectedEmployeeId!.isEmpty) {
      CustomToast.showToast('Select an employee', type: ToastType.warning);
      return;
    }
    if (_selectedStatus == null) {
      CustomToast.showToast('Select a status', type: ToastType.warning);
      return;
    }
    if (_isOnLeave && _newLeaveId == null) {
      CustomToast.showToast('Select a leave type', type: ToastType.warning);
      return;
    }

    final companyId = provider.selectedCompanyId;
    if (companyId == null) {
      CustomToast.showToast('No company selected', type: ToastType.warning);
      return;
    }

    final dateStr =
        '${_date.year.toString().padLeft(4, '0')}-'
        '${_date.month.toString().padLeft(2, '0')}-'
        '${_date.day.toString().padLeft(2, '0')}';

    // The `status` value is sent as the raw key from the utils `status` map
    // (e.g. `on_leave`) — that's the same key the list endpoint's `status`
    // filter expects.
    final payload = <String, dynamic>{
      'employee_id': _selectedEmployeeId,
      'date': dateStr,
      'status': _selectedStatus,
      'check_in_time': _checkInTime == null
          ? null
          : _formatTimeForApi(_checkInTime!),
      'check_out_time': _checkOutTime == null
          ? null
          : _formatTimeForApi(_checkOutTime!),
      'check_in_location': _checkInLocationController.text.trim().isEmpty
          ? null
          : _checkInLocationController.text.trim(),
      'check_out_location': _checkOutLocationController.text.trim().isEmpty
          ? null
          : _checkOutLocationController.text.trim(),
      'manually_attendance_notes': _notesController.text.trim().isEmpty
          ? null
          : _notesController.text.trim(),
    };

    if (widget.isEdit) {
      if (_isOnLeave) payload['new_leave_id'] = _newLeaveId;
      if (_originalStatus == 'on_leave' &&
          _selectedStatus != 'on_leave' &&
          _originalLeaveId != null) {
        payload['old_leave_id'] = _originalLeaveId;
      }
    } else {
      payload['company_id'] = companyId;
      if (_isOnLeave) payload['new_leave_id'] = _newLeaveId;
    }

    Navigator.pop(context, payload);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ManualAttendanceProvider>();

    final statusEntries = provider.statusChoices.entries.toList();

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 8,
          bottom: MediaQuery.viewInsetsOf(context).bottom + 8,
        ),
        child: CustomScrollView(
          slivers: [
            ModalHeaderSliverAppBar(
              icon: widget.isEdit
                  ? Icons.edit_note_rounded
                  : Icons.add_circle_outline_rounded,
              title: widget.isEdit
                  ? 'Edit Manual Attendance'
                  : 'Add Manual Attendance',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  if (_employeeFixed) ...[
                    _readOnlyField(
                      label: 'Employee',
                      value:
                          '${widget.item?.fullName ?? ''} '
                                  '(${widget.item?.employeeId ?? ''})'
                              .trim(),
                    ),
                    const SizedBox(height: 16),
                    _readOnlyField(
                      label: 'Date',
                      value: _formatDateDisplay(_date),
                    ),
                  ] else ...[
                    EntityFilterDropdown<ManualAttendanceEmployeeRefModel>(
                      isRequired: true,
                      label: 'Employee',
                      icon: Icons.person_outline_rounded,
                      defaultValue: 'Select Employee',
                      items: provider.formEmployees,
                      displayText: (e) => '${e.fullName} (${e.employeeId})',
                      idOf: (e) => e.employeeId,
                      selectedId: _selectedEmployeeId,
                      searchController: _employeeSearchController,
                      isLoading: provider.formEmployeesLoading,
                      hasMore: provider.formEmployeesHasMore,
                      isLoadingMore: provider.formEmployeesLoadingMore,
                      onLoadMore: provider.loadMoreFormEmployees,
                      onChanged: (id) {
                        setState(() => _selectedEmployeeId = id as String?);
                        _employeeSearchController.clear();
                      },
                    ),
                    const SizedBox(height: 16),
                    CustomTextFormField(
                      controller: _dateController,
                      label: 'Date',
                      isRequired: true,
                      isReadOnly: true,
                      hint: 'Select date',
                      suffixIcon: const Icon(
                        Icons.calendar_today_outlined,
                        size: 18,
                      ),
                      onTap: _pickDate,
                    ),
                  ],
                  const SizedBox(height: 16),

                  EntityFilterDropdown<MapEntry<String, String>>(
                    isRequired: true,
                    label: 'Status',
                    icon: Icons.flag_outlined,
                    defaultValue: 'Select Status',
                    items: statusEntries,
                    displayText: (e) => e.value,
                    idOf: (e) => e.key,
                    selectedId: _selectedStatus,
                    onChanged: (id) =>
                        setState(() => _selectedStatus = id as String?),
                  ),

                  if (_isOnLeave) ...[
                    const SizedBox(height: 16),
                    EntityFilterDropdown<ManualAttendanceLeavePolicyModel>(
                      isRequired: true,
                      label: 'Leave Type',
                      icon: Icons.event_busy_outlined,
                      defaultValue: 'Select Leave Type',
                      items: provider.formLeavePolicies,
                      displayText: (l) => l.leaveType,
                      idOf: (l) => l.id,
                      selectedId: _newLeaveId,
                      isLoading: provider.formLeavePoliciesLoading,
                      hasMore: provider.formLeavePoliciesHasMore,
                      isLoadingMore: provider.formLeavePoliciesLoadingMore,
                      onLoadMore: provider.loadMoreFormLeavePolicies,
                      onChanged: (id) =>
                          setState(() => _newLeaveId = id as int?),
                    ),
                  ],
                  const SizedBox(height: 16),

                  LayoutBuilder(
                    builder: (context, constraints) {
                      final inField = CustomTextFormField(
                        controller: _checkInTimeController,
                        label: 'Check In Time',
                        hint: 'Select time',
                        isReadOnly: true,
                        suffixIcon: const Icon(
                          Icons.access_time_rounded,
                          size: 18,
                        ),
                        onTap: _pickCheckInTime,
                      );
                      final outField = CustomTextFormField(
                        controller: _checkOutTimeController,
                        label: 'Check Out Time',
                        hint: 'Select time',
                        isReadOnly: true,
                        suffixIcon: const Icon(
                          Icons.access_time_rounded,
                          size: 18,
                        ),
                        onTap: _pickCheckOutTime,
                      );
                      if (constraints.maxWidth > 500) {
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: inField),
                            const SizedBox(width: 16),
                            Expanded(child: outField),
                          ],
                        );
                      }
                      return Column(
                        children: [
                          inField,
                          const SizedBox(height: 16),
                          outField,
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: () => setState(() {
                        _checkInTime = null;
                        _checkOutTime = null;
                        _checkInTimeController.clear();
                        _checkOutTimeController.clear();
                      }),
                      icon: const Icon(Icons.clear_rounded, size: 16),
                      label: const Text('Clear times'),
                    ),
                  ),
                  const SizedBox(height: 8),

                  CustomTextFormField(
                    controller: _checkInLocationController,
                    label: 'Check In Location',
                    hint: 'e.g. Head Office',
                  ),
                  const SizedBox(height: 16),
                  CustomTextFormField(
                    controller: _checkOutLocationController,
                    label: 'Check Out Location',
                    hint: 'e.g. Head Office',
                  ),
                  const SizedBox(height: 16),
                  CustomTextFormField(
                    controller: _notesController,
                    label: 'Notes',
                    hint: 'Reason for manual entry',
                    maxLines: 3,
                  ),
                  const SizedBox(height: 24),

                  ElevatedButton.icon(
                    onPressed: () => _submit(provider),
                    icon: Icon(
                      widget.isEdit
                          ? Icons.check_circle_outline_rounded
                          : Icons.save_rounded,
                    ),
                    label: Text(widget.isEdit ? 'Update' : 'Create'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _readOnlyField({required String label, required String value}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 4),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.grey.withAlpha(30),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            value.isEmpty ? '-' : value,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }

  String _formatDateDisplay(DateTime d) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${months[d.month - 1]} ${d.day.toString().padLeft(2, '0')}, ${d.year}';
  }
}
