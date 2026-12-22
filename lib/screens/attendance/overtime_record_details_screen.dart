import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../models/attendance/overtime_models.dart';
import '../../models/permission_models.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../providers/attendanceProviders/overtime_record_details_provider.dart';
import '../../providers/attendanceProviders/overtime_record_provider.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/info_card.dart';
import '../../widgets/dialogs/confirmation_dialogs.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import 'overtime_record_tab.dart'
    show OvertimeRecordFormModal, formatOvertimeDate, overtimeRecordStatusColor;
import 'overtime_screen.dart' show formatDateTime;

class OvertimeRecordDetailsScreen extends StatefulWidget {
  final int recordId;
  const OvertimeRecordDetailsScreen({super.key, required this.recordId});

  @override
  State<OvertimeRecordDetailsScreen> createState() =>
      _OvertimeRecordDetailsScreenState();
}

class _OvertimeRecordDetailsScreenState
    extends State<OvertimeRecordDetailsScreen> {
  /// For the approve and reject dialog, which is still fading out when its
  /// answer arrives: the page owns it rather than the dialog.
  final _remarksController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  @override
  void dispose() {
    _remarksController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (!mounted) return;
    final provider = context.read<OvertimeRecordDetailsProvider>();
    provider.resetState();
    await provider.checkPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.fetchDetails(widget.recordId);
  }

  Future<void> _openEditModal(
    BuildContext context,
    OvertimeRecordDetailModel details,
  ) async {
    final provider = context.read<OvertimeRecordDetailsProvider>();
    final result = await showAppSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => OvertimeRecordFormModal(
        isEdit: true,
        recordId: widget.recordId,
        initialData: details,
      ),
    );

    if (result == null || !context.mounted) return;
    final success = await provider.updateRecord(widget.recordId, result);
    if (!context.mounted || !success) return;
    unawaited(
      context.read<OvertimeRecordProvider>().fetchRecords(silent: true),
    );
  }

  void _confirmDelete(BuildContext context, OvertimeRecordDetailModel details) {
    showAppDialog(
      context: context,
      builder: (dialogContext) => DeleteDialog(
        title: 'Delete Overtime Record',
        subtitle: 'Are you sure you want to delete this overtime record?',
        content: Text(
          '${details.employeeIdDisplay} - ${details.employeeName}',
          style: Theme.of(
            dialogContext,
          ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        isIrreversible: true,
        onDelete: () async {
          Navigator.pop(dialogContext);
          final provider = context.read<OvertimeRecordDetailsProvider>();
          final success = await provider.deleteRecord(widget.recordId);
          if (!context.mounted || !success) return;
          await context.read<OvertimeRecordProvider>().fetchRecords(
            silent: true,
          );
          if (!context.mounted) return;
          AppRoutes.navigatorKey.currentState?.pop();
        },
      ),
    );
  }

  void _openHistoryModal(BuildContext context) {
    final provider = context.read<OvertimeRecordDetailsProvider>();
    provider.fetchHistoryById(widget.recordId, force: true);
    showAppSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<OvertimeRecordDetailsProvider>(
        builder: (context, p, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () =>
              p.fetchHistoryById(widget.recordId, force: true),
          title: 'Overtime Record History',
          moduleHeaderWidget: Text(
            p.historyById?.moduleData?.name ??
                p.details?.employeeName ??
                'Overtime Record',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          data: p.historyById,
          status: p.historyByIdStatus,
          error: p.historyByIdError,
        ),
      ),
    );
  }

  void _confirmApproveOrReject(BuildContext context, {required bool approve}) {
    _remarksController.clear();
    showAppDialog(
      context: context,
      builder: (dialogContext) => ActionConfirmationDialog(
        icon: approve
            ? Icons.check_circle_outline_rounded
            : Icons.close_rounded,
        primaryColor: approve ? Colors.green : AppTheme.dangerColor,
        title: approve ? 'Approve Overtime Record' : 'Reject Overtime Record',
        subtitle:
            'Are you sure you want to ${approve ? "approve" : "reject"} this overtime record?',
        content: CustomTextFormField(
          controller: _remarksController,
          hint: 'Remarks (optional)',
          minLines: 2,
          maxLines: 4,
        ),
        isIrreversible: true,
        onConfirm: () async {
          final provider = context.read<OvertimeRecordDetailsProvider>();
          final success = await provider.approveOrReject(
            widget.recordId,
            status: approve ? 'APPROVED' : 'REJECTED',
            remarks: _remarksController.text.trim().isEmpty
                ? null
                : _remarksController.text.trim(),
          );
          if (!context.mounted) return;
          Navigator.pop(dialogContext);
          if (!success) return;
          unawaited(
            context.read<OvertimeRecordProvider>().fetchRecords(silent: true),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<OvertimeRecordDetailsProvider>();

    if (provider.permissionStatus == DataUiStatus.initial ||
        provider.permissionStatus == DataUiStatus.loading) {
      return Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Back',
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
            tooltip: 'Back',
            icon: const Icon(Icons.arrow_back_ios_new_rounded),
            onPressed: () => AppRoutes.navigatorKey.currentState?.pop(),
          ),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: NoPermissionDialog(
              requiredPermission: PermissionCheckRequest(
                PermissionFeature.overtimeRecord,
                PermissionAction.view,
              ),
            ),
          ),
        ),
      );
    }

    final details = provider.details;

    return Scaffold(
      resizeToAvoidBottomInset: false,
      floatingActionButton: _buildFab(context, provider, details),
      body: RefreshIndicator(
        onRefresh: () => provider.fetchDetails(widget.recordId, force: true),
        child: CustomScrollView(
          slivers: [
            CustomSliverAppBar(
              floating: true,
              pinned: true,
              leading: IconButton(
                tooltip: 'Back',
                icon: const Icon(Icons.arrow_back_ios_new_rounded),
                onPressed: () => AppRoutes.navigatorKey.currentState?.pop(),
              ),
              title: 'Overtime Record Details',
              subtitle: details?.employeeName,
              actions: _buildAppBarActions(context, provider, details),
            ),

            if (provider.detailsStatus == DataUiStatus.initial ||
                provider.detailsStatus == DataUiStatus.loading) ...[
              const SliverToBoxAdapter(
                child: Column(
                  children: [
                    SkeletonLoaderCard(height: 160),
                    SkeletonLoaderCard(height: 120),
                    SkeletonLoaderCard(height: 130),
                  ],
                ),
              ),
            ] else if (provider.detailsStatus == DataUiStatus.error) ...[
              SliverFillRemaining(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      provider.detailsError ??
                          'Failed to load overtime record details',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
            ] else if (details == null) ...[
              const SliverFillRemaining(
                child: Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('No details available'),
                  ),
                ),
              ),
            ] else ...[
              SliverList.list(
                children: [
                  _buildEmployeeCard(context, details),
                  _buildOvertimeCard(context, details),
                  _buildAmountsCard(context, details),
                  if (details.approvedBy != null || details.status != 'PENDING')
                    _buildApprovalCard(context, details),
                  _buildAuditCard(context, details),
                  const SizedBox(height: 88),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget>? _buildAppBarActions(
    BuildContext context,
    OvertimeRecordDetailsProvider provider,
    OvertimeRecordDetailModel? details,
  ) {
    if (provider.detailsStatus != DataUiStatus.loaded || details == null) {
      return null;
    }

    if (!(provider.hasApprovePermission && details.canApprove) &&
        !(provider.hasRejectPermission && details.canReject)) {
      return null;
    }

    final actions = <PopupMenuItem>[];
    if (provider.hasApprovePermission && details.canApprove) {
      actions.add(
        PopupMenuItem(
          child: const ListTile(
            leading: Icon(
              Icons.check_circle_outline_rounded,
              color: Colors.green,
            ),
            title: Text('Approve'),
          ),
          onTap: () => _confirmApproveOrReject(context, approve: true),
        ),
      );
    }
    if (provider.hasRejectPermission && details.canReject) {
      actions.add(
        PopupMenuItem(
          child: const ListTile(
            leading: Icon(Icons.close_rounded, color: AppTheme.dangerColor),
            title: Text('Reject'),
          ),
          onTap: () => _confirmApproveOrReject(context, approve: false),
        ),
      );
    }

    return actions.isEmpty
        ? null
        : [PopupMenuButton(itemBuilder: (context) => actions)];
  }

  Widget? _buildFab(
    BuildContext context,
    OvertimeRecordDetailsProvider provider,
    OvertimeRecordDetailModel? details,
  ) {
    if (provider.detailsStatus != DataUiStatus.loaded || details == null) {
      return null;
    }

    final actions = <ActionButton>[];
    if (provider.hasAuditViewPermission) {
      actions.add(
        ActionButton(
          onPressed: () => _openHistoryModal(context),
          icon: Icons.history_rounded,
          color: AppTheme.secondaryColor,
          tooltip: 'Audit History',
        ),
      );
    }

    if (provider.hasDeletePermission && details.canDelete) {
      actions.add(
        ActionButton(
          onPressed: () => _confirmDelete(context, details),
          icon: Icons.delete_rounded,
          color: AppTheme.dangerColor,
          tooltip: 'Delete Overtime Record',
        ),
      );
    }

    if (provider.hasUpdatePermission && details.canUpdate) {
      actions.add(
        ActionButton(
          onPressed: () => _openEditModal(context, details),
          icon: Icons.edit_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Edit Overtime Record',
        ),
      );
    }

    if (actions.isEmpty) return null;
    if (actions.length == 1) {
      return FloatingActionButton(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        onPressed: actions.first.onPressed,
        tooltip: actions.first.tooltip,
        child: Icon(actions.first.icon),
      );
    }

    return ExpandableFab(children: actions);
  }

  Widget _buildEmployeeCard(BuildContext context, OvertimeRecordDetailModel d) {
    return InfoCardDetailed(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      icon: Icons.badge_outlined,
      color: AppTheme.primaryColor,
      title: 'Employee',
      rows: [
        InfoRow(
          icon: Icons.person_outline_rounded,
          iconColor: AppTheme.primaryColor,
          label: 'Employee ID',
          value: d.employeeIdDisplay,
        ),
        InfoRow(
          icon: Icons.badge_outlined,
          iconColor: AppTheme.primaryColor,
          label: 'Employee Name',
          value: d.employeeName,
        ),
      ],
    );
  }

  Widget _buildOvertimeCard(BuildContext context, OvertimeRecordDetailModel d) {
    return InfoCardDetailed(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      icon: Icons.timelapse_rounded,
      color: Colors.teal,
      title: 'Overtime',
      rows: [
        InfoRow(
          icon: Icons.timelapse_rounded,
          iconColor: Colors.teal,
          label: 'Overtime Type',
          value: d.overtimeTypeName,
        ),
        InfoRow(
          icon: Icons.calendar_month_outlined,
          iconColor: Colors.teal,
          label: 'Pay Period',
          value: d.payPeriodName,
        ),
        InfoRow(
          icon: Icons.event_outlined,
          iconColor: Colors.teal,
          label: 'Overtime Date',
          value: formatOvertimeDate(d.overtimeDate),
        ),
        InfoRow(
          icon: Icons.hourglass_bottom_rounded,
          iconColor: Colors.teal,
          label: 'Hours Worked',
          value: d.hoursWorked,
        ),
        InfoRow(
          icon: Icons.rule_rounded,
          iconColor: Colors.teal,
          label: 'Status',
          valueWidget: SolidColorChip(
            label: d.status,
            color: overtimeRecordStatusColor(d.status),
            labelStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAmountsCard(BuildContext context, OvertimeRecordDetailModel d) {
    return InfoCardDetailed(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      icon: Icons.payments_outlined,
      color: Colors.green,
      title: 'Amounts',
      rows: [
        InfoRow(
          icon: Icons.attach_money_rounded,
          iconColor: Colors.green,
          label: 'Hourly Rate',
          value: d.hourlyRate,
        ),
        InfoRow(
          icon: Icons.payments_outlined,
          iconColor: Colors.green,
          label: 'Total Amount',
          value: d.totalAmount,
        ),
        InfoRow(
          icon: Icons.calculate_outlined,
          iconColor: Colors.green,
          label: 'Calculated Total',
          value: d.calculatedTotal.toString(),
        ),
      ],
    );
  }

  Widget _buildApprovalCard(BuildContext context, OvertimeRecordDetailModel d) {
    return InfoCardDetailed(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      icon: Icons.fact_check_outlined,
      color: Colors.indigo,
      title: 'Approval',
      rows: [
        InfoRow(
          icon: Icons.person_outline_rounded,
          iconColor: Colors.indigo,
          label: 'Approved/Rejected By',
          value: d.approvedByName ?? d.approvedBy ?? 'N/A',
        ),
        InfoRow(
          icon: Icons.access_time_rounded,
          iconColor: Colors.indigo,
          label: 'Approved/Rejected At',
          value: formatDateTime(d.approvedAt),
        ),
        InfoRow(
          icon: Icons.comment_outlined,
          iconColor: Colors.indigo,
          label: 'Remarks',
          value: d.remarks.isEmpty ? 'N/A' : d.remarks,
        ),
      ],
    );
  }

  Widget _buildAuditCard(BuildContext context, OvertimeRecordDetailModel d) {
    return InfoCardDetailed(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      icon: Icons.event_note_rounded,
      color: Colors.blueGrey,
      title: 'Audit',
      rows: [
        InfoRow(
          icon: Icons.add_circle_outline_rounded,
          iconColor: Colors.blueGrey,
          label: 'Created At',
          value: formatDateTime(d.createdAt),
        ),
        InfoRow(
          icon: Icons.update_rounded,
          iconColor: Colors.blueGrey,
          label: 'Updated At',
          value: formatDateTime(d.updatedAt),
        ),
      ],
    );
  }
}
