import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/leaveManagement/my_encashment_request_models.dart';
import '../../models/permission_models.dart';
import '../../providers/leaveManagementProviders/my_encashment_request_details_provider.dart';
import '../../providers/leaveManagementProviders/my_encashment_requests_provider.dart';
import '../../routes/app_routes.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/info_card.dart';
import '../../widgets/dialogs/confirmation_dialogs.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/text_item_display_widgets.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../../widgets/sections/signatory_details_section.dart';
import 'modals/my_encashment_request_form_modal.dart';
import 'utils/employee_leave_management_utils.dart';
import 'utils/my_encashment_widgets.dart';
import 'utils/my_leave_balance_widgets.dart';

/// Details page for one of the signed-in employee's encashment requests.
///
/// Update, submit and cancel are only available here (each gated on its
/// permission *and* the response's `can_*` flag). The Signatories tab appears
/// once the request has been submitted and the backend returns approval layers;
/// the requester only watches it, so no approve / reject / override is offered.
class MyEncashmentRequestDetailsScreen extends StatefulWidget {
  final int requestId;

  const MyEncashmentRequestDetailsScreen({super.key, required this.requestId});

  @override
  State<MyEncashmentRequestDetailsScreen> createState() =>
      _MyEncashmentRequestDetailsScreenState();
}

