import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:nexora/utils/input_formatting.dart';
import 'package:provider/provider.dart';

import '../../models/attendance/employee_regularization_models.dart';
import '../../models/permission_models.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../providers/attendanceProviders/my_regularization_request_details_provider.dart';
import '../../providers/attendanceProviders/my_regularization_request_provider.dart';
import '../../routes/app_routes.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/color_resolver.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/dialogs/confirmation_dialogs.dart';
import '../../widgets/filters/entity_filter_dropdown.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/text_item_display_widgets.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../../widgets/sections/signatory_details_section.dart';

String _requestDate(String? value) {
  final date = DateTime.tryParse(value ?? '');
  return date == null
      ? (value?.isNotEmpty == true ? value! : 'N/A')
      : DateFormat('dd MMM yyyy').format(date);
}

String _requestDateTime(DateTime? value) {
  return value == null
      ? 'N/A'
      : DateFormat('dd MMM yyyy, hh:mm a').format(value.toLocal());
}

String _requestTime(String? value) {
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

class MyRegularizationRequestDetailsScreen extends StatefulWidget {
  final int requestId;

  const MyRegularizationRequestDetailsScreen({
    super.key,
    required this.requestId,
  });

  @override
  State<MyRegularizationRequestDetailsScreen> createState() =>
      _MyRegularizationRequestDetailsScreenState();
}

class _MyRegularizationRequestDetailsScreenState
    extends State<MyRegularizationRequestDetailsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<MyRegularizationRequestDetailsProvider>();
      provider.resetState();
      await provider.checkPermissions(context: context, forceRefresh: true);
      if (!mounted || !provider.hasViewPermission) return;
      await Future.wait([
        provider.fetchUtils(),
        provider.fetchDetails(widget.requestId),
      ]);
    });
  }

  Future<void> _refresh() async {
    final provider = context.read<MyRegularizationRequestDetailsProvider>();
    await provider.checkPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await Future.wait([
      provider.fetchUtils(force: true),
      provider.fetchDetails(widget.requestId, force: true),
    ]);
  }

  Future<void> _openEditModal(
    BuildContext context,
    EmployeeRegularizationDetailModel details,
  ) async {
    final provider = context.read<MyRegularizationRequestDetailsProvider>();
    final payload = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => MyRegularizationEditModal(
        details: details,
        attendanceChoices: provider.attendanceChoices,
      ),
    );
    if (payload == null || !context.mounted) return;
    final success = await provider.updateRequest(widget.requestId, payload);
    if (!context.mounted || !success) return;
    await context.read<MyRegularizationRequestProvider>().fetchRequests();
  }

  Future<void> _confirmSubmit(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => ActionConfirmationDialog(
        icon: Icons.send_rounded,
        primaryColor: AppTheme.primaryColor,
        title: 'Submit Regularization Request',
        subtitle:
            'Submit this regularization request for approval? You will not be able to edit it afterwards.',
        isIrreversible: true,
        onConfirm: () => Navigator.pop(context, true),
        onCancel: () => Navigator.pop(context, false),
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final provider = context.read<MyRegularizationRequestDetailsProvider>();
    final success = await provider.submitRequest(widget.requestId);
    if (!context.mounted || !success) return;
    await context.read<MyRegularizationRequestProvider>().fetchRequests();
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => DeleteDialog(
        title: 'Delete Regularization Request',
        subtitle: 'This action cannot be undone.',
        isIrreversible: true,
        onDelete: () => Navigator.pop(context, true),
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final provider = context.read<MyRegularizationRequestDetailsProvider>();
    final success = await provider.deleteRequest(widget.requestId);
    if (!context.mounted || !success) return;
    await context.read<MyRegularizationRequestProvider>().fetchRequests();
    AppRoutes.navigatorKey.currentState?.pop();
  }

  void _openHistory(BuildContext context) {
    final provider = context.read<MyRegularizationRequestDetailsProvider>();
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => Consumer<MyRegularizationRequestDetailsProvider>(
        builder: (context, current, child) => AuditHistoryByIdModal(
          fetchAuditHistory: () =>
              current.fetchHistoryById(widget.requestId, force: true),
          title: 'Regularization Request History',
          moduleHeaderWidget: Text(
            _requestDate(provider.details?.regularizationDetails.date),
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
    final provider = context.watch<MyRegularizationRequestDetailsProvider>();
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
          title: const Text('My Regularization Request'),
        ),
        body: Center(
          child: NoPermissionDialog(
            requiredPermission: PermissionCheckRequest(
              PermissionFeature.attendanceRegularizationRequest,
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
        body: NestedScrollView(
          headerSliverBuilder: (context, innerBoxIsScrolled) => [
            CustomSliverAppBar(
              floating: true,
              pinned: true,
              leading: IconButton(
                onPressed: () => AppRoutes.navigatorKey.currentState?.pop(),
                icon: const Icon(Icons.arrow_back_ios_new_rounded),
              ),
              title: 'Regularization Request Details',
              subtitle: details == null
                  ? null
                  : _requestDate(details.regularizationDetails.date),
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
              _MyRegularizationRequestDetailsTab(
                requestId: widget.requestId,
                openEditModal: _openEditModal,
                openHistory: _openHistory,
                confirmSubmit: _confirmSubmit,
                confirmDelete: _confirmDelete,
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
                  hasApprovePermission: false,
                  hasRejectPermission: false,
                  hasOverridePermission: false,
                  hasAuditViewPermission: provider.hasAuditViewPermission,
                  backend: BackendSource.hrm,
                  refreshData: _refresh,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MyRegularizationRequestDetailsTab extends StatelessWidget {
  final int requestId;
  final Future<void> Function(
    BuildContext context,
    EmployeeRegularizationDetailModel details,
  )
  openEditModal;
  final void Function(BuildContext context) openHistory;
  final Future<void> Function(BuildContext context) confirmSubmit;
  final Future<void> Function(BuildContext context) confirmDelete;

  const _MyRegularizationRequestDetailsTab({
    required this.requestId,
    required this.openEditModal,
    required this.openHistory,
    required this.confirmSubmit,
    required this.confirmDelete,
  });

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MyRegularizationRequestDetailsProvider>();
    final details = provider.details;
    return SafeArea(
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        floatingActionButton: _buildFab(context, provider, details),
        body: RefreshIndicator(
          onRefresh: () => provider.fetchDetails(requestId, force: true),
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
                      if (_hasApprovalActivity(details)) ...[
                        const SizedBox(height: 12),
                        _approvalDetailsCard(context, provider, details),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  bool _hasApprovalActivity(EmployeeRegularizationDetailModel details) {
    final approval = details.approvalDetails;
    if (approval == null) return false;
    return approval.reviewedBy != null ||
        approval.approvedRequestedStatus.isNotEmpty ||
        approval.approvedCheckInTime != null ||
        approval.approvedCheckOutTime != null;
  }

  Widget? _buildFab(
    BuildContext context,
    MyRegularizationRequestDetailsProvider provider,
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
    if (provider.hasSubmitPermission && details.canSubmit) {
      actions.add(
        ActionButton(
          onPressed: () => confirmSubmit(context),
          icon: Icons.send_rounded,
          color: Colors.teal,
          tooltip: 'Submit for Approval',
        ),
      );
    }
    if (provider.hasUpdatePermission && details.canEdit) {
      actions.add(
        ActionButton(
          onPressed: () => openEditModal(context, details),
          icon: Icons.edit_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Edit Request',
        ),
      );
    }
    if (provider.hasDeletePermission && details.canDelete) {
      actions.add(
        ActionButton(
          onPressed: () => confirmDelete(context),
          icon: Icons.delete_outline_rounded,
          color: AppTheme.dangerColor,
          tooltip: 'Delete Request',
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
    MyRegularizationRequestDetailsProvider provider,
    EmployeeRegularizationDetailModel details,
  ) {
    final employee = details.employeeDetails;
    final attendance = details.attendanceDetails;
    return _detailsCard(
      context,
      title: 'Employee & Current Attendance',
      icon: Icons.badge_outlined,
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
        _row(context, 'Attendance Date', value: _requestDate(attendance.date)),
        _row(
          context,
          'Current Status',
          widgetValue: SolidColorChip(
            label:
                provider.attendanceChoices[attendance.status] ??
                attendance.status,
            color: ColorResolver.attendanceStatusColor(attendance.status),
          ),
        ),
        _row(context, 'Check In', value: _requestTime(attendance.checkInTime)),
        _row(
          context,
          'Check-in Location',
          value: attendance.checkInLocation ?? 'N/A',
        ),
        _row(
          context,
          'Check Out',
          value: _requestTime(attendance.checkOutTime),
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
    MyRegularizationRequestDetailsProvider provider,
    EmployeeRegularizationDetailModel details,
  ) {
    final request = details.regularizationDetails;
    final leaveType = request.requestedLeaveType;
    return _detailsCard(
      context,
      title: 'Requested Changes',
      icon: Icons.edit_calendar_outlined,
      rows: [
        _row(context, 'Date', value: _requestDate(request.date)),
        _row(
          context,
          'Requested Status',
          widgetValue: SolidColorChip(
            label:
                provider.attendanceChoices[request.requestedStatus] ??
                request.requestedStatus,
            color: ColorResolver.attendanceStatusColor(request.requestedStatus),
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
          ),
        ),
        _row(
          context,
          'Requested Check In',
          value: _requestTime(request.requestedCheckInTime),
        ),
        _row(
          context,
          'Requested Check Out',
          value: _requestTime(request.requestedCheckOutTime),
        ),
        if (leaveType?.leaveType != null)
          _row(context, 'Requested Leave Type', value: leaveType!.leaveType!),
        _row(context, 'Reason', value: request.reason ?? 'N/A'),
        _row(context, 'Created At', value: _requestDateTime(request.createdAt)),
        _row(context, 'Updated At', value: _requestDateTime(request.updatedAt)),
      ],
    );
  }

  Widget _approvalDetailsCard(
    BuildContext context,
    MyRegularizationRequestDetailsProvider provider,
    EmployeeRegularizationDetailModel details,
  ) {
    final approval = details.approvalDetails!;
    return _detailsCard(
      context,
      title: 'Approval Details',
      icon: Icons.fact_check_outlined,
      rows: [
        if (approval.approvedRequestedStatus.isNotEmpty)
          _row(
            context,
            'Approved Status',
            widgetValue: SolidColorChip(
              label:
                  provider.attendanceChoices[approval
                      .approvedRequestedStatus] ??
                  approval.approvedRequestedStatus,
              color: ColorResolver.attendanceStatusColor(
                approval.approvedRequestedStatus,
              ),
            ),
          ),
        _row(
          context,
          'Approved Check In',
          value: _requestDateTime(approval.approvedCheckInTime),
        ),
        _row(
          context,
          'Approved Check Out',
          value: _requestDateTime(approval.approvedCheckOutTime),
        ),
        _row(context, 'Reviewed By', value: approval.reviewedBy ?? 'N/A'),
        _row(
          context,
          'Reviewed At',
          value: _requestDateTime(approval.reviewedAt),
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
      style: Theme.of(context).textTheme.bodySmall,
    );
  }
}

/// Edit modal for a draft regularization request. Only the employee-editable
/// fields are shown (date/attendance are fixed by the original request).
/// Leave-policy id is a plain numeric field rather than a searchable
/// dropdown because — same as `EmployeeRegularizationUpdateModal` — the
/// details response carries no company id to scope a leave-options lookup
/// by.
class MyRegularizationEditModal extends StatefulWidget {
  final EmployeeRegularizationDetailModel details;
  final Map<String, String> attendanceChoices;

  const MyRegularizationEditModal({
    super.key,
    required this.details,
    required this.attendanceChoices,
  });

  @override
  State<MyRegularizationEditModal> createState() =>
      _MyRegularizationEditModalState();
}

class _MyRegularizationEditModalState extends State<MyRegularizationEditModal> {
  final _checkInController = TextEditingController();
  final _checkOutController = TextEditingController();
  final _reasonController = TextEditingController();
  final _leaveTypeController = TextEditingController();
  TimeOfDay? _checkIn;
  TimeOfDay? _checkOut;
  String? _requestedStatus;

  bool get _isOnLeave => _requestedStatus == 'on_leave';

  @override
  void initState() {
    super.initState();
    final request = widget.details.regularizationDetails;
    _requestedStatus = request.requestedStatus.isEmpty
        ? null
        : request.requestedStatus;
    _checkIn = _timeFrom(request.requestedCheckInTime);
    _checkOut = _timeFrom(request.requestedCheckOutTime);
    _checkInController.text = _display(_checkIn);
    _checkOutController.text = _display(_checkOut);
    _reasonController.text = request.reason ?? '';
    final leaveId = request.requestedLeaveType?.id;
    if (leaveId != null) _leaveTypeController.text = leaveId.toString();
  }

  @override
  void dispose() {
    _checkInController.dispose();
    _checkOutController.dispose();
    _reasonController.dispose();
    _leaveTypeController.dispose();
    super.dispose();
  }

  TimeOfDay? _timeFrom(String? rawTime) {
    if (rawTime == null || rawTime.isEmpty) return null;
    final parts = rawTime.split('.').first.split(':');
    if (parts.length < 2) return null;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return null;
    return TimeOfDay(hour: hour, minute: minute);
  }

  String _display(TimeOfDay? time) {
    if (time == null) return '';
    final hour12 = time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod;
    final period = time.period == DayPeriod.am ? 'AM' : 'PM';
    return '${hour12.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')} $period';
  }

  Future<void> _pickTime({required bool checkIn}) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: (checkIn ? _checkIn : _checkOut) ?? TimeOfDay.now(),
    );
    if (picked == null) return;
    setState(() {
      if (checkIn) {
        _checkIn = picked;
        _checkInController.text = _display(picked);
      } else {
        _checkOut = picked;
        _checkOutController.text = _display(picked);
      }
    });
  }

  void _submit() {
    if (_requestedStatus == null || _requestedStatus!.isEmpty) {
      return _warning('Select a requested status.');
    }
    final leaveId = int.tryParse(_leaveTypeController.text.trim());
    if (_isOnLeave && leaveId == null) {
      return _warning('Enter the company leave policy ID.');
    }
    if (!_isOnLeave &&
        _checkIn != null &&
        _checkOut != null &&
        (_checkOut!.hour * 60 + _checkOut!.minute) <=
            (_checkIn!.hour * 60 + _checkIn!.minute)) {
      return _warning('Requested check-out must be after check-in.');
    }

    final date = widget.details.regularizationDetails.date;
    String iso(TimeOfDay value) {
      final h = value.hour.toString().padLeft(2, '0');
      final m = value.minute.toString().padLeft(2, '0');
      return '$date $h:$m:00';
    }

    Navigator.pop(context, <String, dynamic>{
      'requested_status': _requestedStatus,
      'reason': _reasonController.text.trim(),
      if (!_isOnLeave && _checkIn != null)
        'requested_check_in_time': iso(_checkIn!),
      if (!_isOnLeave && _checkOut != null)
        'requested_check_out_time': iso(_checkOut!),
      if (_isOnLeave) 'leave_type': leaveId,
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
              icon: Icons.edit_calendar_outlined,
              title: 'Edit Regularization Request',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  Align(
                    alignment: Alignment.centerRight,
                    child: GenericChip(
                      label: _requestDate(date),
                      color: Colors.blueGrey,
                    ),
                  ),
                  const SizedBox(height: 16),
                  EntityFilterDropdown<MapEntry<String, String>>(
                    label: 'Requested Status',
                    icon: Icons.rule_rounded,
                    isRequired: true,
                    defaultValue: 'Select Requested Status',
                    items: widget.attendanceChoices.entries.toList(),
                    displayText: (entry) => entry.value,
                    idOf: (entry) => entry.key,
                    selectedId: _requestedStatus,
                    onChanged: (id) =>
                        setState(() => _requestedStatus = id as String?),
                  ),
                  if (_isOnLeave) ...[
                    const SizedBox(height: 16),
                    CustomTextFormField(
                      controller: _leaveTypeController,
                      label: 'Company Leave Policy ID',
                      hint: 'Enter leave policy ID',
                      isRequired: true,
                      textInputType: TextInputType.number,
                      inputFormatters: [InputFormatting.digitsOnly],
                    ),
                  ] else ...[
                    const SizedBox(height: 16),
                    CustomTextFormField(
                      controller: _checkInController,
                      label: 'Requested Check In',
                      hint: 'Select time',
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
                      label: 'Requested Check Out',
                      hint: 'Select time',
                      isReadOnly: true,
                      onTap: () => _pickTime(checkIn: false),
                      suffix: IconButton(
                        onPressed: () => _pickTime(checkIn: false),
                        icon: const Icon(Icons.access_time_rounded, size: 18),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  CustomTextFormField(
                    controller: _reasonController,
                    label: 'Reason',
                    hint: 'Enter reason for regularization',
                    isRequired: true,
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
