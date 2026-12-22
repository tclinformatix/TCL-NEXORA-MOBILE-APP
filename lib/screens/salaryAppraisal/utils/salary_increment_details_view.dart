import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../../models/permission_models.dart';
import '../../../models/salaryAppraisal/salary_increment_models.dart';
import '../../../providers/salaryAppraisalProviders/salary_increment_details_provider_base.dart';
import '../../../routes/app_routes.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../utils/permission_registry.dart';
import '../../../widgets/cards/info_card.dart';
import '../../../widgets/dialogs/confirmation_dialogs.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/custom_sliver_app_bar.dart';
import '../../../widgets/general/details_app_bar_actions.dart';
import '../../../widgets/general/expandable_fab.dart';
import '../../../widgets/general/no_permission.dart';
import '../../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../../../widgets/sections/signatory_details_section.dart';
import 'salary_increment_utils.dart';
import '../../salary/utils/salary_structure_utils.dart';
import '../../salary/utils/salary_type_utils.dart';

// The details page shared by My Salary Increment Requests and Employee Salary
// Increment Management. Both screens own their provider, their route arguments
// and the reactions to an action (refreshing their own list); everything that
// is rendered lives here.

/// Asks before submitting the request for approval. True when confirmed.
Future<bool> confirmSalaryIncrementSubmit(BuildContext context) async {
  final confirmed = await showAppDialog<bool>(
    context: context,
    builder: (dialogContext) => ActionConfirmationDialog(
      icon: Icons.send_rounded,
      primaryColor: Colors.teal,
      title: 'Submit Salary Increment Request',
      subtitle:
          'Submit this request for approval? You will not be able to edit it '
          'afterwards.',
      isIrreversible: true,
      confirmLabel: 'Submit',
      confirmIcon: Icons.send_rounded,
      onConfirm: () => Navigator.pop(dialogContext, true),
    ),
  );
  return confirmed == true;
}

/// Asks before cancelling the request. True when confirmed.
Future<bool> confirmSalaryIncrementCancel(BuildContext context) async {
  final confirmed = await showAppDialog<bool>(
    context: context,
    builder: (dialogContext) => ActionConfirmationDialog(
      icon: Icons.block_rounded,
      primaryColor: AppTheme.dangerColor,
      title: 'Cancel Salary Increment Request',
      subtitle: 'Are you sure you want to cancel this request?',
      isIrreversible: true,
      confirmLabel: 'Cancel Request',
      confirmIcon: Icons.block_rounded,
      onConfirm: () => Navigator.pop(dialogContext, true),
    ),
  );
  return confirmed == true;
}

/// Details page for one salary increment request.
///
/// Update, submit and cancel are only available here (each gated on its
/// permission *and* the response's `can_*` flag). The Signatories icon appears
/// once the request has been submitted and the backend returns approval layers.
/// On HR's page ([isHr]) an approver may decide from the modal when the backend
/// says the signed-in employee can; on the employee's own page the chain is
/// view-only.
///
/// [extraFabActions] come before the standard actions (e.g. audit history). The
/// screen must rebuild this when [provider] notifies (watch it).
class SalaryIncrementDetailsView extends StatelessWidget {
  final SalaryIncrementDetailsProviderBase provider;
  final int requestId;
  final bool isHr;
  final Future<void> Function(
    BuildContext context,
    SalaryIncrementDetailModel details,
  )
  onEdit;
  final Future<void> Function(BuildContext context) onSubmit;
  final Future<void> Function(BuildContext context) onCancel;
  final List<ActionButton> extraFabActions;

