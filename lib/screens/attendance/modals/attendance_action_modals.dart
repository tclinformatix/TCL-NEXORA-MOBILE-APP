import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/general/app_pickers.dart';

import '../../../models/attendance/attendance_records_models.dart';
import '../../../providers/attendanceProviders/attendance_record_provider.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/attendance_records_utils.dart';

// ── Lock / Unlock Attendance Modal ────────────────────────────────────────────

class LockUnlockAttendanceModal extends StatefulWidget {
  final bool isLock;
  final String companyName;
  final DateTime initialStartDate;
  final DateTime initialEndDate;

  const LockUnlockAttendanceModal({
    super.key,
    required this.isLock,
    required this.companyName,
    required this.initialStartDate,
    required this.initialEndDate,
  });

  @override
  State<LockUnlockAttendanceModal> createState() =>
      _LockUnlockAttendanceModalState();
}

class _LockUnlockAttendanceModalState extends State<LockUnlockAttendanceModal> {
  final _startDateController = TextEditingController();
  final _endDateController = TextEditingController();

  late DateTime? _startDate;
  late DateTime? _endDate;

  @override
  void initState() {
    super.initState();
    _startDate = widget.initialStartDate;
    _endDate = widget.initialEndDate;
    _startDateController.text = DateFormat(
      'dd/MM/yyyy',
    ).format(widget.initialStartDate);
    _endDateController.text = DateFormat(
      'dd/MM/yyyy',
    ).format(widget.initialEndDate);
  }

  @override
  void dispose() {
    _startDateController.dispose();
    _endDateController.dispose();
    super.dispose();
  }

  Future<void> _pickStartDate() async {
    final now = DateTime.now();
    final picked = await showAppDatePicker(
      context: context,
      initialDate: _startDate ?? (_endDate ?? now),
      firstDate: DateTime(2000),
      lastDate: _endDate ?? now,
    );
    if (picked == null) return;
    setState(() {
      _startDate = picked;
      _startDateController.text = DateFormat('dd/MM/yyyy').format(picked);
    });
  }

  Future<void> _pickEndDate() async {
    final now = DateTime.now();
    final picked = await showAppDatePicker(
      context: context,
      initialDate: _endDate ?? (_startDate ?? now),
      firstDate: _startDate ?? DateTime(2000),
      lastDate: now,
    );
    if (picked == null) return;
    setState(() {
      _endDate = picked;
      _endDateController.text = DateFormat('dd/MM/yyyy').format(picked);
    });
  }