class _MyEncashmentRequestDetailsScreenState
    extends State<MyEncashmentRequestDetailsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      context.read<MyEncashmentRequestDetailsProvider>().resetState();
      await _refresh();
    });
  }

  Future<void> _refresh() async {
    final provider = context.read<MyEncashmentRequestDetailsProvider>();
    await provider.checkPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.fetchDetails(widget.requestId, force: true);
  }

  /// The list screen's provider is independent of this one, so a change made
  /// here has to be pushed to it explicitly (keeping the page and summary
  /// the user was on in sync).
  Future<void> _refreshList(BuildContext context) {
    return context.read<MyEncashmentRequestsProvider>().refreshAfterChange();
  }

  Future<void> _openEditModal(
    BuildContext context,
    MyEncashmentDetailModel details,
  ) async {
    final provider = context.read<MyEncashmentRequestDetailsProvider>();
    final result = await showModalBottomSheet<MyEncashmentFormResult>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => MyEncashmentRequestFormModal.edit(
        initialDetails: details,
        loadEncashable: () => provider.fetchEncashableForEdit(details),
      ),
    );
    if (result == null || !context.mounted) return;
    final success = await provider.updateRequest(
      widget.requestId,
      numberOfDays: result.numberOfDays,
      employeeComments: result.employeeComments,
    );
    if (!context.mounted || !success) return;
    await _refreshList(context);
  }

  Future<void> _confirmSubmit(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => ActionConfirmationDialog(
        icon: Icons.send_rounded,
        primaryColor: AppTheme.primaryColor,
        title: 'Submit Encashment Request',
        subtitle:
            'Submit this encashment request for approval? You will not be able to edit it afterwards.',
        isIrreversible: true,
        confirmLabel: 'Submit',
        confirmIcon: Icons.send_rounded,
        onConfirm: () => Navigator.pop(context, true),
        onCancel: () => Navigator.pop(context, false),
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final provider = context.read<MyEncashmentRequestDetailsProvider>();
    final success = await provider.submitRequest(widget.requestId);
    if (!context.mounted || !success) return;
    await _refreshList(context);
  }

  Future<void> _confirmCancel(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => ActionConfirmationDialog(
        icon: Icons.block_rounded,
        primaryColor: AppTheme.dangerColor,
        title: 'Cancel Encashment Request',
        subtitle: 'Are you sure you want to cancel this encashment request?',
        isIrreversible: true,
        confirmLabel: 'Cancel Request',
        confirmIcon: Icons.block_rounded,
        onConfirm: () => Navigator.pop(context, true),
        onCancel: () => Navigator.pop(context, false),
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final provider = context.read<MyEncashmentRequestDetailsProvider>();
    final success = await provider.cancelRequest(widget.requestId);
    if (!context.mounted || !success) return;
    await _refreshList(context);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MyEncashmentRequestDetailsProvider>();

    if (provider.permissionStatus == DataUiStatus.initial ||
        provider.permissionStatus == DataUiStatus.loading) {
      return Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded),
            onPressed: () => AppRoutes.navigatorKey.currentState?.pop(),
          ),
        ),
        body: const Center(child: CircularProgressIndicator.adaptive()),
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
                PermissionFeature.employeeEncashment,
                PermissionAction.view,
              ),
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
              title: 'Encashment Request Details',
              subtitle: details == null ? null : '#${details.id}',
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
              _EncashmentDetailsTab(
                requestId: widget.requestId,
                openEditModal: _openEditModal,
                confirmSubmit: _confirmSubmit,
                confirmCancel: _confirmCancel,
              ),
              if (hasSignatories && details != null && signatories != null)
                SignatoryDetailsSection(
                  taskType: SignatoryTaskType.leaveEncashment,
                  taskObjectId: signatories.taskObjectId.isEmpty
                      ? details.id.toString()
                      : signatories.taskObjectId,
                  title: 'Encashment Signatories',
                  auditHistoryTitle: 'Signatory Audit History',
                  signatories: signatories.layers,
                  hasApprovePermission: false,
                  hasRejectPermission: false,
                  hasOverridePermission: false,
                  hasAuditViewPermission: false,
                  backend: BackendSource.hrm,
                  refreshData: () =>
                      provider.fetchDetails(widget.requestId, force: true),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EncashmentDetailsTab extends StatelessWidget {
  final int requestId;
  final Future<void> Function(
    BuildContext context,
    MyEncashmentDetailModel details,
  )
  openEditModal;
  final Future<void> Function(BuildContext context) confirmSubmit;
  final Future<void> Function(BuildContext context) confirmCancel;

  const _EncashmentDetailsTab({
    required this.requestId,
    required this.openEditModal,
    required this.confirmSubmit,
    required this.confirmCancel,
  });

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MyEncashmentRequestDetailsProvider>();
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
                  child: GenericSkeletonLoader(itemCount: 3, itemHeight: 170),
                )
              else if (provider.detailsStatus == DataUiStatus.error)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        provider.detailsError ??
                            'Failed to load encashment request details',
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
                      _requestCard(details),
                      const SizedBox(height: 12),
                      _employeeCard(details),
                      const SizedBox(height: 12),
                      _remarksCard(context, details),
                      const SizedBox(height: 12),
                      _auditCard(details),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _requestCard(MyEncashmentDetailModel details) {
    final color = encashmentStatusColor(details.status);
    return InfoCardDetailed(
      icon: Icons.account_balance_wallet_outlined,
      color: color,
      title: 'Earned Leave Encashment',
      subtitle: 'Request #${details.id}',
      rows: [
        InfoRow(
          icon: Icons.flag_outlined,
          iconColor: color,
          label: 'Status',
          valueWidget: SolidColorChip(
            label: details.statusDisplay,
            color: color,
          ),
        ),
        InfoRow(
          icon: Icons.calendar_today_outlined,
          label: 'Days Requested',
          value: formatLeaveDaysLabel(details.numberOfDaysRequested),
        ),
        InfoRow(
          icon: Icons.payments_outlined,
          label: 'Amount Encashed',
          value: formatEncashmentAmount(details.totalAmountEncashed),
        ),
        InfoRow(
          icon: Icons.manage_accounts_outlined,
          label: 'Created By',
          value: details.createdByHr ? 'HR' : 'Employee',
        ),
      ],
    );
  }

  Widget _employeeCard(MyEncashmentDetailModel details) {
    final employee = details.employee;
    String orDash(String value) => value.isEmpty ? '—' : value;
    return InfoCardDetailed(
      icon: Icons.person_outline_rounded,
      color: AppTheme.secondaryColor,
      title: 'Employee',
      subtitle: employee.fullName.isEmpty ? null : employee.fullName,
      rows: [
        InfoRow(
          icon: Icons.badge_outlined,
          label: 'Employee ID',
          value: orDash(employee.employeeId),
        ),
        InfoRow(
          icon: Icons.apartment_rounded,
          label: 'Department',
          value: orDash(employee.department),
        ),
        InfoRow(
          icon: Icons.work_outline_rounded,
          label: 'Designation',
          value: orDash(employee.designation),
        ),
        if (employee.status.isNotEmpty)
          InfoRow(
            icon: Icons.verified_user_outlined,
            label: 'Employee Status',
            value: employee.status,
          ),
      ],
    );
  }

  Widget _remarksCard(BuildContext context, MyEncashmentDetailModel details) {
    final textTheme = Theme.of(context).textTheme;
    final comments = details.employeeComments;
    return InfoCardDetailed(
      icon: Icons.notes_rounded,
      color: Colors.teal,
      title: 'Employee Remarks',
      rows: [
        SizedBox(
          width: double.infinity,
          child: Text(
            comments ?? 'No remarks provided.',
            style: comments == null
                ? textTheme.labelLarge?.copyWith(fontStyle: FontStyle.italic)
                : textTheme.bodySmall,
          ),
        ),
      ],
    );
  }

  Widget _auditCard(MyEncashmentDetailModel details) {
    return InfoCardDetailed(
      icon: Icons.history_toggle_off_rounded,
      color: Colors.blueGrey,
      title: 'Audit',
      rows: [
        InfoRow(
          icon: Icons.add_circle_outline_rounded,
          label: 'Created',
          value: formatEmployeeLeaveDateTime(details.createdAt),
        ),
        InfoRow(
          icon: Icons.update_rounded,
          label: 'Last Updated',
          value: formatEmployeeLeaveDateTime(details.updatedAt),
        ),
      ],
    );
  }

  Widget? _buildFab(
    BuildContext context,
    MyEncashmentRequestDetailsProvider provider,
    MyEncashmentDetailModel? details,
  ) {
    if (details == null || provider.detailsStatus != DataUiStatus.loaded) {
      return null;
    }
    final actions = <ActionButton>[];
    if (provider.hasCancelPermission && details.canCancel) {
      actions.add(
        ActionButton(
          onPressed: () => confirmCancel(context),
          icon: Icons.block_rounded,
          color: AppTheme.dangerColor,
          tooltip: 'Cancel Request',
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
}