  const SalaryIncrementDetailsView({
    super.key,
    required this.provider,
    required this.requestId,
    required this.isHr,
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
    final employee = details?.employee;
    return Scaffold(
      body: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) => [
          CustomSliverAppBar(
            floating: true,
            pinned: true,
            leading: IconButton(
              tooltip: 'Back',
              onPressed: () => AppRoutes.navigatorKey.currentState?.pop(),
              icon: const Icon(Icons.arrow_back_ios_new_rounded),
            ),
            title:
                'Salary Increment ${details == null ? 'Details' : '#${details.id}'}',
            subtitle: details == null
                ? null
                : isHr && employee != null
                ? '${employee.displayName} (${employee.employeeId})'
                : 'Requested ${formatSalaryTypeDateTime(details.createdAt)}',
            actions: buildDetailsAppBarActions(
              signatories: hasSignatories && signatories != null
                  ? DetailsBarAction(
                      label: 'Signatories',
                      icon: Icons.groups_rounded,
                      onPressed: () => showSignatoryModal(
                        context,
                        isHr
                            ? SignatoryDetailsSection.hrm(
                                details: signatories,
                                title: 'Salary Increment Signatories',
                                history: details?.signatoryHistory,
                                refreshData: () => provider.fetchDetails(
                                  requestId,
                                  force: true,
                                  silent: true,
                                ),
                              )
                            : SignatoryDetailsSection.viewOnly(
                                title: 'Salary Increment Signatories',
                                signatories: signatories.layers,
                                reportedStatus: signatories.overallStatus,
                                history: details?.signatoryHistory,
                              ),
                      ),
                    )
                  : null,
            ),
          ),
        ],
        body: _DetailsBody(
          provider: provider,
          requestId: requestId,
          isHr: isHr,
          onEdit: onEdit,
          onSubmit: onSubmit,
          onCancel: onCancel,
          extraFabActions: extraFabActions,
        ),
      ),
    );
  }

  AppBar _backBar() {
    return AppBar(
      leading: IconButton(
        tooltip: 'Back',
        icon: const Icon(Icons.arrow_back_ios_new_rounded),
        onPressed: () => AppRoutes.navigatorKey.currentState?.pop(),
      ),
    );
  }
}

class _DetailsBody extends StatelessWidget {
  final SalaryIncrementDetailsProviderBase provider;
  final int requestId;
  final bool isHr;
  final Future<void> Function(
    BuildContext context,
    SalaryIncrementDetailModel details,
  )
  onEdit;
  final Future<void> Function(BuildContext context) onSubmit;
  final Future<void> Function(BuildContext context) onCancel;
  final List<ActionButton> extraFabActions;

  const _DetailsBody({
    required this.provider,
    required this.requestId,
    required this.isHr,
    required this.onEdit,
    required this.onSubmit,
    required this.onCancel,
    required this.extraFabActions,
  });

  @override
  Widget build(BuildContext context) {
    final details = provider.details;
    return SafeArea(
      top: false,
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
                  child: GenericSkeletonLoader(itemCount: 4, itemHeight: 170),
                )
              else if (provider.detailsStatus == DataUiStatus.error)
                _message(
                  provider.detailsError ??
                      'Failed to load salary increment request',
                )
              else if (details == null)
                _message('No details available')
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
                  sliver: SliverList.list(
                    children: [
                      _requestCard(context, details),
                      const SizedBox(height: 12),
                      _salaryCard(details),
                      const SizedBox(height: 12),
                      _comparisonCard(context, details),
                      const SizedBox(height: 12),
                      if (isHr && details.employee != null) ...[
                        _employeeCard(details.employee!),
                        const SizedBox(height: 12),
                      ],
                      _timelineCard(details),
                      const SizedBox(height: 12),
                      _remarksCard(context, details),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _message(String text) {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(text, textAlign: TextAlign.center),
        ),
      ),
    );
  }

  Widget _requestCard(BuildContext context, SalaryIncrementDetailModel details) {
    final color = salaryIncrementStatusColor(details.status);
    return InfoCardDetailed(
      icon: Icons.trending_up_rounded,
      color: color,
      title: 'Increment Request',
      subtitle: 'Request #${details.id}',
      rows: [
        InfoRow(
          icon: Icons.flag_outlined,
          iconColor: color,
          label: 'Status',
          valueWidget: SolidColorChip(
            label: details.statusDisplay,
            color: color,
            fontSize: Theme.of(context).textTheme.labelLarge?.fontSize,
          ),
        ),
        InfoRow(
          icon: Icons.percent_rounded,
          label: 'Increment',
          value: formatIncrementPercentage(details.incrementPercentage),
        ),
        InfoRow(
          icon: Icons.manage_accounts_outlined,
          label: 'Raised By',
          value: details.createdByHr ? 'HR' : 'Employee',
        ),
        InfoRow(
          icon: Icons.task_alt_rounded,
          label: 'Payroll',
          value: details.isApplied
              ? 'Applied${details.appliedAt == null ? '' : ' on ${formatSalaryStructureDate(details.appliedAt)}'}'
              : 'Not applied yet',
        ),
      ],
    );
  }

