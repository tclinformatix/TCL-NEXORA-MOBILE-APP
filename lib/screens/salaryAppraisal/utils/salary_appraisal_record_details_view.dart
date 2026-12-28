import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';

import '../../../modals/audit_history_by_id_modal.dart';
import '../../../models/permission_models.dart';
import '../../../models/salaryAppraisal/salary_appraisal_record_models.dart';
import '../../../models/salaryAppraisal/salary_increment_models.dart'
    show SalaryIncrementEmployee;
import '../../../providers/salaryAppraisalProviders/salary_appraisal_details_providers.dart';
import '../../../routes/app_routes.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../utils/permission_registry.dart';
import '../../../widgets/cards/info_card.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/custom_sliver_app_bar.dart';
import '../../../widgets/general/details_app_bar_actions.dart';
import '../../../widgets/general/expandable_fab.dart';
import '../../../widgets/general/no_permission.dart';
import '../../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../../../widgets/sections/signatory_details_section.dart';
import '../../salary/utils/salary_structure_utils.dart';
import '../../salary/utils/salary_type_utils.dart';
import 'salary_appraisal_record_utils.dart';
import 'salary_increment_utils.dart';

/// Opens the record's audit history (`audit-view`) as a bottom sheet over the
/// details page. [P] is the screen's own details provider.
void showSalaryAppraisalRecordHistory<
  P extends SalaryAppraisalDetailsProviderBase
>(BuildContext context, {required int recordId, required String title}) {
  showAppSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    requestFocus: false,
    builder: (_) => Consumer<P>(
      builder: (context, current, _) => AuditHistoryByIdModal(
        fetchAuditHistory: () =>
            current.fetchHistoryById(recordId, force: true),
        title: '$title History',
        moduleHeaderWidget: Text(
          current.details?.employee?.displayName ?? title,
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        data: current.historyById,
        status: current.historyStatus,
        error: current.historyError,
      ),
    ),
  );
}

/// The details page shared by Employee Promotion and Appraisals and
/// Automated Salary Appraisals. Both screens own their provider and the
/// reactions to an action (refreshing their own list); everything that is
/// rendered lives here.
///
/// [fabActions] are the floating actions the screen's permissions and the
/// record's `can_*` flags allow. The Signatories icon appears when the record
/// carries approval layers (an appraisal HR raised, once submitted); an approver
/// decides from the modal, after which [onSignatoryChange] runs. The screen must
/// rebuild this when [provider] notifies (watch it).
class SalaryAppraisalRecordDetailsView extends StatelessWidget {
  final SalaryAppraisalDetailsProviderBase provider;
  final int recordId;

  /// Whether this is a policy-created appraisal, whose status is the approval
  /// HR gives it.
  final bool automated;
  final List<ActionButton> fabActions;
  final Future<void> Function()? onSignatoryChange;

