import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:nexora/utils/input_formatting.dart';
import 'package:provider/provider.dart';

import '../../models/attendance/employee_regularization_models.dart';
import '../../models/permission_models.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../providers/attendanceProviders/employee_regularization_details_provider.dart';
import '../../providers/attendanceProviders/employee_regularization_provider.dart';
import '../../routes/app_routes.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/color_resolver.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/filters/entity_filter_dropdown.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/custom_time_picker.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/text_item_display_widgets.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../../widgets/sections/signatory_details_section.dart';

String _regularizationDate(String? value) {
  final date = DateTime.tryParse(value ?? '');
  return date == null
      ? (value?.isNotEmpty == true ? value! : 'N/A')
      : DateFormat('dd MMM yyyy').format(date);
}

String _regularizationDateTime(DateTime? value) {
  return value == null
      ? 'N/A'
      : DateFormat('dd MMM yyyy, hh:mm a').format(value.toLocal());
}

String _regularizationTime(String? value) {
  if (value == null || value.isEmpty) return 'N/A';
  final dateTime = DateTime.tryParse(value);
  if (dateTime != null && value.contains('T')) {
    return DateFormat('hh:mm a').format(dateTime.toLocal());
  }
  final raw = value.split('.').first.replaceAll('Z', '');
  final parts = raw.split(':');
  if (parts.length < 2) return value;
  final hour = int.tryParse(parts[0]);
  final minute = int.tryParse(parts[1]);
  if (hour == null || minute == null) return value;
  final time = TimeOfDay(hour: hour, minute: minute);
  final period = time.hour >= 12 ? 'PM' : 'AM';
  final hour12 = time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod;
  return '${hour12.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')} $period';
}

class EmployeeRegularizationDetailsScreen extends StatefulWidget {
  final int regularizationId;

  const EmployeeRegularizationDetailsScreen({
    super.key,
    required this.regularizationId,
  });

  @override
  State<EmployeeRegularizationDetailsScreen> createState() =>
      _EmployeeRegularizationDetailsScreenState();
}

