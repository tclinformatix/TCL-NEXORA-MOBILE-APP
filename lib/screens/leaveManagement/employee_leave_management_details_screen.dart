import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../models/leaveManagement/employee_leave_management_models.dart';
import '../../models/permission_models.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../providers/leaveManagementProviders/employee_leave_management_details_provider.dart';
import '../../providers/leaveManagementProviders/employee_leave_management_provider.dart';
import '../../routes/app_routes.dart';
import '../../services/download_manager.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/info_card.dart';
import '../../widgets/dialogs/confirmation_dialogs.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/show_toast_message.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import 'modals/employee_leave_form_modal.dart';
import 'utils/employee_leave_document_tile.dart';
import 'utils/employee_leave_management_utils.dart';

class EmployeeLeaveManagementDetailsScreen extends StatefulWidget {
  final int leaveRequestId;

  const EmployeeLeaveManagementDetailsScreen({
    super.key,
    required this.leaveRequestId,
  });

  @override
  State<EmployeeLeaveManagementDetailsScreen> createState() =>
      _EmployeeLeaveManagementDetailsScreenState();
}

class _EmployeeLeaveManagementDetailsScreenState
    extends State<EmployeeLeaveManagementDetailsScreen> {
  final Set<int> _openingDocumentIds = {};
  final Set<int> _downloadingDocumentIds = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  Future<void> _refresh() async {
    if (!mounted) return;
    final provider = context.read<EmployeeLeaveManagementDetailsProvider>();
    provider.resetState();
    await provider.checkPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.fetchDetails(widget.leaveRequestId);
  }

  Future<void> _openEditModal(
    BuildContext context,
    EmployeeLeaveRequestDetailModel details,
  ) async {
    final provider = context.read<EmployeeLeaveManagementDetailsProvider>();
    final result = await showModalBottomSheet<EmployeeLeaveFormResult>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => EmployeeLeaveFormModal.edit(
        leaveRequestId: widget.leaveRequestId,
        initialDetails: details,
      ),
    );
    if (result == null || !context.mounted) return;
    final success = await provider.updateLeaveRequest(
      widget.leaveRequestId,
      employeeId: result.employeeId,
      leavePolicyId: result.leavePolicyId,
      leaveStartDate: result.leaveStartDate,
      leaveEndDate: result.leaveEndDate,
      leaveReason: result.leaveReason,
      removedDocumentIds: result.removedDocumentIds,
      newDocuments: result.newDocuments,
    );
    if (!context.mounted || !success) return;
    await context.read<EmployeeLeaveManagementProvider>().fetchLeaveRequests();
  }

  Future<void> _confirmCancel(
    BuildContext context,
    EmployeeLeaveRequestDetailModel details,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => ActionConfirmationDialog(
        icon: Icons.event_busy_rounded,
        primaryColor: AppTheme.dangerColor,
        title: 'Cancel Leave Request',
        subtitle: 'Are you sure you want to cancel this leave request?',
        isIrreversible: true,
        confirmLabel: 'Cancel Request',
        confirmIcon: Icons.block_rounded,
        onConfirm: () => Navigator.pop(context, true),
        onCancel: () => Navigator.pop(context, false),
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final provider = context.read<EmployeeLeaveManagementDetailsProvider>();
    final success = await provider.cancelLeaveRequest(widget.leaveRequestId);
    if (!context.mounted || !success) return;
    await context.read<EmployeeLeaveManagementProvider>().fetchLeaveRequests();
  }

  void _openHistory(BuildContext context) {
    final provider = context.read<EmployeeLeaveManagementDetailsProvider>();
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => Consumer<EmployeeLeaveManagementDetailsProvider>(
        builder: (context, current, __) => AuditHistoryByIdModal(
          fetchAuditHistory: () =>
              current.fetchHistoryById(widget.leaveRequestId, force: true),
          title: 'Leave Request History',
          moduleHeaderWidget: Text(
            provider.details?.employee.fullName ?? 'Leave Request',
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

  Future<void> _downloadPdf(BuildContext context) async {
    await context.read<EmployeeLeaveManagementDetailsProvider>().downloadPdf(
      widget.leaveRequestId,
    );
  }

  Future<void> _viewDocument(EmployeeLeaveDocumentModel document) async {
    if (_openingDocumentIds.contains(document.id)) return;
    setState(() => _openingDocumentIds.add(document.id));
    try {
      await context.read<DownloadManager>().openRemoteFile(
        url: document.documentUrl,
        fileName: document.fileName,
      );
    } catch (_) {
      CustomToast.showToast('Unable to open document', type: ToastType.error);
    } finally {
      if (mounted) setState(() => _openingDocumentIds.remove(document.id));
    }
  }

  Future<void> _downloadDocument(EmployeeLeaveDocumentModel document) async {
    if (_downloadingDocumentIds.contains(document.id)) return;
    setState(() => _downloadingDocumentIds.add(document.id));
    try {
      await context.read<DownloadManager>().downloadFileToDownloads(
        url: document.documentUrl,
        fileName: document.fileName,
      );
      CustomToast.showToast(
        '${document.fileName} downloaded successfully',
        type: ToastType.success,
      );
    } catch (_) {
      // DownloadManager reports the failure and updates the system notification.
    } finally {
      if (mounted) setState(() => _downloadingDocumentIds.remove(document.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<EmployeeLeaveManagementDetailsProvider>();

    if (provider.permissionStatus == DataUiStatus.initial ||
        provider.permissionStatus == DataUiStatus.loading) {
      return Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded),
            onPressed: () => AppRoutes.navigatorKey.currentState?.pop(),
          ),
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (!provider.hasViewPermission) {
      return Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded),
            onPressed: () => AppRoutes.navigatorKey.currentState?.pop(),
          ),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: NoPermissionDialog(
              requiredPermission: PermissionCheckRequest(
                PermissionFeature.employeeLeaveManagement,
                PermissionAction.view,
              ),
            ),
          ),
        ),
      );
    }

    final details = provider.details;

    return Scaffold(
      floatingActionButton: _buildFab(context, provider, details),
      body: RefreshIndicator(
        onRefresh: () =>
            provider.fetchDetails(widget.leaveRequestId, force: true),
        child: CustomScrollView(
          slivers: [
            CustomSliverAppBar(
              floating: true,
              pinned: true,
              leading: IconButton(
                onPressed: () => AppRoutes.navigatorKey.currentState?.pop(),
                icon: const Icon(Icons.arrow_back_ios_new_rounded),
              ),
              title: 'Leave Request Details',
              subtitle: details == null ? null : '#${details.id}',
              actions: [
                if (provider.hasExportPermission)
                  IconButton(
                    tooltip: 'Download PDF',
                    onPressed: provider.detailsStatus == DataUiStatus.loaded
                        ? () => _downloadPdf(context)
                        : null,
                    icon: const Icon(Icons.picture_as_pdf_rounded, color: Colors.redAccent,),
                  ),
              ],
            ),
            ..._buildBodySlivers(context, provider, details),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildBodySlivers(
    BuildContext context,
    EmployeeLeaveManagementDetailsProvider provider,
    EmployeeLeaveRequestDetailModel? details,
  ) {
    if (provider.detailsStatus == DataUiStatus.initial ||
        provider.detailsStatus == DataUiStatus.loading) {
      return const [
        SliverFillRemaining(
          child: GenericSkeletonLoader(itemCount: 4, itemHeight: 150),
        ),
      ];
    }
    if (provider.detailsStatus == DataUiStatus.error) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                provider.detailsError ?? 'Failed to load leave request details',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      ];
    }
    if (details == null) {
      return const [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(child: Text('No details available')),
        ),
      ];
    }
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
        sliver: SliverList.list(
          children: [
            _statusCard(context, details),
            const SizedBox(height: 12),
            _employeeCard(context, details),
            const SizedBox(height: 12),
            _leavePolicyCard(context, details),
            const SizedBox(height: 12),
            _reasonCard(context, details),
            const SizedBox(height: 12),
            _documentsCard(context, details),
            const SizedBox(height: 12),
            _auditCard(context, details),
          ],
        ),
      ),
    ];
  }

  Widget _statusCard(
    BuildContext context,
    EmployeeLeaveRequestDetailModel details,
  ) {
    return InfoCardDetailed(
      icon: Icons.event_available_rounded,
      color: employeeLeaveStatusColor(details.status),
      title: details.leavePolicy.leaveType,
      subtitle: employeeLeavePeriod(
        details.leaveStartDate,
        details.leaveEndDate,
      ),
      rows: [
        InfoRow(
          icon: Icons.flag_outlined,
          iconColor: employeeLeaveStatusColor(details.status),
          label: 'Status',
          valueWidget: SolidColorChip(
            label: details.status,
            color: employeeLeaveStatusColor(details.status),
          ),
        ),
        InfoRow(
          icon: Icons.calendar_today_outlined,
          label: 'Leave Days',
          value: '${details.leaveDays} day${details.leaveDays == 1 ? '' : 's'}',
        ),
      ],
    );
  }

  Widget _employeeCard(
    BuildContext context,
    EmployeeLeaveRequestDetailModel details,
  ) {
    final employee = details.employee;
    return InfoCardDetailed(
      icon: Icons.badge_outlined,
      color: AppTheme.secondaryColor,
      title: 'Employee',
      rows: [
        InfoRow(
          icon: Icons.badge_outlined,
          iconColor: AppTheme.secondaryColor,
          label: 'Employee ID',
          value: employee.employeeId,
        ),
        InfoRow(
          icon: Icons.person_outline_rounded,
          iconColor: AppTheme.secondaryColor,
          label: 'Name',
          value: employee.fullName.isEmpty ? 'N/A' : employee.fullName,
        ),
        InfoRow(
          icon: Icons.work_outline_rounded,
          iconColor: AppTheme.secondaryColor,
          label: 'Designation',
          value: employee.designation.isEmpty ? 'N/A' : employee.designation,
        ),
        InfoRow(
          icon: Icons.groups_2_outlined,
          iconColor: AppTheme.secondaryColor,
          label: 'Department',
          value: employee.department.isEmpty ? 'N/A' : employee.department,
        ),
      ],
    );
  }

  Widget _leavePolicyCard(
    BuildContext context,
    EmployeeLeaveRequestDetailModel details,
  ) {
    final policy = details.leavePolicy;
    return InfoCardDetailed(
      icon: Icons.event_note_rounded,
      color: Colors.teal,
      title: 'Leave Policy',
      rows: [
        InfoRow(
          icon: Icons.label_outline_rounded,
          iconColor: Colors.teal,
          label: 'Leave Type',
          value: policy.leaveType,
        ),
        InfoRow(
          icon: Icons.calendar_month_outlined,
          iconColor: Colors.teal,
          label: 'Days / Year',
          value: policy.leaveDaysPerYear.toString(),
        ),
        InfoRow(
          icon: Icons.beach_access_outlined,
          iconColor: Colors.teal,
          label: 'Include Holidays',
          valueWidget: _boolChip(policy.includeHolidays),
        ),
        InfoRow(
          icon: Icons.star_outline_rounded,
          iconColor: Colors.teal,
          label: 'Special Leave',
          valueWidget: _boolChip(policy.isSpecialLeave),
        ),
        InfoRow(
          icon: Icons.attach_file_rounded,
          iconColor: Colors.teal,
          label: 'Document Upload Allowed',
          valueWidget: _boolChip(policy.allowDocumentUpload),
        ),
        if (policy.termsAndConditions.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text(
                'Terms & Conditions',
                style: Theme.of(context).textTheme.labelLarge,
              ),
              childrenPadding: const EdgeInsets.only(bottom: 8),
              expandedAlignment: Alignment.centerLeft,
              children: [
                Text(
                  policy.termsAndConditions,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _boolChip(bool value) {
    return GenericChip(
      label: value ? 'Yes' : 'No',
      color: value ? Colors.green : Colors.grey,
    );
  }

  Widget _reasonCard(
    BuildContext context,
    EmployeeLeaveRequestDetailModel details,
  ) {
    return InfoCardDetailed(
      icon: Icons.notes_rounded,
      color: Colors.indigo,
      title: 'Reason for Leave',
      rows: [
        Text(
          details.leaveReason.isEmpty ? 'N/A' : details.leaveReason,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }

  Widget _documentsCard(
    BuildContext context,
    EmployeeLeaveRequestDetailModel details,
  ) {
    return InfoCardDetailed(
      icon: Icons.folder_outlined,
      color: Colors.brown,
      title: 'Supporting Documents',
      rows: [
        if (details.documents.isEmpty)
          Text(
            'No documents attached',
            style: Theme.of(context).textTheme.bodySmall,
          )
        else
          for (final document in details.documents)
            EmployeeLeaveDocumentTile(
              fileName: document.fileName,
              extension: employeeLeaveFileExtension(document.fileName),
              subtitle: document.uploadedAt == null
                  ? null
                  : 'Uploaded ${DateFormat('dd MMM yyyy').format(document.uploadedAt!.toLocal())}',
              trailingBadge: GenericChip(
                label: 'Attached',
                color: Colors.blue,
                fontSize: Theme.of(context).textTheme.labelSmall?.fontSize,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              ),
              networkImageUrl: document.documentUrl,
              onView: () => _viewDocument(document),
              onDownload: () => _downloadDocument(document),
              isOpening: _openingDocumentIds.contains(document.id),
              isDownloading: _downloadingDocumentIds.contains(document.id),
            ),
      ],
    );
  }

  Widget _auditCard(
    BuildContext context,
    EmployeeLeaveRequestDetailModel details,
  ) {
    return InfoCardDetailed(
      icon: Icons.event_note_rounded,
      color: Colors.blueGrey,
      title: 'Audit',
      rows: [
        InfoRow(
          icon: Icons.person_add_alt_outlined,
          iconColor: Colors.blueGrey,
          label: 'Created By',
          value: details.createdBy.fullName.isEmpty
              ? 'N/A'
              : details.createdBy.fullName,
        ),
        InfoRow(
          icon: Icons.add_circle_outline_rounded,
          iconColor: Colors.blueGrey,
          label: 'Created At',
          value: formatEmployeeLeaveDateTime(details.createdAt),
        ),
      ],
    );
  }

  Widget? _buildFab(
    BuildContext context,
    EmployeeLeaveManagementDetailsProvider provider,
    EmployeeLeaveRequestDetailModel? details,
  ) {
    if (details == null || provider.detailsStatus != DataUiStatus.loaded) {
      return null;
    }
    final actions = <ActionButton>[];
    if (provider.hasAuditViewPermission) {
      actions.add(
        ActionButton(
          onPressed: () => _openHistory(context),
          icon: Icons.history_rounded,
          color: AppTheme.secondaryColor,
          tooltip: 'Audit History',
        ),
      );
    }
    if (provider.hasCancelPermission && details.canCancel) {
      actions.add(
        ActionButton(
          onPressed: () => _confirmCancel(context, details),
          icon: Icons.event_busy_rounded,
          color: AppTheme.dangerColor,
          tooltip: 'Cancel Leave Request',
        ),
      );
    }
    if (provider.hasUpdatePermission && details.canUpdate) {
      actions.add(
        ActionButton(
          onPressed: () => _openEditModal(context, details),
          icon: Icons.edit_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Edit Leave Request',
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
    return ExpandableFab(distance: 112, children: actions);
  }
}