  Widget _salaryCard(SalaryIncrementDetailModel details) {
    return InfoCardDetailed(
      icon: Icons.account_balance_wallet_outlined,
      color: AppTheme.primaryColor,
      title: 'Salary Breakdown',
      rows: [
        InfoRow(
          icon: Icons.payments_outlined,
          label: 'Current Salary',
          value: formatIncrementAmount(details.currentSalary),
        ),
        InfoRow(
          icon: Icons.add_circle_outline_rounded,
          label: 'Increment Amount',
          value: '+${formatIncrementAmount(details.finalIncrement)}',
        ),
        InfoRow(
          icon: Icons.trending_up_rounded,
          iconColor: Colors.green,
          label: 'Proposed Salary',
          valueWidget: Builder(
            builder: (context) => Text(
              formatIncrementAmount(details.finalSalary),
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.bold,
                color: Colors.green,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _comparisonCard(
    BuildContext context,
    SalaryIncrementDetailModel details,
  ) {
    final theme = Theme.of(context);
    return InfoCardDetailed(
      icon: Icons.compare_arrows_rounded,
      color: Colors.indigo,
      title: 'Assignment Comparison',
      subtitle: 'Current vs proposed',
      rows: [
        for (final change in details.changes)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Row(
                  spacing: 8,
                  children: [
                    Text(change.label, style: theme.textTheme.labelLarge),
                    if (change.changed)
                      GenericChip(
                        label: 'Changed',
                        color: AppTheme.primaryColor,
                        fontSize: theme.textTheme.labelMedium?.fontSize,
                      ),
                  ],
                ),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 6,
                  children: [
                    Text(
                      change.current?.label ?? '—',
                      style: theme.textTheme.bodySmall,
                    ),
                    const Icon(Icons.arrow_forward_rounded, size: 14),
                    Text(
                      change.proposed?.label ?? '—',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: change.changed ? AppTheme.primaryColor : null,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _employeeCard(SalaryIncrementEmployee employee) {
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

  Widget _timelineCard(SalaryIncrementDetailModel details) {
    return InfoCardDetailed(
      icon: Icons.calendar_month_outlined,
      color: Colors.teal,
      title: 'Timeline',
      rows: [
        InfoRow(
          icon: Icons.event_available_outlined,
          label: 'Effective From',
          value: formatSalaryStructureDate(details.effectiveFrom),
        ),
        InfoRow(
          icon: Icons.event_busy_outlined,
          label: 'Effective To',
          value: details.effectiveTo == null
              ? 'Open-ended'
              : formatSalaryStructureDate(details.effectiveTo),
        ),
        InfoRow(
          icon: Icons.add_circle_outline_rounded,
          label: 'Created',
          value: formatSalaryTypeDateTime(details.createdAt),
        ),
        InfoRow(
          icon: Icons.update_rounded,
          label: 'Last Updated',
          value: formatSalaryTypeDateTime(details.updatedAt),
        ),
      ],
    );
  }

  Widget _remarksCard(
    BuildContext context,
    SalaryIncrementDetailModel details,
  ) {
    final textTheme = Theme.of(context).textTheme;
    final remarks = details.remarks;
    return InfoCardDetailed(
      icon: Icons.notes_rounded,
      color: Colors.blueGrey,
      title: 'Remarks',
      rows: [
        SizedBox(
          width: double.infinity,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              remarks ?? 'No remarks provided.',
              style: remarks == null
                  ? textTheme.labelLarge?.copyWith(fontStyle: FontStyle.italic)
                  : textTheme.bodySmall,
            ),
          ),
        ),
      ],
    );
  }

  Widget? _buildFab(BuildContext context, SalaryIncrementDetailModel? details) {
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
    return ExpandableFab(
      children: actions,
    );
  }
}
