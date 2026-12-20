import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/general/app_pickers.dart';

import '../../../models/attendance/manual_attendance_models.dart';
import '../../../providers/attendanceProviders/manual_attendance_provider.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/filters/company_filter_dropdown.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/filters/multi_select_searchable_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../../../utils/date_formats.dart';

/// Bulk-update existing manual attendance records for a set of employees
/// over a date range. Guarded by the `update` permission.
///
/// Validates locally and calls `provider.submitBulkUpdate`; on a clean run
/// it closes itself, otherwise it stays open and shows the per-row errors.
class ManualAttendanceBulkUpdateModal extends StatefulWidget {
  const ManualAttendanceBulkUpdateModal({super.key});

  @override
  State<ManualAttendanceBulkUpdateModal> createState() =>
      _ManualAttendanceBulkUpdateModalState();
}

class _ManualAttendanceBulkUpdateModalState
    extends State<ManualAttendanceBulkUpdateModal> {
  final _startDateController = TextEditingController();
  final _endDateController = TextEditingController();
  final _checkInController = TextEditingController();
  final _checkOutController = TextEditingController();
  final _checkInLocationController = TextEditingController(
    text: 'Manual Entry',
  );
  final _checkOutLocationController = TextEditingController(
    text: 'Manual Entry',
  );
  final _remarksController = TextEditingController();
  final _employeeSearchController = TextEditingController();

  Timer? _employeeSearchDebounce;

  int? _companyId;
  DateTime _startDate = DateTime.now();
  DateTime _endDate = DateTime.now();
  int? _locationId;
  int? _departmentId;
  final List<ManualAttendanceEmployeeRefModel> _selectedEmployees = [];
  String? _status;
  TimeOfDay _checkIn = const TimeOfDay(hour: 9, minute: 0);
  TimeOfDay _checkOut = const TimeOfDay(hour: 18, minute: 0);

  @override
  void initState() {
    super.initState();

    final provider = context.read<ManualAttendanceProvider>();
    _companyId = provider.selectedCompanyId;
    final statusKeys = provider.statusChoices.keys.toList();
    _status = statusKeys.contains('present')
        ? 'present'
        : (statusKeys.isEmpty ? null : statusKeys.first);

    _startDateController.text = _fmtDate(_startDate);
    _endDateController.text = _fmtDate(_endDate);
    _checkInController.text = _fmtTime(_checkIn);
    _checkOutController.text = _fmtTime(_checkOut);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final p = context.read<ManualAttendanceProvider>();
      p.resetBulkUpdateState();
      final companyId = _companyId;
      if (companyId == null) return;
      // One utils call — locations + departments + employees, employees
      // scoped to the start date.
      p.loadBulkForm(companyId: companyId, date: _apiDate(_startDate));
    });
  }

  @override
  void dispose() {
    _startDateController.dispose();
    _endDateController.dispose();
    _checkInController.dispose();
    _checkOutController.dispose();
    _checkInLocationController.dispose();
    _checkOutLocationController.dispose();
    _remarksController.dispose();
    _employeeSearchController.dispose();
    _employeeSearchDebounce?.cancel();
    super.dispose();
  }

  String _fmtDate(DateTime d) => dateFormat('dd/MM/yyyy').format(d);

  String _apiDate(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

  String _fmtTime(TimeOfDay t) {
    final hour12 = t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod;
    final h = hour12.toString().padLeft(2, '0');
    final m = t.minute.toString().padLeft(2, '0');
    return '$h:$m ${t.period == DayPeriod.am ? 'AM' : 'PM'}';
  }

  String _apiTime(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}:00';

  ManualAttendanceProvider get _provider =>
      context.read<ManualAttendanceProvider>();

  String get _apiStartDate => _apiDate(_startDate);

  void _onCompanyChanged(int? id) {
    setState(() {
      _companyId = id;
      _locationId = null;
      _departmentId = null;
      _selectedEmployees.clear();
    });
    _employeeSearchController.clear();
    final companyId = _companyId;
    if (companyId != null) {
      _provider.loadBulkForm(companyId: companyId, date: _apiStartDate);
    }
  }

  void _onLocationChanged(int? id) {
    setState(() {
      _locationId = id;
      _departmentId = null;
      _selectedEmployees.clear();
    });
    _employeeSearchController.clear();
    final companyId = _companyId;
    if (companyId == null) return;
    _provider.reloadBulkFormForLocation(
      companyId: companyId,
      locationId: _locationId,
      date: _apiStartDate,
    );
  }

  void _onDepartmentChanged(int? id) {
    setState(() {
      _departmentId = id;
      _selectedEmployees.clear();
    });
    final companyId = _companyId;
    if (companyId == null) return;
    _provider.reloadBulkFormEmployees(
      companyId: companyId,
      locationId: _locationId,
      departmentId: _departmentId,
      date: _apiStartDate,
    );
  }

  /// The employee list is date-dependent — re-fetch it (keeping any active
  /// search) when the start date changes.
  void _reloadEmployeesForDate() {
    final companyId = _companyId;
    if (companyId == null) return;
    _provider.reloadBulkFormEmployees(
      companyId: companyId,
      locationId: _locationId,
      departmentId: _departmentId,
      date: _apiStartDate,
    );
  }

  void _onEmployeeSearch(String query) {
    _employeeSearchDebounce?.cancel();
    _employeeSearchDebounce = Timer(const Duration(milliseconds: 500), () {
      final companyId = _companyId;
      if (!mounted || companyId == null) return;
      _provider.reloadBulkFormEmployees(
        companyId: companyId,
        locationId: _locationId,
        departmentId: _departmentId,
        date: _apiStartDate,
        search: query,
      );
    });
  }

  Future<void> _pickDate({required bool isStart}) async {
    final picked = await showAppDatePicker(
      context: context,
      initialDate: isStart ? _startDate : _endDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      if (isStart) {
        _startDate = picked;
        _startDateController.text = _fmtDate(picked);
        if (_endDate.isBefore(picked)) {
          _endDate = picked;
          _endDateController.text = _fmtDate(picked);
        }
      } else {
        _endDate = picked;
        _endDateController.text = _fmtDate(picked);
      }
    });
    if (isStart) _reloadEmployeesForDate();
  }

  Future<void> _pickTime({required bool isCheckIn}) async {
    final picked = await showAppTimePicker(
      context: context,
      initialTime: isCheckIn ? _checkIn : _checkOut,
    );
    if (picked == null) return;
    setState(() {
      if (isCheckIn) {
        _checkIn = picked;
        _checkInController.text = _fmtTime(picked);
      } else {
        _checkOut = picked;
        _checkOutController.text = _fmtTime(picked);
      }
    });
  }

  Future<void> _submit() async {
    final companyId = _companyId;
    if (companyId == null) {
      CustomToast.showToast('Select a company', type: ToastType.warning);
      return;
    }
    if (_selectedEmployees.isEmpty) {
      CustomToast.showToast(
        'Select at least one employee',
        type: ToastType.warning,
      );
      return;
    }
    if (_status == null) {
      CustomToast.showToast('Select a status', type: ToastType.warning);
      return;
    }
    if (_endDate.isBefore(_startDate)) {
      CustomToast.showToast(
        'End date cannot be before start date',
        type: ToastType.warning,
      );
      return;
    }

    final payload = <String, dynamic>{
      'employee_ids': _selectedEmployees
          .map((e) => e.employeeId)
          .toList(growable: false),
      'start_date': _apiDate(_startDate),
      'end_date': _apiDate(_endDate),
      // Sent as the raw utils `status` key (e.g. `on_leave`).
      'status': _status,
      'check_in_time': _apiTime(_checkIn),
      'check_out_time': _apiTime(_checkOut),
      if (_checkInLocationController.text.trim().isNotEmpty)
        'check_in_location': _checkInLocationController.text.trim(),
      if (_checkOutLocationController.text.trim().isNotEmpty)
        'check_out_location': _checkOutLocationController.text.trim(),
      if (_remarksController.text.trim().isNotEmpty)
        'remarks': _remarksController.text.trim(),
    };

    final result = await _provider.submitBulkUpdate(payload);
    if (!mounted) return;
    if (result != null && !result.hasErrors) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ManualAttendanceProvider>();
    final statusEntries = provider.statusChoices.entries.toList();
    final result = provider.lastBulkUpdateResult;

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
              icon: Icons.edit_calendar_rounded,
              title: 'Bulk Update Attendance',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  CompanyFilterDropdown<ManualAttendanceCompanyModel>(
                    isRequired: true,
                    items: provider.filterCompanies,
                    displayText: (c) => c.name,
                    idOf: (c) => c.id,
                    selectedId: _companyId,
                    onChanged: (id) => _onCompanyChanged(id as int?),
                  ),
                  const SizedBox(height: 16),

                  _twoCol(
                    context,
                    left: _dateField(
                      label: 'Start Date',
                      controller: _startDateController,
                      onTap: () => _pickDate(isStart: true),
                    ),
                    right: _dateField(
                      label: 'End Date',
                      controller: _endDateController,
                      onTap: () => _pickDate(isStart: false),
                    ),
                  ),
                  const SizedBox(height: 16),

                  _twoCol(
                    context,
                    left: EntityFilterDropdown<ManualAttendanceLocationModel>(
                      label: 'Location',
                      icon: Icons.location_on_outlined,
                      defaultValue: 'All Locations',
                      enabled: _companyId != null,
                      isLoading: provider.bulkLocationsLoading,
                      items: provider.bulkLocations,
                      displayText: (l) => l.locationCode == null
                          ? l.name
                          : '${l.name} (${l.locationCode})',
                      idOf: (l) => l.id,
                      selectedId: _locationId,
                      onChanged: (id) => _onLocationChanged(id as int?),
                    ),
                    right:
                        EntityFilterDropdown<ManualAttendanceDepartmentModel>(
                          label: 'Department',
                          icon: Icons.groups_2_outlined,
                          defaultValue: 'All Departments',
                          enabled: _companyId != null,
                          isLoading: provider.bulkDepartmentsLoading,
                          items: provider.bulkDepartments,
                          displayText: (d) => d.departmentCode == null
                              ? d.name
                              : '${d.name} (${d.departmentCode})',
                          idOf: (d) => d.id,
                          selectedId: _departmentId,
                          onChanged: (id) => _onDepartmentChanged(id as int?),
                        ),
                  ),
                  const SizedBox(height: 16),

                  MultiSelectSearchableDropdown<
                    ManualAttendanceEmployeeRefModel
                  >(
                    label: 'Select Employees',
                    isRequired: true,
                    hint: 'Search by name or ID…',
                    searchHint: 'Search by name or ID…',
                    options: provider.bulkEmployees,
                    selectedItems: _selectedEmployees,
                    idOf: (e) => e.employeeId,
                    chipLabel: (e) =>
                        e.fullName.isEmpty ? e.employeeId : e.fullName,
                    isLoading: provider.bulkEmployeesLoading,
                    hasMore: provider.bulkEmployeesHasMore,
                    isLoadingMore: provider.bulkEmployeesLoadingMore,
                    searchController: _employeeSearchController,
                    onSearchChanged: _onEmployeeSearch,
                    onLoadMore: () {
                      final companyId = _companyId;
                      if (companyId == null) return;
                      provider.loadMoreBulkFormEmployees(
                        companyId: companyId,
                        locationId: _locationId,
                        departmentId: _departmentId,
                        date: _apiStartDate,
                      );
                    },
                    onChanged: (next) => setState(() {
                      _selectedEmployees
                        ..clear()
                        ..addAll(next);
                    }),
                    optionBuilder: (context, e, selected) =>
                        _EmployeeOption(employee: e),
                  ),
                  const SizedBox(height: 16),

                  EntityFilterDropdown<MapEntry<String, String>>(
                    label: 'Status',
                    icon: Icons.flag_outlined,
                    isRequired: true,
                    defaultValue: 'Select Status',
                    items: statusEntries,
                    displayText: (e) => e.value,
                    idOf: (e) => e.key,
                    selectedId: _status,
                    onChanged: (id) => setState(() => _status = id as String?),
                  ),
                  const SizedBox(height: 16),

                  _twoCol(
                    context,
                    left: _timeField(
                      label: 'Check In Time',
                      controller: _checkInController,
                      onTap: () => _pickTime(isCheckIn: true),
                    ),
                    right: _timeField(
                      label: 'Check Out Time',
                      controller: _checkOutController,
                      onTap: () => _pickTime(isCheckIn: false),
                    ),
                  ),
                  const SizedBox(height: 16),

                  _twoCol(
                    context,
                    left: CustomTextFormField(
                      controller: _checkInLocationController,
                      label: 'Check In Location',
                      hint: 'e.g. Head Office',
                    ),
                    right: CustomTextFormField(
                      controller: _checkOutLocationController,
                      label: 'Check Out Location',
                      hint: 'e.g. Head Office',
                    ),
                  ),
                  const SizedBox(height: 16),

                  CustomTextFormField(
                    controller: _remarksController,
                    label: 'Remarks',
                    hint: 'Enter remarks…',
                    maxLines: 3,
                  ),

                  if (result != null && result.errors.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    _errorsCard(context, result),
                  ],

                  const SizedBox(height: 24),
                  ElevatedButton.icon(
                    onPressed: provider.isBulkUpdating ? null : _submit,
                    icon: provider.isBulkUpdating
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.done_all_rounded),
                    label: Text(
                      provider.isBulkUpdating
                          ? 'Updating…'
                          : 'Bulk Update'
                                '${_selectedEmployees.isEmpty ? '' : ' (${_selectedEmployees.length})'}',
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

  Widget _twoCol(
    BuildContext context, {
    required Widget left,
    required Widget right,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth > 500) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: left),
              const SizedBox(width: 16),
              Expanded(child: right),
            ],
          );
        }
        return Column(children: [left, const SizedBox(height: 16), right]);
      },
    );
  }

  Widget _dateField({
    required String label,
    required TextEditingController controller,
    required VoidCallback onTap,
  }) {
    return CustomTextFormField(
      controller: controller,
      label: label,
      isRequired: true,
      isReadOnly: true,
      hint: 'Select date',
      suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
      onTap: onTap,
    );
  }

  Widget _timeField({
    required String label,
    required TextEditingController controller,
    required VoidCallback onTap,
  }) {
    return CustomTextFormField(
      controller: controller,
      label: label,
      isRequired: true,
      isReadOnly: true,
      hint: 'Select time',
      suffixIcon: const Icon(Icons.access_time_rounded, size: 18),
      onTap: onTap,
    );
  }

  Widget _errorsCard(
    BuildContext context,
    ManualAttendanceBulkUpdateResult result,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        color: AppTheme.dangerColor.withAlpha(30),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${result.errors.length} record(s) could not be updated '
            '(${result.totalUpdated} updated, ${result.totalCreated} created)',
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          ...result.errors.map(
            (e) => Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                '• ${e.display}',
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmployeeOption extends StatelessWidget {
  final ManualAttendanceEmployeeRefModel employee;

  const _EmployeeOption({required this.employee});

  @override
  Widget build(BuildContext context) {
    final subtitle = [
      employee.designation,
      employee.department,
    ].where((e) => e != null && e.isNotEmpty).join(' • ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 6,
          children: [
            Text(
              employee.fullName.isEmpty
                  ? employee.employeeId
                  : employee.fullName,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
            ),
            GenericChip(
              label: employee.employeeId,
              color: Colors.grey,
              fontSize: Theme.of(context).textTheme.labelMedium?.fontSize,
            ),
          ],
        ),
        if (subtitle.isNotEmpty)
          Text(
            subtitle,
            style: Theme.of(context).textTheme.labelLarge,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
      ],
    );
  }
}
