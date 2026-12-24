import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';

import '../../theme/app_status_colors.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../models/offboarding/offboarding_common_models.dart';
import '../../models/offboarding/termination_models.dart';
import '../../models/permission_models.dart';
import '../../providers/offboardingProviders/employee_termination_details_provider.dart';
import '../../providers/offboardingProviders/employee_terminations_provider.dart';
import '../../repositories/offboardingRepositories/employee_termination_repository.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../utils/exit_date_utils.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/info_card.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/details_app_bar_actions.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/layout/master_detail_layout.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../../widgets/sections/signatory_details_section.dart';
import 'modals/termination_form_modal.dart';
import 'utils/offboarding_widgets.dart';

/// Details page for one termination, as HR sees it.
///
/// Update, cancel and submit are only available here (each gated on its
/// permission *and* the response's `can_*` flag — a termination can be cancelled
/// while it is a draft or pending). The Signatories icon appears in the app bar
/// once the termination has been submitted and the backend returns approval
/// layers; an approver may decide per layer when the backend says the signed-in
/// employee can. The per-record audit history is a FAB action.
///
/// The details answer carries no company, so the list hands it over ([companyId])
/// for the edit form's notice-period policies. After any change the list is
/// re-synced, since the two providers share no state.
class EmployeeTerminationDetailsScreen extends StatefulWidget {
  final int terminationId;
  final int? companyId;

  const EmployeeTerminationDetailsScreen({
    super.key,
    required this.terminationId,
    this.companyId,
  });

  @override
  State<EmployeeTerminationDetailsScreen> createState() =>
      _EmployeeTerminationDetailsScreenState();
}

