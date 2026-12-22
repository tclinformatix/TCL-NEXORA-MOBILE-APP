import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../models/leaveManagement/employee_leave_management_models.dart';
import '../../models/permission_models.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../providers/leaveManagementProviders/employee_leave_management_details_provider.dart';
import '../../providers/leaveManagementProviders/employee_leave_management_provider.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/dialogs/confirmation_dialogs.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/details_app_bar_actions.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../../widgets/sections/signatory_details_section.dart';
import 'modals/employee_leave_form_modal.dart';
import 'utils/leave_request_details_sections.dart';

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
    final result = await showAppSheet<EmployeeLeaveFormResult>(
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
    await context.read<EmployeeLeaveManagementProvider>().fetchLeaveRequests(
      silent: true,
    );
  }

  Future<void> _confirmCancel(
    BuildContext context,
    EmployeeLeaveRequestDetailModel details,
  ) async {
    final confirmed = await showAppDialog<bool>(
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
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final provider = context.read<EmployeeLeaveManagementDetailsProvider>();
    final success = await provider.cancelLeaveRequest(widget.leaveRequestId);
    if (!context.mounted || !success) return;
    await context.read<EmployeeLeaveManagementProvider>().fetchLeaveRequests(
      silent: true,
    );
  }

  /// A decision can finish the whole chain, so the request's own status - and
  /// the list's - may have changed with it.
  Future<void> _refreshAfterDecision() async {
    if (!mounted) return;
    await context.read<EmployeeLeaveManagementDetailsProvider>().fetchDetails(
      widget.leaveRequestId,
      force: true,
    );
    if (!mounted) return;
    await context.read<EmployeeLeaveManagementProvider>().fetchLeaveRequests(
      silent: true,
    );
  }

  void _openHistory(BuildContext context) {
    final provider = context.read<EmployeeLeaveManagementDetailsProvider>();
    showAppSheet<void>(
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

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<EmployeeLeaveManagementDetailsProvider>();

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
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () =>
              provider.fetchDetails(widget.leaveRequestId, force: true),
          child: CustomScrollView(
            slivers: [
              CustomSliverAppBar(
                floating: true,
                pinned: true,
                leading: IconButton(
                  tooltip: 'Back',
                  onPressed: () => AppRoutes.navigatorKey.currentState?.pop(),
                  icon: const Icon(Icons.arrow_back_ios_new_rounded),
                ),
                title: 'Leave Request Details',
                subtitle: details == null ? null : '#${details.id}',
                actions: buildDetailsAppBarActions(
                  signatories: provider.approvals.isEmpty
                      ? null
                      : DetailsBarAction(
                          label: 'Approval Workflow',
                          icon: Icons.groups_rounded,
                          onPressed: () => showSignatoryModal(
                            context,
                            SignatoryDetailsSection.custom(
                              decisions: provider.approvalDecisions,
                              title: 'Leave Approval Workflow',
                              signatories: provider.approvals,
                              // The request's own status is the overall one;
                              // leave reports no overall status of its chain.
                              reportedStatus: details?.status,
                              refreshData: _refreshAfterDecision,
                            ),
                          ),
                        ),
                  actions: [
                    if (provider.hasExportPermission)
                      DetailsBarAction(
                        label: 'Download PDF',
                        icon: Icons.picture_as_pdf_rounded,
                        color: Colors.redAccent,
                        onPressed: provider.detailsStatus == DataUiStatus.loaded
                            ? () => _downloadPdf(context)
                            : null,
                      ),
                  ],
                ),
              ),
              ..._buildBodySlivers(provider, details),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildBodySlivers(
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
        sliver: SliverToBoxAdapter(
          child: LeaveRequestDetailsSections(details: details),
        ),
      ),
    ];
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
    return ExpandableFab(children: actions);
  }
}
