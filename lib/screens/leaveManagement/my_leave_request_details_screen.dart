import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../models/leaveManagement/employee_leave_management_models.dart';
import '../../models/permission_models.dart';
import '../../providers/leaveManagementProviders/my_leave_request_details_provider.dart';
import '../../providers/leaveManagementProviders/my_leave_requests_provider.dart';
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
import 'modals/my_leave_request_form_modal.dart';
import 'utils/leave_request_details_sections.dart';

/// Details page for one of the signed-in employee's own leave requests.
///
/// Same body as Employee Leave Management's details page
/// ([LeaveRequestDetailsSections]) with a smaller action set: edit and cancel
/// (both also gated on the response's `can_update` / `can_cancel`) and a PDF
/// export — no audit history. The approval chain is shown so the requester can
/// follow it, but never acted on: that is Employee Leave Management's page.
class MyLeaveRequestDetailsScreen extends StatefulWidget {
  final int leaveRequestId;

  const MyLeaveRequestDetailsScreen({super.key, required this.leaveRequestId});

  @override
  State<MyLeaveRequestDetailsScreen> createState() =>
      _MyLeaveRequestDetailsScreenState();
}

class _MyLeaveRequestDetailsScreenState
    extends State<MyLeaveRequestDetailsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  Future<void> _refresh() async {
    if (!mounted) return;
    final provider = context.read<MyLeaveRequestDetailsProvider>();
    provider.resetState();
    await provider.checkPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.fetchDetails(widget.leaveRequestId);
  }

  /// The list screen's provider is independent of this one, so a change made
  /// here has to be pushed to it explicitly (keeping the user's place in it).
  Future<void> _refreshList(BuildContext context) {
    return context.read<MyLeaveRequestsProvider>().fetchLeaveRequests(
      silent: true,
    );
  }

  Future<void> _openEditModal(
    BuildContext context,
    EmployeeLeaveRequestDetailModel details,
  ) async {
    final provider = context.read<MyLeaveRequestDetailsProvider>();
    final result = await showAppSheet<MyLeaveRequestFormResult>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => MyLeaveRequestFormModal.edit(
        leaveRequestId: widget.leaveRequestId,
        initialDetails: details,
      ),
    );
    if (result == null || !context.mounted) return;
    final success = await provider.updateLeaveRequest(
      widget.leaveRequestId,
      leavePolicyId: result.leavePolicyId,
      leaveStartDate: result.leaveStartDate,
      leaveEndDate: result.leaveEndDate,
      leaveReason: result.leaveReason,
      removedDocumentIds: result.removedDocumentIds,
      newDocuments: result.newDocuments,
    );
    if (!context.mounted || !success) return;
    await _refreshList(context);
  }

  Future<void> _confirmCancel(BuildContext context) async {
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
    final provider = context.read<MyLeaveRequestDetailsProvider>();
    final success = await provider.cancelLeaveRequest(widget.leaveRequestId);
    if (!context.mounted || !success) return;
    await _refreshList(context);
  }

  Future<void> _downloadPdf(BuildContext context) async {
    await context.read<MyLeaveRequestDetailsProvider>().downloadPdf(
      widget.leaveRequestId,
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MyLeaveRequestDetailsProvider>();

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
                PermissionFeature.myLeaveRequests,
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
                  signatories: details == null || details.approvals.isEmpty
                      ? null
                      : DetailsBarAction(
                          label: 'Approval Workflow',
                          icon: Icons.groups_rounded,
                          onPressed: () => showSignatoryModal(
                            context,
                            SignatoryDetailsSection.viewOnly(
                              title: 'Leave Approval Workflow',
                              signatories: details.approvals,
                              // The request's own status is the overall one;
                              // leave reports no overall status of its chain.
                              reportedStatus: details.status,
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
    MyLeaveRequestDetailsProvider provider,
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
    MyLeaveRequestDetailsProvider provider,
    EmployeeLeaveRequestDetailModel? details,
  ) {
    if (details == null || provider.detailsStatus != DataUiStatus.loaded) {
      return null;
    }
    final actions = <ActionButton>[];
    if (provider.hasCancelPermission && details.canCancel) {
      actions.add(
        ActionButton(
          onPressed: () => _confirmCancel(context),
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