class _EmployeeRegularizationDetailsScreenState
    extends State<EmployeeRegularizationDetailsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<EmployeeRegularizationDetailsProvider>();
      provider.resetState();
      await provider.checkPermissions(context: context, forceRefresh: true);
      if (!mounted || !provider.hasViewPermission) return;
      await Future.wait([
        provider.fetchUtils(),
        provider.fetchDetails(widget.regularizationId),
      ]);
    });
  }

  Future<void> _refresh() async {
    final provider = context.read<EmployeeRegularizationDetailsProvider>();
    await provider.checkPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await Future.wait([
      provider.fetchUtils(force: true),
      provider.fetchDetails(widget.regularizationId, force: true),
    ]);
  }

  Future<void> _openUpdateModal(
    BuildContext context,
    EmployeeRegularizationDetailModel details,
  ) async {
    final provider = context.read<EmployeeRegularizationDetailsProvider>();
    final payload = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => EmployeeRegularizationUpdateModal(
        details: details,
        attendanceChoices: provider.attendanceChoices,
      ),
    );
    if (payload == null || !context.mounted) return;
    final success = await provider.updateRegularization(
      widget.regularizationId,
      payload,
    );
    if (!context.mounted || !success) return;
    await context.read<EmployeeRegularizationProvider>().fetchRegularizations();
  }

  void _openHistory(BuildContext context) {
    final provider = context.read<EmployeeRegularizationDetailsProvider>();
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => Consumer<EmployeeRegularizationDetailsProvider>(
        builder: (context, current, child) => AuditHistoryByIdModal(
          fetchAuditHistory: () =>
              current.fetchHistoryById(widget.regularizationId, force: true),
          title: 'Employee Regularization History',
          moduleHeaderWidget: Text(
            provider.details?.employeeDetails.employeeFullName ??
                'Employee Regularization',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          data: current.historyById,
          status: current.historyByIdStatus,
          error: current.historyByIdError,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<EmployeeRegularizationDetailsProvider>();
    if (provider.permissionStatus == DataUiStatus.initial ||
        provider.permissionStatus == DataUiStatus.loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator.adaptive()),
      );
    }
    if (!provider.hasViewPermission) {
      return Scaffold(
        appBar: AppBar(
          leading: IconButton(
            onPressed: () => AppRoutes.navigatorKey.currentState?.pop(),
            icon: const Icon(Icons.arrow_back_ios_new_rounded),
          ),
          title: const Text('Employee Regularization'),
        ),
        body: Center(
          child: NoPermissionDialog(
            requiredPermission: PermissionCheckRequest(
              PermissionFeature.attendanceRegularization,
              PermissionAction.view,
            ),
          ),
        ),
      );
    }

    final details = provider.details;
    final signatories = details?.signatoryDetails;
    final hasSignatories = signatories?.layers.isNotEmpty == true;
    return DefaultTabController(
      length: hasSignatories ? 2 : 1,
      child: Scaffold(
        body: SafeArea(
          child: NestedScrollView(
            headerSliverBuilder: (context, innerBoxIsScrolled) => [
              CustomSliverAppBar(
                floating: true,
                pinned: true,
                leading: IconButton(
                  onPressed: () => AppRoutes.navigatorKey.currentState?.pop(),
                  icon: const Icon(Icons.arrow_back_ios_new_rounded),
                ),
                title: 'Employee Regularization Details',
                subtitle: details == null
                    ? null
                    : '${details.employeeDetails.employeeFullName} [${details.employeeDetails.employeeId}] • ${_regularizationDate(details.regularizationDetails.date)}',
                appBarBottomWidget: PreferredSize(
                  preferredSize: const Size.fromHeight(kToolbarHeight - 14),
                  child: TabBar(
                    isScrollable: true,
                    tabAlignment: TabAlignment.start,
                    tabs: [
                      const TabHeader(
                        title: 'Details',
                        icon: Icons.info_outline_rounded,
                      ),
                      if (hasSignatories)
                        const TabHeader(
                          title: 'Signatories',
                          icon: Icons.groups_rounded,
                        ),
                    ],
                  ),
                ),
              ),
            ],
            body: TabBarView(
              children: [
                _EmployeeRegularizationDetailsTab(
                  regularizationId: widget.regularizationId,
                  openUpdateModal: _openUpdateModal,
                  openHistory: _openHistory,
                ),
                if (hasSignatories && details != null && signatories != null)
                  SignatoryDetailsSection(
                    taskType: SignatoryTaskType.attendanceRegularizationRequest,
                    taskObjectId: signatories.taskObjectId.isEmpty
                        ? details.id.toString()
                        : signatories.taskObjectId,
                    title: 'Regularization Signatories',
                    auditHistoryTitle: 'Signatory Audit History',
                    signatories: signatories.layers,
                    hasApprovePermission: provider.hasUpdatePermission,
                    hasRejectPermission: provider.hasUpdatePermission,
                    hasOverridePermission: false,
                    hasAuditViewPermission: provider.hasAuditViewPermission,
                    backend: BackendSource.hrm,
                    refreshData: _refresh,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EmployeeRegularizationDetailsTab extends StatelessWidget {
  final int regularizationId;
  final Future<void> Function(
    BuildContext context,
    EmployeeRegularizationDetailModel details,
  )
  openUpdateModal;
  final void Function(BuildContext context) openHistory;

  const _EmployeeRegularizationDetailsTab({
    required this.regularizationId,
    required this.openUpdateModal,
    required this.openHistory,
  });

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<EmployeeRegularizationDetailsProvider>();
    final details = provider.details;
    return Scaffold(
      resizeToAvoidBottomInset: false,
      floatingActionButton: _buildFab(context, provider, details),
      body: RefreshIndicator(
        onRefresh: () => provider.fetchDetails(regularizationId, force: true),
        child: CustomScrollView(
          slivers: [
            if (provider.detailsStatus == DataUiStatus.initial ||
                provider.detailsStatus == DataUiStatus.loading)
              const SliverFillRemaining(
                child: GenericSkeletonLoader(itemCount: 3, itemHeight: 210),
              )
            else if (provider.detailsStatus == DataUiStatus.error)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      provider.detailsError ?? 'Failed to load details',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              )
            else if (details == null)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: Text('No details available')),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
                sliver: SliverList.list(
                  children: [
                    _employeeAttendanceCard(context, provider, details),
                    const SizedBox(height: 12),
                    _requestedChangesCard(context, provider, details),
                    if (details.approvalDetails?.approvedCheckInTime != null ||
                        details.approvalDetails?.approvedCheckOutTime !=
                            null) ...[
                      const SizedBox(height: 12),
                      _approvalDetailsCard(context, provider, details),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget? _buildFab(
    BuildContext context,
    EmployeeRegularizationDetailsProvider provider,
    EmployeeRegularizationDetailModel? details,
  ) {
    if (details == null || provider.detailsStatus != DataUiStatus.loaded) {
      return null;
    }
    final actions = <ActionButton>[];
    if (provider.hasAuditViewPermission) {
      actions.add(
        ActionButton(
          onPressed: () => openHistory(context),
          icon: Icons.history_rounded,
          color: AppTheme.secondaryColor,
          tooltip: 'Audit History',
        ),
      );
    }
    if (provider.hasUpdatePermission &&
        (details.canHrEdit || details.canEdit)) {
      actions.add(
        ActionButton(
          onPressed: () => openUpdateModal(context, details),
          icon: Icons.edit_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Review Regularization',
        ),
      );
    }
    if (actions.isEmpty) return null;
    if (actions.length == 1) {
      return FloatingActionButton(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        backgroundColor: actions.first.color,
        onPressed: actions.first.onPressed,
        tooltip: actions.first.tooltip,
        child: Icon(actions.first.icon),
      );
    }
    return ExpandableFab(distance: 90, children: actions);
  }

  Widget _employeeAttendanceCard(
    BuildContext context,
    EmployeeRegularizationDetailsProvider provider,
    EmployeeRegularizationDetailModel details,
  ) {
    final employee = details.employeeDetails;
    final attendance = details.attendanceDetails;
    return _detailsCard(
      context,
      title: 'Employee & Current Attendance',
      icon: Icons.badge_outlined,
      color: AppTheme.primaryColor,
      rows: [
        _row(context, 'Employee ID', value: employee.employeeId),
        _row(context, 'Employee Name', value: employee.employeeFullName),
        _row(
          context,
          'Designation',
          value: employee.employeeDesignation ?? 'N/A',
        ),
        _row(
          context,
          'Department',
          value: employee.employeeDepartment ?? 'N/A',
        ),
        _row(
          context,
          'Attendance Date',
          value: _regularizationDate(attendance.date),
        ),
        _row(
          context,
          'Current Status',
          widgetValue: SolidColorChip(
            label:
                provider.attendanceChoices[attendance.status] ??
                attendance.status,
            color: ColorResolver.attendanceStatusColor(attendance.status),
            fontSize: Theme.of(context).textTheme.labelLarge?.fontSize,
          ),
        ),
        _row(
          context,
          'Check In',
          value: _regularizationTime(attendance.checkInTime),
        ),
        _row(
          context,
          'Check-in Location',
          value: attendance.checkInLocation ?? 'N/A',
        ),
        _row(
          context,
          'Check Out',
          value: _regularizationTime(attendance.checkOutTime),
        ),
        _row(
          context,
          'Check-out Location',
          value: attendance.checkOutLocation ?? 'N/A',
        ),
      ],
    );
  }

  Widget _requestedChangesCard(
    BuildContext context,
    EmployeeRegularizationDetailsProvider provider,
    EmployeeRegularizationDetailModel details,
  ) {
    final request = details.regularizationDetails;
    final leaveType = request.requestedLeaveType;
    return _detailsCard(
      context,
      title: 'Requested Changes',
      icon: Icons.edit_calendar_outlined,
      color: Colors.teal,
      rows: [
        _row(context, 'Date', value: _regularizationDate(request.date)),
        _row(
          context,
          'Requested Status',
          widgetValue: SolidColorChip(
            label:
                provider.attendanceChoices[request.requestedStatus] ??
                request.requestedStatus,
            color: ColorResolver.attendanceStatusColor(request.requestedStatus),
            fontSize: Theme.of(context).textTheme.labelLarge?.fontSize,
          ),
        ),
        _row(
          context,
          'Request Status',
          widgetValue: SolidColorChip(
            label: provider.statusChoices[request.status] ?? request.status,
            color: ColorResolver.attendanceRegularizationStatusColor(
              request.status,
            ),
            fontSize: Theme.of(context).textTheme.labelLarge?.fontSize,
          ),
        ),
        _row(
          context,
          'Requested Check In',
          value: _regularizationTime(request.requestedCheckInTime),
        ),
        _row(
          context,
          'Requested Check Out',
          value: _regularizationTime(request.requestedCheckOutTime),
        ),
        if (leaveType != null)
          _row(
            context,
            'Requested Leave Type',
            value: leaveType.leaveType ?? 'N/A',
          ),
        _row(context, 'Reason', value: request.reason ?? 'N/A'),
        _row(
          context,
          'Created At',
          value: _regularizationDateTime(request.createdAt),
        ),
        _row(
          context,
          'Updated At',
          value: _regularizationDateTime(request.updatedAt),
        ),
      ],
    );
  }

  Widget _approvalDetailsCard(
    BuildContext context,
    EmployeeRegularizationDetailsProvider provider,
    EmployeeRegularizationDetailModel details,
  ) {
    final approval = details.approvalDetails!;
    return _detailsCard(
      context,
      title: 'Approval Details',
      icon: Icons.fact_check_outlined,
      color: Colors.green,
      rows: [
        _row(
          context,
          'Approved Status',
          widgetValue: SolidColorChip(
            label:
                provider.attendanceChoices[approval.approvedRequestedStatus] ??
                approval.approvedRequestedStatus,
            color: ColorResolver.attendanceStatusColor(
              approval.approvedRequestedStatus,
            ),
            fontSize: Theme.of(context).textTheme.labelLarge?.fontSize,
          ),
        ),
        _row(
          context,
          'Approved Check In',
          value: _regularizationDateTime(approval.approvedCheckInTime),
        ),
        _row(
          context,
          'Approved Check Out',
          value: _regularizationDateTime(approval.approvedCheckOutTime),
        ),
        _row(context, 'Reviewed By', value: approval.reviewedBy ?? 'N/A'),
        _row(
          context,
          'Reviewed At',
          value: _regularizationDateTime(approval.reviewedAt),
        ),
        _row(
          context,
          'Reviewer Comments',
          value: approval.reviewerComments ?? 'N/A',
        ),
      ],
    );
  }

  Widget _detailsCard(
    BuildContext context, {
    required String title,
    required IconData icon,
    required Color color,
    required List<Widget> rows,
  }) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 10,
          children: [
            Row(
              children: [
                Icon(icon, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      // color: color,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const Divider(height: 1),
            ...rows,
          ],
        ),
      ),
    );
  }

  Widget _row(
    BuildContext context,
    String title, {
    String? value,
    Widget? widgetValue,
  }) {
    return TitleValueEquitablySpaced(
      title: title,
      value: value,
      widgetValue: widgetValue,
    );
  }
}

class EmployeeRegularizationUpdateModal extends StatefulWidget {
  final EmployeeRegularizationDetailModel details;
  final Map<String, String> attendanceChoices;

  const EmployeeRegularizationUpdateModal({
    super.key,
    required this.details,
    required this.attendanceChoices,
  });

  @override
  State<EmployeeRegularizationUpdateModal> createState() =>
      _EmployeeRegularizationUpdateModalState();
}

class _EmployeeRegularizationUpdateModalState
    extends State<EmployeeRegularizationUpdateModal> {
  final _checkInController = TextEditingController();
  final _checkOutController = TextEditingController();
  final _commentsController = TextEditingController();
  final _leaveTypeController = TextEditingController();
  Duration? _checkIn;
  Duration? _checkOut;
  String? _approvedStatus;

  @override
  void initState() {
    super.initState();
    final approval = widget.details.approvalDetails;
    final request = widget.details.regularizationDetails;
    _approvedStatus = approval?.approvedRequestedStatus.isNotEmpty == true
        ? approval!.approvedRequestedStatus
        : request.requestedStatus;
    _checkIn = _durationFrom(
      approval?.approvedCheckInTime,
      request.requestedCheckInTime,
    );
    _checkOut = _durationFrom(
      approval?.approvedCheckOutTime,
      request.requestedCheckOutTime,
    );
    _checkInController.text = _durationDisplay(_checkIn);
    _checkOutController.text = _durationDisplay(_checkOut);
    _commentsController.text = approval?.reviewerComments ?? '';
    final leaveId = request.requestedLeaveType?.id;
    if (leaveId != null) _leaveTypeController.text = leaveId.toString();
  }

  @override
  void dispose() {
    _checkInController.dispose();
    _checkOutController.dispose();
    _commentsController.dispose();
    _leaveTypeController.dispose();
    super.dispose();
  }

  Duration? _durationFrom(DateTime? dateTime, String? rawTime) {
    if (dateTime != null) {
      final local = dateTime.toLocal();
      return Duration(
        hours: local.hour,
        minutes: local.minute,
        seconds: local.second,
      );
    }
    if (rawTime == null || rawTime.isEmpty) return null;
    final parts = rawTime.split('.').first.split(':');
    if (parts.length < 2) return null;
    return Duration(
      hours: int.tryParse(parts[0]) ?? 0,
      minutes: int.tryParse(parts[1]) ?? 0,
      seconds: parts.length > 2 ? int.tryParse(parts[2]) ?? 0 : 0,
    );
  }

  String _durationDisplay(Duration? duration) {
    if (duration == null) return '';
    final time = TimeOfDay(
      hour: duration.inHours % 24,
      minute: duration.inMinutes % 60,
    );
    final period = time.hour >= 12 ? 'PM' : 'AM';
    final hour12 = time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod;
    return '${hour12.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')} $period';
  }

  Future<void> _pickTime({required bool checkIn}) async {
    final picked = await showCustomTimePicker(
      context: context,
      title: checkIn ? 'Approved Check In' : 'Approved Check Out',
      initialTime: checkIn ? _checkIn : _checkOut,
    );
    if (picked == null) return;
    setState(() {
      if (checkIn) {
        _checkIn = picked;
        _checkInController.text = _durationDisplay(picked);
      } else {
        _checkOut = picked;
        _checkOutController.text = _durationDisplay(picked);
      }
    });
  }

  void _submit() {
    if (_approvedStatus == null || _approvedStatus!.isEmpty) {
      return _warning('Select an approved status.');
    }
    final leaveId = int.tryParse(_leaveTypeController.text.trim());
    if (_approvedStatus == 'on_leave' && leaveId == null) {
      return _warning('Enter the company leave policy ID.');
    }
    if (_checkIn != null &&
        _checkOut != null &&
        _checkOut!.inSeconds <= _checkIn!.inSeconds) {
      return _warning('Approved check-out must be after check-in.');
    }

    final date = widget.details.regularizationDetails.date;
    String iso(Duration value) {
      final h = (value.inHours % 24).toString().padLeft(2, '0');
      final m = (value.inMinutes % 60).toString().padLeft(2, '0');
      final s = (value.inSeconds % 60).toString().padLeft(2, '0');
      return '${date}T$h:$m:$s';
    }

    Navigator.pop(context, <String, dynamic>{
      'reviewer_comments': _commentsController.text.trim(),
      if (_checkIn != null) 'approved_check_in_time': iso(_checkIn!),
      if (_checkOut != null) 'approved_check_out_time': iso(_checkOut!),
      'approved_status': _approvedStatus,
      if (_approvedStatus == 'on_leave') 'leave_type': leaveId,
    });
  }

  void _warning(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final date = widget.details.regularizationDetails.date;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 8,
          bottom: MediaQuery.of(context).viewInsets.bottom + 8,
        ),
        child: CustomScrollView(
          slivers: [
            ModalHeaderSliverAppBar(
              icon: Icons.fact_check_outlined,
              title: 'Review Employee Regularization',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  Row(
                    spacing: 8,
                    children: [
                      Expanded(
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              widget.details.employeeDetails.employeeFullName,
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(fontWeight: FontWeight.bold),
                            ),
                            GenericChip(
                              label:
                                  'ID: ${widget.details.employeeDetails.employeeId}',
                              color: Colors.grey,
                            ),
                          ],
                        ),
                      ),
                      Text(
                        _regularizationDate(date),
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),
                  EntityFilterDropdown<MapEntry<String, String>>(
                    label: 'Approved Status',
                    icon: Icons.rule_rounded,
                    isRequired: true,
                    defaultValue: 'Select Approved Status',
                    items: widget.attendanceChoices.entries.toList(),
                    displayText: (entry) => entry.value,
                    idOf: (entry) => entry.key,
                    selectedId: _approvedStatus,
                    onChanged: (id) =>
                        setState(() => _approvedStatus = id as String?),
                  ),
                  const SizedBox(height: 16),
                  CustomTextFormField(
                    controller: _checkInController,
                    label: 'Approved Check In',
                    hint: 'Use requested check-in time',
                    isReadOnly: true,
                    onTap: () => _pickTime(checkIn: true),
                    suffix: IconButton(
                      onPressed: () => _pickTime(checkIn: true),
                      icon: const Icon(Icons.access_time_rounded, size: 18),
                    ),
                  ),
                  const SizedBox(height: 16),
                  CustomTextFormField(
                    controller: _checkOutController,
                    label: 'Approved Check Out',
                    hint: 'Use requested check-out time',
                    isReadOnly: true,
                    onTap: () => _pickTime(checkIn: false),
                    suffix: IconButton(
                      onPressed: () => _pickTime(checkIn: false),
                      icon: const Icon(Icons.access_time_rounded, size: 18),
                    ),
                  ),
                  if (_approvedStatus == 'on_leave') ...[
                    const SizedBox(height: 16),
                    CustomTextFormField(
                      controller: _leaveTypeController,
                      label: 'Company Leave Policy ID',
                      hint: 'Enter leave policy ID',
                      isRequired: true,
                      textInputType: TextInputType.number,
                      inputFormatters: [InputFormatting.digitsOnly],
                    ),
                  ],
                  const SizedBox(height: 16),
                  CustomTextFormField(
                    controller: _commentsController,
                    label: 'Reviewer Comments',
                    hint: 'Write reviewer comments (optional)',
                    minLines: 3,
                    maxLines: 8,
                  ),
                  const SizedBox(height: 24),
                  Align(
                    alignment: Alignment.centerRight,
                    child: ElevatedButton.icon(
                      onPressed: _submit,
                      icon: const Icon(Icons.save_rounded),
                      label: const Text('Update'),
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