  const SalaryAppraisalRecordDetailsView({
    super.key,
    required this.provider,
    required this.recordId,
    required this.automated,
    this.fabActions = const [],
    this.onSignatoryChange,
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
    final employee = details?.employee;
    final signatories = details?.signatoryDetails;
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
                '${automated ? 'Automated ' : ''}Appraisal ${details == null ? 'Details' : '#${details.id}'}',
            subtitle: employee == null
                ? null
                : '${employee.displayName} (${employee.employeeId})',
            actions: buildDetailsAppBarActions(
              signatories: signatories?.layers.isNotEmpty == true
                  ? DetailsBarAction(
                      label: 'Signatories',
                      icon: Icons.groups_rounded,
                      onPressed: () => showSignatoryModal(
                        context,
                        SignatoryDetailsSection.hrm(
                          details: signatories!,
                          title: 'Salary Appraisal Signatories',
                          history: details?.signatoryHistory,
                          refreshData: () async {
                            await provider.fetchDetails(
                              recordId,
                              force: true,
                              silent: true,
                            );
                            await onSignatoryChange?.call();
                          },
                        ),
                      ),
                    )
                  : null,
            ),
          ),
        ],
        body: _DetailsBody(
          provider: provider,
          recordId: recordId,
          automated: automated,
          fabActions: fabActions,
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
  final SalaryAppraisalDetailsProviderBase provider;
  final int recordId;
  final bool automated;
  final List<ActionButton> fabActions;

  const _DetailsBody({
    required this.provider,
    required this.recordId,
    required this.automated,
    required this.fabActions,
  });

  @override
  Widget build(BuildContext context) {
    final details = provider.details;
    return SafeArea(
      top: false,
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        floatingActionButton: _buildFab(details),
        body: RefreshIndicator(
          onRefresh: () => provider.fetchDetails(recordId, force: true),
          child: CustomScrollView(
            slivers: [
              if (provider.detailsStatus == DataUiStatus.initial ||
                  provider.detailsStatus == DataUiStatus.loading)
                const SliverFillRemaining(
                  child: GenericSkeletonLoader(itemCount: 4, itemHeight: 170),
                )
              else if (provider.detailsStatus == DataUiStatus.error)
                _message(
                  provider.detailsError ?? 'Failed to load salary appraisal',
                )
              else if (details == null)
                _message('No details available')
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
                  sliver: SliverList.list(
                    children: [
                      _appraisalCard(context, details),
                      const SizedBox(height: 12),
                      _salaryCard(details),
                      const SizedBox(height: 12),
                      _comparisonCard(context, details),
                      const SizedBox(height: 12),
                      if (details.employee != null) ...[
                        _employeeCard(details.employee!, details),
                        const SizedBox(height: 12),
                      ],
                      _timelineCard(details),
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

  Widget _appraisalCard(BuildContext context, SalaryAppraisalDetail details) {
    final fontSize = Theme.of(context).textTheme.labelLarge?.fontSize;
    final statusColor = automated
        ? salaryAppraisalApprovalColor(details.approvalStatus)
        : hrSalaryAppraisalStatusColor(
            details.signatoryStatus ?? details.workflowStatus,
          );
    final typeColor = salaryAppraisalTypeColor(details.appraisalType);
    return InfoCardDetailed(
      icon: Icons.price_change_rounded,
      color: statusColor,
      title: 'Salary Appraisal',
      rows: [
        if (automated)
          InfoRow(
            icon: Icons.flag_outlined,
            iconColor: statusColor,
            label: 'Approval',
            valueWidget: SolidColorChip(
              label: salaryAppraisalApprovalLabel(details.approvalStatus),
              color: statusColor,
              fontSize: fontSize,
            ),
          )
        else ...[
          _statusRow(
            Icons.flag_outlined,
            'Approval Status',
            details.signatoryStatus,
            fontSize,
          ),
          _statusRow(
            Icons.timelapse_rounded,
            'Workflow Status',
            details.workflowStatus,
            fontSize,
          ),
        ],
        InfoRow(
          icon: Icons.workspace_premium_outlined,
          label: 'Action Type',
          value: details.actionTypeDisplay.isEmpty
              ? '—'
              : details.actionTypeDisplay,
        ),
        InfoRow(
          icon: salaryAppraisalTypeIcon(details.appraisalType),
          iconColor: typeColor,
          label: automated ? 'Appraisal Type' : 'Salary Change',
          valueWidget: GenericChip(
            label: details.appraisalTypeDisplay.isEmpty
                ? '—'
                : details.appraisalTypeDisplay,
            color: typeColor,
            fontSize: fontSize,
          ),
        ),
        InfoRow(
          icon: Icons.percent_rounded,
          label: 'Change',
          value: formatAppraisalChange(
            details.changeBy,
            decrement: details.isDecrement,
          ),
        ),
        InfoRow(
          icon: Icons.task_alt_rounded,
          label: 'Payroll',
          value: details.isApplied
              ? 'Applied${details.appliedAt == null ? '' : ' on ${formatSalaryStructureDate(details.appliedAt)}'}'
              : 'Not applied yet',
        ),
        InfoRow(
          icon: Icons.block_rounded,
          label: 'Policy Excluded',
          value: details.isSkippedFromPolicy ? 'Yes (skipped)' : 'No',
        ),
        InfoRow(
          icon: Icons.auto_mode_rounded,
          label: 'Created By',
          value: details.autoCreated ? 'Yearly policy' : 'HR',
        ),
      ],
    );
  }

  InfoRow _statusRow(
    IconData icon,
    String label,
    String? status,
    double? fontSize,
  ) {
    if (status == null) return InfoRow(icon: icon, label: label, value: '—');
    final color = hrSalaryAppraisalStatusColor(status);
    return InfoRow(
      icon: icon,
      iconColor: color,
      label: label,
      valueWidget: SolidColorChip(
        label: hrSalaryAppraisalStatusLabel(status),
        color: color,
        fontSize: fontSize,
      ),
    );
  }

  Widget _salaryCard(SalaryAppraisalDetail details) {
    final typeColor = salaryAppraisalTypeColor(details.appraisalType);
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
          icon: details.isDecrement
              ? Icons.remove_circle_outline_rounded
              : Icons.add_circle_outline_rounded,
          iconColor: typeColor,
          label: details.isDecrement ? 'Decrement Amount' : 'Increment Amount',
          value: formatAppraisalChangeAmount(
            details.changeAmount,
            decrement: details.isDecrement,
          ),
        ),
        InfoRow(
          icon: salaryAppraisalTypeIcon(details.appraisalType),
          iconColor: typeColor,
          label: 'Final Salary',
          valueWidget: Builder(
            builder: (context) => Text(
              formatIncrementAmount(details.finalSalary),
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.bold,
                color: typeColor,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _comparisonCard(BuildContext context, SalaryAppraisalDetail details) {
    final theme = Theme.of(context);
    return InfoCardDetailed(
      icon: Icons.compare_arrows_rounded,
      color: Colors.indigo,
      title: 'Position & Structure Comparison',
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

  Widget _employeeCard(
    SalaryIncrementEmployee employee,
    SalaryAppraisalDetail details,
  ) {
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
          icon: Icons.business_rounded,
          label: 'Company',
          value: orDash(details.companyName),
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

  Widget _timelineCard(SalaryAppraisalDetail details) {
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
              ? 'Indefinite'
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

  Widget? _buildFab(SalaryAppraisalDetail? details) {
    if (details == null || provider.detailsStatus != DataUiStatus.loaded) {
      return null;
    }
    final actions = fabActions;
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