class _EmployeeTerminationDetailsScreenState
    extends State<EmployeeTerminationDetailsScreen> {
  EmployeeTerminationDetailsProvider get _provider =>
      context.read<EmployeeTerminationDetailsProvider>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      _provider.resetState();
      await _refresh();
    });
  }

  Future<void> _refresh() async {
    final provider = _provider;
    await provider.checkPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.fetchDetails(widget.terminationId, force: true);
  }

  Future<void> _refreshList() =>
      context.read<EmployeeTerminationsProvider>().refreshAfterChange();

  void _goBack() => closeDetails(context);

  /// Beside a list the pane's own close button leads the app bar.
  bool get _inPane => DetailsPaneScope.maybeOf(context) != null;

  Future<void> _openEditModal(TerminationDetailModel details) async {
    final provider = _provider;
    final repository = context.read<EmployeeTerminationRepository>();
    final choices = await provider.loadChoices();
    if (choices == null || !mounted) return;
    final result = await showAppSheet<TerminationFormData>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => TerminationFormModal(
        policySource: repository,
        choices: choices,
        companyId: widget.companyId,
        initial: details,
      ),
    );
    if (result == null || !mounted) return;
    final success = await provider.updateTermination(
      widget.terminationId,
      result,
    );
    if (!mounted || !success) return;
    await _refreshList();
  }

  Future<void> _confirmSubmit() async {
    final confirmed = await confirmOffboardingAction(
      context,
      icon: Icons.send_rounded,
      color: AppStatusColors.hue(AccentHue.teal),
      title: 'Submit Termination',
      message:
          'Submit this termination for approval? It cannot be edited afterwards.',
      confirmLabel: 'Submit',
    );
    if (!confirmed || !mounted) return;
    final success = await _provider.submitTermination(widget.terminationId);
    if (!mounted || !success) return;
    await _refreshList();
  }

  Future<void> _confirmCancel(TerminationDetailModel details) async {
    final confirmed = await confirmOffboardingAction(
      context,
      icon: Icons.cancel_outlined,
      color: AppTheme.dangerColor,
      title: 'Cancel Termination',
      message: 'Are you sure you want to cancel this termination?',
      confirmLabel: 'Cancel Termination',
      content: Text(
        '${details.employee.displayName} — ${details.typeLabel}',
        style: Theme.of(
          context,
        ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
      ),
    );
    if (!confirmed || !mounted) return;
    final success = await _provider.cancelTermination(widget.terminationId);
    if (!mounted || !success) return;
    await _refreshList();
  }

  void _openHistory() {
    showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => Consumer<EmployeeTerminationDetailsProvider>(
        builder: (context, current, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () =>
              current.fetchHistoryById(widget.terminationId, force: true),
          title: 'Termination History',
          moduleHeaderWidget: Text(
            current.details?.employee.displayName ?? 'Termination',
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

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<EmployeeTerminationDetailsProvider>();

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

    return Scaffold(
      body: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) => [
          CustomSliverAppBar(
            floating: true,
            pinned: true,
            leading: _inPane
                ? null
                : IconButton(
                    tooltip: 'Back',
                    onPressed: _goBack,
                    icon: const Icon(Icons.arrow_back_ios_new_rounded),
                  ),
            title: details == null
                ? 'Termination Details'
                : 'Termination #${details.id}',
            subtitle: details == null
                ? null
                : '${details.employee.displayName}\n'
                      'Initiated: ${formatOffboardingDate(details.initiationDate)}',
            actions: buildDetailsAppBarActions(
              signatories: hasSignatories && signatories != null
                  ? DetailsBarAction(
                      label: 'Signatories',
                      icon: Icons.groups_rounded,
                      onPressed: () => showSignatoryModal(
                        context,
                        SignatoryDetailsSection.hrm(
                          details: signatories,
                          title: 'Termination Signatories',
                          history: details?.signatoryHistory,
                          // A decision can approve or reject the termination,
                          // which the list shows. Refetches the details only:
                          // re-running the permission check would flip the page
                          // to its spinner.
                          refreshData: () async {
                            await provider.fetchDetails(
                              widget.terminationId,
                              force: true,
                              quiet: true,
                            );
                            if (mounted) await _refreshList();
                          },
                        ),
                      ),
                    )
                  : null,
            ),
          ),
        ],
        body: SafeArea(
          top: false,
          child: Scaffold(
            resizeToAvoidBottomInset: false,
            floatingActionButton: _buildFab(provider, details),
            body: RefreshIndicator(
              onRefresh: () =>
                  provider.fetchDetails(widget.terminationId, force: true),
              child: CustomScrollView(
                slivers: [
                  if (provider.detailsStatus == DataUiStatus.initial ||
                      provider.detailsStatus == DataUiStatus.loading)
                    const SliverFillRemaining(
                      child: GenericSkeletonLoader(
                        itemCount: 3,
                        itemHeight: 170,
                      ),
                    )
                  else if (provider.detailsStatus == DataUiStatus.error)
                    OffboardingMessageSliver(
                      message:
                          provider.detailsError ??
                          'Failed to load termination details',
                    )
                  else if (details == null)
                    const OffboardingMessageSliver(
                      message: 'No details available',
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
                      sliver: SliverList.list(
                        children: [
                          _terminationCard(context, details),
                          const SizedBox(height: 12),
                          offboardingEmployeeCard(details.employee),
                          const SizedBox(height: 12),
                          _financialCard(context, details),
                          const SizedBox(height: 12),
                          offboardingTextCard(
                            context,
                            icon: Icons.notes_rounded,
                            color: AppStatusColors.hue(AccentHue.teal),
                            title: 'Reason Details',
                            text: details.reasonDetails,
                            emptyText: 'No detailed statement provided.',
                          ),
                          const SizedBox(height: 12),
                          offboardingTextCard(
                            context,
                            icon: Icons.chat_bubble_outline_rounded,
                            color: AppStatusColors.hue(AccentHue.indigo),
                            title: 'Employee Comments',
                            text: details.employeeComments,
                            emptyText: 'No employee remarks provided.',
                          ),
                          const SizedBox(height: 12),
                          _documentsCard(context, details),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _terminationCard(
    BuildContext context,
    TerminationDetailModel details,
  ) {
    final color = context.statusColors.readableGraphic(
      offboardingStatusColor(details.status),
    );
    final textTheme = Theme.of(context).textTheme;
    final agreedDays = details.actualNoticePeriodDays;
    return InfoCardDetailed(
      icon: Icons.person_off_outlined,
      color: color,
      title: 'Termination',
      subtitle: details.typeLabel.isEmpty ? null : details.typeLabel,
      rows: [
        InfoRow(
          icon: Icons.flag_outlined,
          iconColor: color,
          label: 'Status',
          valueWidget: SolidColorChip(
            label: details.statusDisplay.isNotEmpty
                ? details.statusDisplay
                : offboardingStatusLabel(details.status),
            color: color,
            fontSize: textTheme.labelLarge?.fontSize,
          ),
        ),
        InfoRow(
          icon: Icons.category_outlined,
          label: 'Termination Type',
          value: offboardingOrDash(details.typeLabel),
        ),
        InfoRow(
          icon: Icons.help_outline_rounded,
          label: 'Termination Reason',
          value: offboardingOrDash(details.reasonLabel),
        ),
        InfoRow(
          icon: Icons.assignment_ind_outlined,
          label: 'Initiated By',
          value: offboardingOrDash(details.initiatedByLabel),
        ),
        InfoRow(
          icon: Icons.account_circle_outlined,
          label: 'Initiated By User',
          value: offboardingOrDash(details.initiatedByUser),
        ),
        InfoRow(
          icon: Icons.calendar_today_outlined,
          label: 'Initiation Date',
          value: formatOffboardingDate(details.initiationDate),
        ),
        InfoRow(
          icon: Icons.policy_outlined,
          label: 'Notice Period Policy',
          value: offboardingOrDash(details.noticePeriodTypeDisplay),
        ),
        InfoRow(
          icon: Icons.hourglass_bottom_rounded,
          label: 'Standard Notice Period',
          value: formatOffboardingDays(details.standardNoticePeriodDays),
        ),
        InfoRow(
          icon: Icons.timelapse_rounded,
          label: 'Actual Notice Period',
          value: agreedDays == null
              ? '—'
              : agreedDays == 0
              ? '0 Days (immediate)'
              : formatOffboardingDays(agreedDays),
        ),
        InfoRow(
          icon: Icons.event_available_outlined,
          label: 'Notice Start Date',
          value: formatOffboardingDate(details.noticePeriodStartDate),
        ),
        InfoRow(
          icon: Icons.event_busy_outlined,
          label: 'Last Working Day',
          value: details.lastWorkingDay == null
              ? 'To be determined'
              : formatOffboardingDate(details.lastWorkingDay),
        ),
        // The employee becomes Terminated the day after the last working day.
        InfoRow(
          icon: Icons.event_repeat_outlined,
          label: 'Becomes Terminated On',
          value: details.lastWorkingDay == null
              ? 'To be determined'
              : formatOffboardingDate(
                  exitDateForLastWorkingDay(details.lastWorkingDay!),
                ),
        ),
        InfoRow(
          icon: Icons.event_note_rounded,
          label: 'Effective Date',
          value: details.effectiveDate == null
              ? 'To be determined'
              : formatOffboardingDate(details.effectiveDate),
        ),
      ],
    );
  }

  Widget _financialCard(BuildContext context, TerminationDetailModel details) {
    final textTheme = Theme.of(context).textTheme;
    final payment = details.paymentInLieuAmount;
    final settlement = details.settlementAmount;
    final agreed = details.employeeAgreement;
    return InfoCardDetailed(
      icon: Icons.account_balance_wallet_outlined,
      color: context.statusColors.readableGraphic(
        AppStatusColors.hue(AccentHue.deepPurple),
      ),
      title: 'Financial & Agreement',
      rows: [
        InfoRow(
          icon: Icons.payments_outlined,
          label: 'Payment In Lieu',
          value: payment == null ? '—' : formatOffboardingAmount(payment),
        ),
        InfoRow(
          icon: Icons.handshake_outlined,
          label: 'Settlement Amount',
          value: settlement == null ? '—' : formatOffboardingAmount(settlement),
        ),
        InfoRow(
          icon: Icons.verified_outlined,
          label: 'Mutual Agreement',
          valueWidget: GenericChip(
            label: agreed ? 'Acknowledged' : 'Pending Acknowledgment',
            color: agreed
                ? AppStatusColors.base(StatusTone.success)
                : AppStatusColors.base(StatusTone.neutral),
            labelStyle: textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.bold,
              color: context.statusColors.text(
                agreed ? StatusTone.success : StatusTone.neutral,
              ),
            ),
          ),
        ),
        InfoRow(
          icon: Icons.event_available_outlined,
          label: 'Agreement Date',
          value: formatOffboardingDateTime(details.employeeAgreementDate),
        ),
      ],
    );
  }

  Widget _documentsCard(BuildContext context, TerminationDetailModel details) {
    final textTheme = Theme.of(context).textTheme;
    Widget section(String label, String? url, String? fileName) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: [
          Text(label, style: textTheme.labelLarge),
          if (url == null)
            Text(
              'No document attached.',
              style: textTheme.labelLarge?.copyWith(
                fontStyle: FontStyle.italic,
              ),
            )
          else
            OffboardingRemoteDocumentTile(
              url: url,
              fileName: fileName ?? label,
            ),
        ],
      );
    }

    return InfoCardDetailed(
      icon: Icons.attach_file_rounded,
      color: context.statusColors.readableGraphic(
        AppStatusColors.hue(AccentHue.deepOrange),
      ),
      title: 'Documents',
      rows: [
        SizedBox(
          width: double.infinity,
          child: section(
            'Termination Letter',
            details.letterUrl,
            details.letterFileName,
          ),
        ),
        SizedBox(
          width: double.infinity,
          child: section(
            'Supporting Documents',
            details.supportingDocumentUrl,
            details.supportingDocumentFileName,
          ),
        ),
      ],
    );
  }

  Widget? _buildFab(
    EmployeeTerminationDetailsProvider provider,
    TerminationDetailModel? details,
  ) {
    if (details == null || provider.detailsStatus != DataUiStatus.loaded) {
      return null;
    }
    final actions = <ActionButton>[
      if (provider.hasAuditViewPermission)
        ActionButton(
          onPressed: _openHistory,
          icon: Icons.history_rounded,
          color: AppTheme.secondaryColor,
          tooltip: 'View Audit History',
        ),
      if (provider.hasCancelPermission && details.canCancel)
        ActionButton(
          onPressed: () => _confirmCancel(details),
          icon: Icons.cancel_outlined,
          color: AppTheme.dangerColor,
          tooltip: 'Cancel Termination',
        ),
      if (provider.hasSubmitPermission && details.canSubmit)
        ActionButton(
          onPressed: _confirmSubmit,
          icon: Icons.send_rounded,
          color: context.statusColors.solidBackground(
            AppStatusColors.hue(AccentHue.teal),
          ),
          tooltip: 'Submit for Approval',
        ),
      if (provider.hasUpdatePermission && details.canEdit)
        ActionButton(
          onPressed: () => _openEditModal(details),
          icon: Icons.edit_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Edit Termination',
        ),
    ];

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

  AppBar _backBar() {
    return AppBar(
      leading: _inPane
          ? CloseButton(onPressed: _goBack)
          : IconButton(
              tooltip: 'Back',
              onPressed: _goBack,
              icon: const Icon(Icons.arrow_back_ios_new_rounded),
            ),
    );
  }
}