  void _submit() {
    Navigator.pop(context, {'start': _startDate, 'end': _endDate});
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.isLock ? AppTheme.dangerColor : Colors.orange;
    final title = widget.isLock
        ? 'Lock Attendance Records'
        : 'Unlock Attendance Records';
    final icon = widget.isLock
        ? Icons.verified_user_rounded
        : Icons.gpp_maybe_rounded;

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
              icon: icon,
              title: title,
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  Center(
                    child: Column(
                      children: [
                        Container(
                          width: 60,
                          height: 60,
                          alignment: Alignment.center,
                          decoration: ShapeDecoration(
                            color: color.withAlpha(40),
                            shape: RoundedSuperellipseBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                          ),
                          child: Icon(icon, color: color, size: 28),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          widget.isLock
                              ? 'Lock Attendance for Period'
                              : 'Unlock Attendance for Period',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          widget.isLock
                              ? 'This will prevent any modifications to attendance records for the selected period.'
                              : 'This will allow modifications to attendance records for the selected period.',
                          style: Theme.of(context).textTheme.bodySmall,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.blueGrey.withAlpha(40),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 12,
                      children: [
                        Row(
                          children: [
                            Text(
                              'Company: ',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            Expanded(
                              child: Text(
                                widget.companyName,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                        ),
                        CustomTextFormField(
                          controller: _startDateController,
                          label: 'Start Date',
                          isRequired: true,
                          isReadOnly: true,
                          hint: 'dd/mm/yyyy',
                          suffix: _startDate != null
                              ? IconButton(
                                  tooltip: 'Clear',
                                  onPressed: () {
                                    setState(() {
                                      _startDate = null;
                                      _startDateController.clear();
                                    });
                                  },
                                  icon: const Icon(Icons.close),
                                )
                              : null,
                          suffixIcon: const Icon(
                            Icons.calendar_today_outlined,
                            size: 18,
                          ),
                          onTap: _pickStartDate,
                        ),
                        CustomTextFormField(
                          controller: _endDateController,
                          label: 'End Date',
                          isRequired: true,
                          isReadOnly: true,
                          hint: 'dd/mm/yyyy',
                          suffix: _endDate != null
                              ? IconButton(
                                  tooltip: 'Clear',
                                  onPressed: () {
                                    setState(() {
                                      _endDate = null;
                                      _endDateController.clear();
                                    });
                                  },
                                  icon: const Icon(Icons.close),
                                )
                              : null,
                          suffixIcon: const Icon(
                            Icons.calendar_today_outlined,
                            size: 18,
                          ),
                          onTap: _pickEndDate,
                        ),
                        Row(
                          children: [
                            Text(
                              'Action: ',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            SolidColorChip(
                              label: widget.isLock ? 'LOCK' : 'UNLOCK',
                              color: color,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: color.withAlpha(30),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: RichText(
                      text: TextSpan(
                        style: Theme.of(context).textTheme.bodySmall,
                        children: [
                          TextSpan(
                            text: 'Warning: ',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: color,
                            ),
                          ),
                          TextSpan(
                            text: widget.isLock
                                ? 'Once locked, attendance records cannot be modified until unlocked. Only users with proper permissions can unlock the records.'
                                : 'Unlocking will allow modifications to attendance records. Please ensure you want to proceed.',
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      OutlinedButton(
                        onPressed: () => Navigator.pop(context),
                        style: OutlinedButton.styleFrom(
                          shape: RoundedSuperellipseBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text('Cancel'),
                      ),
                      const SizedBox(width: 12),
                      ElevatedButton.icon(
                        onPressed: _submit,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: color,
                          foregroundColor: Colors.white,
                        ),
                        icon: Icon(
                          widget.isLock
                              ? Icons.lock_rounded
                              : Icons.lock_open_rounded,
                        ),
                        label: Text(
                          widget.isLock ? 'Lock Records' : 'Unlock Records',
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
    );
  }
}

// ── Sync from BioTime Modal ───────────────────────────────────────────────────

class SyncBiotimeModal extends StatefulWidget {
  final int companyId;
  final String companyName;

  const SyncBiotimeModal({
    super.key,
    required this.companyId,
    required this.companyName,
  });

  @override
  State<SyncBiotimeModal> createState() => _SyncBiotimeModalState();
}

class _SyncBiotimeModalState extends State<SyncBiotimeModal> {
  final _startDateController = TextEditingController();
  final _endDateController = TextEditingController();
  final _locationSearchController = TextEditingController();

  DateTime? _startDate;
  DateTime? _endDate;
  int? _selectedLocationId;

  @override
  void dispose() {
    _startDateController.dispose();
    _endDateController.dispose();
    _locationSearchController.dispose();
    super.dispose();
  }

  Future<void> _pickStartDate() async {
    final now = DateTime.now();
    final picked = await showAppDatePicker(
      context: context,
      initialDate: _startDate ?? (_endDate ?? now),
      firstDate: DateTime(2000),
      lastDate: _endDate ?? now,
    );
    if (picked == null) return;
    setState(() {
      _startDate = picked;
      _startDateController.text = DateFormat('dd/MM/yyyy').format(picked);
    });
  }

  Future<void> _pickEndDate() async {
    final now = DateTime.now();
    final picked = await showAppDatePicker(
      context: context,
      initialDate: _endDate ?? (_startDate ?? now),
      firstDate: _startDate ?? DateTime(2000),
      lastDate: now,
    );
    if (picked == null) return;
    setState(() {
      _endDate = picked;
      _endDateController.text = DateFormat('dd/MM/yyyy').format(picked);
    });
  }

  void _submit() {
    final start = _startDate;
    final end = _endDate;
    if (start == null) {
      CustomToast.showToast(
        'Please select a start date',
        type: ToastType.warning,
      );
      return;
    }
    if (end == null) {
      CustomToast.showToast(
        'Please select an end date',
        type: ToastType.warning,
      );
      return;
    }
    if (end.isBefore(start)) {
      CustomToast.showToast(
        'End date cannot be before start date',
        type: ToastType.warning,
      );
      return;
    }
    Navigator.pop(context, {
      'start': start,
      'end': end,
      'locationId': _selectedLocationId,
    });
  }

  @override
  Widget build(BuildContext context) {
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
              icon: Icons.sync_rounded,
              title: 'Sync from BioTime',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  Center(
                    child: Column(
                      children: [
                        Container(
                          width: 60,
                          height: 60,
                          alignment: Alignment.center,
                          decoration: ShapeDecoration(
                            color: AppTheme.secondaryColor.withAlpha(40),
                            shape: RoundedSuperellipseBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                          ),
                          child: const Icon(
                            Icons.sync_rounded,
                            color: AppTheme.secondaryColor,
                            size: 28,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Sync Attendance Data',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Fetch and process raw attendance logs from BioTime integration',
                          style: Theme.of(context).textTheme.bodySmall,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.blueGrey.withAlpha(40),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.apartment_rounded, size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              Text(
                                'Target Company',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              SolidColorChip(
                                label: widget.companyName,
                                color: AppTheme.primaryColor,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  LayoutBuilder(
                    builder: (context, constraints) {
                      final startField = CustomTextFormField(
                        controller: _startDateController,
                        label: 'Start Date',
                        isRequired: true,
                        isReadOnly: true,
                        hint: 'dd/mm/yyyy',
                        suffix: _startDate != null
                            ? IconButton(
                                tooltip: 'Clear',
                                onPressed: () {
                                  setState(() {
                                    _startDate = null;
                                    _startDateController.clear();
                                  });
                                },
                                icon: const Icon(Icons.close),
                              )
                            : null,
                        suffixIcon: const Icon(
                          Icons.calendar_today_outlined,
                          size: 18,
                        ),
                        onTap: _pickStartDate,
                      );
                      final endField = CustomTextFormField(
                        controller: _endDateController,
                        label: 'End Date',
                        isRequired: true,
                        isReadOnly: true,
                        hint: 'dd/mm/yyyy',
                        suffix: _endDate != null
                            ? IconButton(
                                tooltip: 'Clear',
                                onPressed: () {
                                  setState(() {
                                    _endDate = null;
                                    _endDateController.clear();
                                  });
                                },
                                icon: const Icon(Icons.close),
                              )
                            : null,
                        suffixIcon: const Icon(
                          Icons.calendar_today_outlined,
                          size: 18,
                        ),
                        onTap: _pickEndDate,
                      );
                      if (constraints.maxWidth > 500) {
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: startField),
                            const SizedBox(width: 16),
                            Expanded(child: endField),
                          ],
                        );
                      }
                      return Column(
                        children: [
                          startField,
                          const SizedBox(height: 16),
                          endField,
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 16),

                  Consumer<AttendanceRecordProvider>(
                    builder: (context, provider, _) {
                      return EntityFilterDropdown<
                        AttendanceRecordsLocationModel
                      >(
                        label: 'Location (Optional)',
                        icon: Icons.location_on_outlined,
                        defaultValue: 'All Locations',
                        items: provider.filterLocations,
                        displayText: (l) =>
                            nameWithCode(l.name, l.locationCode),
                        idOf: (l) => l.id,
                        selectedId: _selectedLocationId,
                        searchController: _locationSearchController,
                        hasMore: provider.filterLocationsHasMore,
                        isLoadingMore: provider.filterLocationsLoadingMore,
                        onLoadMore: provider.loadMoreFilterLocations,
                        onChanged: (id) =>
                            setState(() => _selectedLocationId = id as int?),
                      );
                    },
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Select a specific location to sync only its employees, or leave blank to sync all.',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  const SizedBox(height: 16),

                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.secondaryColor.withAlpha(30),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.info_outline_rounded,
                          size: 18,
                          color: AppTheme.secondaryColor,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: RichText(
                            text: TextSpan(
                              style: Theme.of(context).textTheme.bodySmall,
                              children: const [
                                TextSpan(
                                  text: 'Sync Details: ',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.secondaryColor,
                                  ),
                                ),
                                TextSpan(
                                  text:
                                      'This process will fetch raw attendance logs from BioTime. All company employees will be updated.',
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      OutlinedButton(
                        onPressed: () => Navigator.pop(context),
                        style: OutlinedButton.styleFrom(
                          shape: RoundedSuperellipseBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text('Cancel'),
                      ),
                      const SizedBox(width: 12),
                      ElevatedButton.icon(
                        onPressed: _submit,
                        icon: const Icon(Icons.sync_rounded),
                        label: const Text('Start Sync'),
                      ),
                    ],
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
