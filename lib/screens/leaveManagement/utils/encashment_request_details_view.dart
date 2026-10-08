import 'package:material_ui/material_ui.dart';

import '../../../models/leaveManagement/my_encashment_request_models.dart';
import '../../../models/permission_models.dart';
import '../../../providers/leaveManagementProviders/encashment_request_details_provider_base.dart';
import '../../../routes/app_routes.dart';
import '../../../services/api_service.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../utils/permission_registry.dart';
import '../../../widgets/cards/info_card.dart';
import '../../../widgets/dialogs/confirmation_dialogs.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/custom_sliver_app_bar.dart';
import '../../../widgets/general/expandable_fab.dart';
import '../../../widgets/general/no_permission.dart';
import '../../../widgets/general/text_item_display_widgets.dart';
import '../../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../../../widgets/sections/signatory_details_section.dart';
import 'employee_leave_management_utils.dart';
import 'my_encashment_widgets.dart';
import 'my_leave_balance_widgets.dart';

// The details page shared by My Encashment Requests and Employee Encashment
// Management. Both screens own their provider, their route arguments and the
// reactions to an action (refreshing their own list); everything that is
// rendered lives here.

/// Asks before submitting the request for approval. True when confirmed.
Future<bool> confirmEncashmentSubmit(BuildContext context) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (_) => ActionConfirmationDialog(
      icon: Icons.send_rounded,
      primaryColor: Colors.teal,
      title: 'Submit Encashment Request',
      subtitle:
          'Submit this encashment request for approval? You will not be able to edit it afterwards.',
      isIrreversible: true,
      confirmLabel: 'Submit',
      confirmIcon: Icons.send_rounded,
      onConfirm: () => Navigator.pop(context, true),
    ),
  );
  return confirmed == true;
}

/// Asks before cancelling the request. True when confirmed.
Future<bool> confirmEncashmentCancel(BuildContext context) async {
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
    ),
  );
  return confirmed == true;
}

/// Details page for one encashment request.
///
/// Update, submit and cancel are only available here (each gated on its
/// permission *and* the response's `can_*` flag). The Signatories tab appears
/// once the request has been submitted and the backend returns approval layers;
/// the viewer only watches it, so no approve / reject / override is offered.
///
/// [extraFabActions] come before the standard actions (e.g. audit history).
/// The screen must rebuild this when [provider] notifies (watch it).
class EncashmentRequestDetailsView extends StatelessWidget {
  final EncashmentRequestDetailsProviderBase provider;
  final int requestId;
  final bool isOwnDetails;
  final Future<void> Function(
    BuildContext context,
    MyEncashmentDetailModel details,
  )
  onEdit;
  final Future<void> Function(BuildContext context) onSubmit;
  final Future<void> Function(BuildContext context) onCancel;
  final List<ActionButton> extraFabActions;

  const EncashmentRequestDetailsView({
    super.key,
    required this.provider,
    required this.requestId,
    required this.isOwnDetails,
    required this.onEdit,
    required this.onSubmit,
    required this.onCancel,
    this.extraFabActions = const [],
  });

  @override
  Widget build(BuildContext context) {
    if (provider.permissionStatus == DataUiStatus.initial ||
        provider.permissionStatus == DataUiStatus.loading) {
      return Scaffold(
        appBar: _backBar(),
        body: const Center(child: CircularProgressIndicator.adaptive()),
      );
    }

    if (!provider.hasViewPermission) {
      return Scaffold(
        appBar: _backBar(),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: NoPermissionDialog(
              requiredPermission: PermissionCheckRequest(
                provider.permissionFeature,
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
              title: 'Encashment Request ${details == null ? 'Details' : '#${details.id}'}',
              subtitle: details == null ? null : '${!isOwnDetails ? 'Employee: ${details.employee.fullName}\n' : ''}Requested: ${formatEmployeeLeaveDateTime(details.createdAt)}',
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
                provider: provider,
                requestId: requestId,
                onEdit: onEdit,
                onSubmit: onSubmit,
                onCancel: onCancel,
                extraFabActions: extraFabActions,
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
                      provider.fetchDetails(requestId, force: true),
                ),
            ],
          ),
        ),
      ),
    );
  }

  AppBar _backBar() {
    return AppBar(
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new_rounded),
        onPressed: () => AppRoutes.navigatorKey.currentState?.pop(),
      ),
    );
  }
}

class _EncashmentDetailsTab extends StatelessWidget {
  final EncashmentRequestDetailsProviderBase provider;
  final int requestId;
  final Future<void> Function(
    BuildContext context,
    MyEncashmentDetailModel details,
  )
  onEdit;
  final Future<void> Function(BuildContext context) onSubmit;
  final Future<void> Function(BuildContext context) onCancel;
  final List<ActionButton> extraFabActions;

  const _EncashmentDetailsTab({
    required this.provider,
    required this.requestId,
    required this.onEdit,
    required this.onSubmit,
    required this.onCancel,
    required this.extraFabActions,
  });

  @override
  Widget build(BuildContext context) {
    final details = provider.details;
    return SafeArea(
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        floatingActionButton: _buildFab(context, details),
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
                EncashmentMessageSliver(
                  message:
                      provider.detailsError ??
                      'Failed to load encashment request details',
                )
              else if (details == null)
                const EncashmentMessageSliver(message: 'No details available')
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 88),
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

  Widget? _buildFab(BuildContext context, MyEncashmentDetailModel? details) {
    if (details == null || provider.detailsStatus != DataUiStatus.loaded) {
      return null;
    }
    final actions = <ActionButton>[...extraFabActions];
    if (provider.hasCancelPermission && details.canCancel) {
      actions.add(
        ActionButton(
          onPressed: () => onCancel(context),
          icon: Icons.block_rounded,
          color: AppTheme.dangerColor,
          tooltip: 'Cancel Request',
        ),
      );
    }
    if (provider.hasSubmitPermission && details.canSubmit) {
      actions.add(
        ActionButton(
          onPressed: () => onSubmit(context),
          icon: Icons.send_rounded,
          color: Colors.teal,
          tooltip: 'Submit for Approval',
        ),
      );
    }
    if (provider.hasUpdatePermission && details.canEdit) {
      actions.add(
        ActionButton(
          onPressed: () => onEdit(context, details),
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
    return ExpandableFab(distance: 112, children: actions);
  }
}
