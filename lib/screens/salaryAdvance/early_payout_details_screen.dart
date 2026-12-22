import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../models/permission_models.dart';
import '../../models/salaryAdvance/my_early_payout_models.dart';
import '../../providers/salaryAdvanceProviders/early_payout_details_provider_base.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/info_card.dart';
import '../../widgets/dialogs/confirmation_dialogs.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/details_app_bar_actions.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../../widgets/sections/payroll_breakdown_view.dart';
import '../../widgets/sections/signatory_details_section.dart';
import 'modals/early_payout_form_modal.dart';
import 'utils/my_early_payout_widgets.dart';
import 'utils/salary_advance_utils.dart';

/// Asks before submitting the request for approval. True when confirmed.
Future<bool> confirmEarlyPayoutSubmit(BuildContext context) async {
  final confirmed = await showAppDialog<bool>(
    context: context,
    builder: (dialogContext) => ActionConfirmationDialog(
      icon: Icons.send_rounded,
      primaryColor: Colors.teal,
      title: 'Submit Early Payout Request',
      subtitle:
          'Submit this early payout request for approval? You will not be able to edit it afterwards.',
      isIrreversible: true,
      confirmLabel: 'Submit',
      confirmIcon: Icons.send_rounded,
      onConfirm: () => Navigator.pop(dialogContext, true),
    ),
  );
  return confirmed == true;
}

/// Asks before deleting the request. True when confirmed.
Future<bool> confirmEarlyPayoutDelete(
  BuildContext context,
  MyEarlyPayoutDetailModel details,
) async {
  final confirmed = await showAppDialog<bool>(
    context: context,
    builder: (dialogContext) => DeleteDialog(
      title: 'Delete Early Payout Request',
      subtitle: 'Are you sure you want to delete this early payout request?',
      content: Text(
        'Request #${details.id} — ${formatPayrollAmount(details.amount)}',
        style: Theme.of(
          dialogContext,
        ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
      ),
      isIrreversible: true,
      onDelete: () => Navigator.pop(dialogContext, true),
    ),
  );
  return confirmed == true;
}

/// Asks before marking the request as paid. True when confirmed.
Future<bool> confirmEarlyPayoutMarkAsPaid(BuildContext context) async {
  final confirmed = await showAppDialog<bool>(
    context: context,
    builder: (dialogContext) => ActionConfirmationDialog(
      icon: Icons.price_check_rounded,
      primaryColor: Colors.green,
      title: 'Mark as Paid',
      subtitle: 'Mark this early payout as paid?',
      isIrreversible: true,
      confirmLabel: 'Mark as Paid',
      confirmIcon: Icons.price_check_rounded,
      onConfirm: () => Navigator.pop(dialogContext, true),
    ),
  );
  return confirmed == true;
}

/// Details page for one early payout request, shared by My Early Payouts and
/// Employee Early Payouts.
///
/// Update, submit and delete are only available here (each gated on its
/// permission *and* the response's `can_*` flag), as is the application PDF
/// (`export` + `can_export`). The Signatories tab appears once the request has
/// been submitted and the backend returns approval layers. Approve / reject /
/// override are offered per approver when the backend says the signed-in
/// employee may take them - which it never does on the requester's own page.
///
/// Each feature supplies its own [provider] and [refreshList] (the list
/// provider's `refreshAfterChange`, which has to be handed in because the two
/// providers share no state), and may add [extraFabActions] (audit history) and
/// [extraAppBarActions] (Mark as Paid). The host rebuilds this when its provider
/// notifies (it watches the provider).
class EarlyPayoutDetailsScreen extends StatefulWidget {
  final EarlyPayoutDetailsProviderBase provider;
  final int requestId;
  final Future<void> Function() refreshList;

  /// Whether the edit form says whose request it is (the employee-facing
  /// feature).
  final bool showEmployeeInForm;
  final List<ActionButton> extraFabActions;
  final List<DetailsBarAction> extraAppBarActions;

  /// Opens the emergency record that closed the request (HR only: the
  /// employee-facing feature leaves it null, so the notice only names it).
  final void Function(int recordId)? onOpenEmergencyRecord;

  const EarlyPayoutDetailsScreen({
    super.key,
    required this.provider,
    required this.requestId,
    required this.refreshList,
    this.showEmployeeInForm = false,
    this.extraFabActions = const [],
    this.extraAppBarActions = const [],
    this.onOpenEmergencyRecord,
  });

  @override
  State<EarlyPayoutDetailsScreen> createState() =>
      _EarlyPayoutDetailsScreenState();
}

class _EarlyPayoutDetailsScreenState extends State<EarlyPayoutDetailsScreen> {
  EarlyPayoutDetailsProviderBase get _provider => widget.provider;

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
    await _provider.checkPermissions(context: context, forceRefresh: true);
    if (!mounted || !_provider.hasViewPermission) return;
    await _provider.fetchDetails(widget.requestId, force: true);
  }

  void _goBack() => AppRoutes.navigatorKey.currentState?.pop();

  Future<void> _openEditModal(MyEarlyPayoutDetailModel details) async {
    final result = await showAppSheet<EarlyPayoutFormResult>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => EarlyPayoutFormModal.edit(
        initialDetails: details,
        showEmployee: widget.showEmployeeInForm,
      ),
    );
    if (result == null || !mounted) return;
    final success = await _provider.updateRequest(
      widget.requestId,
      reason: result.reason,
      remarks: result.remarks,
    );
    if (!mounted || !success) return;
    await widget.refreshList();
  }

  Future<void> _confirmSubmit() async {
    if (!await confirmEarlyPayoutSubmit(context) || !mounted) return;
    final success = await _provider.submitRequest(widget.requestId);
    if (!mounted || !success) return;
    await widget.refreshList();
  }

  Future<void> _confirmDelete(MyEarlyPayoutDetailModel details) async {
    if (!await confirmEarlyPayoutDelete(context, details) || !mounted) return;
    // Read up front: leaving the page disposes this State.
    final refreshList = widget.refreshList;
    final success = await _provider.deleteRequest(widget.requestId);
    if (!mounted || !success) return;
    _goBack();
    await refreshList();
  }

  @override
  Widget build(BuildContext context) {
    final provider = _provider;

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
    final canDownload =
        details != null && provider.hasExportPermission && details.canExport;

    return Scaffold(
      body: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) => [
          CustomSliverAppBar(
            floating: true,
            pinned: true,
            leading: IconButton(
              tooltip: 'Back',
              onPressed: _goBack,
              icon: const Icon(Icons.arrow_back_ios_new_rounded),
            ),
            title: details == null
                ? 'Early Payout Details'
                : 'Early Payout #${details.id}',
            subtitle: details == null
                ? null
                : 'Requested: ${formatEarlyPayoutDateTime(details.createdAt)}',
            actions: buildDetailsAppBarActions(
              signatories: hasSignatories && signatories != null
                  ? DetailsBarAction(
                      label: 'Signatories',
                      icon: Icons.groups_rounded,
                      onPressed: () => _openSignatories(signatories),
                    )
                  : null,
              actions: [
                ...widget.extraAppBarActions,
                if (canDownload)
                  DetailsBarAction(
                    label: 'Download Application PDF',
                    icon: Icons.picture_as_pdf_rounded,
                    loading: provider.downloadStatus == DataUiStatus.loading,
                    onPressed: () =>
                        provider.downloadApplicationPdf(widget.requestId),
                  ),
              ],
            ),
          ),
        ],
        body: _EarlyPayoutDetailsTab(
          provider: provider,
          requestId: widget.requestId,
          onEdit: _openEditModal,
          onSubmit: _confirmSubmit,
          onDelete: _confirmDelete,
          extraFabActions: widget.extraFabActions,
          onOpenEmergencyRecord: widget.onOpenEmergencyRecord,
        ),
      ),
    );
  }

  void _openSignatories(HrmSignatoryDetails signatories) {
    final provider = _provider;
    showSignatoryModal(
      context,
      SignatoryDetailsSection.hrm(
        details: signatories,
        title: 'Early Payout Signatories',
        history: provider.details?.signatoryHistory,
        // A decision can approve or reject the request, which the list shows.
        // Refetches the details only: re-running the permission check would
        // flip the page to its spinner.
        refreshData: () async {
          await provider.fetchDetails(widget.requestId, force: true);
          if (mounted) await widget.refreshList();
        },
      ),
    );
  }

  AppBar _backBar() {
    return AppBar(
      leading: IconButton(
        tooltip: 'Back',
        icon: const Icon(Icons.arrow_back_ios_new_rounded),
        onPressed: _goBack,
      ),
    );
  }
}

class _EarlyPayoutDetailsTab extends StatelessWidget {
  final EarlyPayoutDetailsProviderBase provider;
  final int requestId;
  final Future<void> Function(MyEarlyPayoutDetailModel details) onEdit;
  final Future<void> Function() onSubmit;
  final Future<void> Function(MyEarlyPayoutDetailModel details) onDelete;
  final List<ActionButton> extraFabActions;
  final void Function(int recordId)? onOpenEmergencyRecord;

  const _EarlyPayoutDetailsTab({
    required this.provider,
    required this.requestId,
    required this.onEdit,
    required this.onSubmit,
    required this.onDelete,
    required this.extraFabActions,
    this.onOpenEmergencyRecord,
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
          onRefresh: () => provider.fetchDetails(requestId, force: true),
          child: CustomScrollView(
            slivers: [
              if (provider.detailsStatus == DataUiStatus.initial ||
                  provider.detailsStatus == DataUiStatus.loading)
                const SliverFillRemaining(
                  child: GenericSkeletonLoader(itemCount: 3, itemHeight: 170),
                )
              else if (provider.detailsStatus == DataUiStatus.error)
                EarlyPayoutMessageSliver(
                  message:
                      provider.detailsError ??
                      'Failed to load early payout details',
                )
              else if (details == null)
                const EarlyPayoutMessageSliver(message: 'No details available')
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
                  sliver: SliverList.list(
                    children: [
                      if (details.autoClosedFrom != null) ...[
                        EarlyPayoutAutoClosedNotice(
                          details: details,
                          onOpenEmergencyRecord: onOpenEmergencyRecord,
                        ),
                        const SizedBox(height: 8),
                      ],
                      _requestCard(details),
                      const SizedBox(height: 12),
                      _employeeCard(details),
                      const SizedBox(height: 12),
                      _textCard(
                        context,
                        icon: Icons.help_outline_rounded,
                        color: Colors.deepOrange,
                        title: 'Reason for Early Payout',
                        text: details.reason,
                        emptyText: 'No reason provided.',
                      ),
                      const SizedBox(height: 12),
                      _textCard(
                        context,
                        icon: Icons.notes_rounded,
                        color: Colors.teal,
                        title: 'Remarks',
                        text: details.remarks,
                        emptyText: 'No remarks provided.',
                      ),
                      const SizedBox(height: 12),
                      PayrollBreakdownView(
                        breakdown: details.breakdown,
                        payrollRunName: details.payrollRunName,
                        payPeriodName: details.payPeriodName,
                        requestedAmount: details.amount,
                      ),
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

  Widget _requestCard(MyEarlyPayoutDetailModel details) {
    final color = salaryAdvanceStatusColor(details.status);
    return InfoCardDetailed(
      icon: Icons.payments_outlined,
      color: color,
      title: 'Early Payout Request',
      subtitle: 'Request #${details.id}',
      rows: [
        InfoRow(
          icon: Icons.flag_outlined,
          iconColor: color,
          label: 'Status',
          valueWidget: Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SolidColorChip(
                label: earlyPayoutStatusLabel(details.status),
                color: color,
              ),
              if (details.autoClosedFrom != null)
                Text(earlyPayoutClosedVia(details.closedByEmergencyRecord)),
            ],
          ),
        ),
        InfoRow(
          icon: Icons.payments_outlined,
          label: 'Requested Amount',
          value: formatPayrollAmount(details.amount),
        ),
        InfoRow(
          icon: Icons.event_repeat_rounded,
          label: 'Payroll Run',
          value: details.payrollRunName.isEmpty
              ? 'Run #${details.payrollRunId}'
              : details.payrollRunName,
        ),
        InfoRow(
          icon: Icons.calendar_month_outlined,
          label: 'Pay Period',
          value: _orDash(details.payPeriodName),
        ),
        if (details.payrollRunStatus.isNotEmpty)
          InfoRow(
            icon: Icons.fact_check_outlined,
            label: 'Payroll Run Status',
            valueWidget: GenericChip(
              label: earlyPayoutStatusLabel(details.payrollRunStatus),
              color: salaryAdvanceStatusColor(details.payrollRunStatus),
            ),
          ),
        InfoRow(
          icon: Icons.verified_outlined,
          label: 'Approved By',
          value: details.approvedByName == null
              ? '—'
              : '${details.approvedByName}'
                    '${details.approvedAt == null ? '' : ' • ${formatEarlyPayoutDateTime(details.approvedAt)}'}',
        ),
      ],
    );
  }

  Widget _employeeCard(MyEarlyPayoutDetailModel details) {
    final employee = details.employee;
    return InfoCardDetailed(
      icon: Icons.person_outline_rounded,
      color: AppTheme.secondaryColor,
      title: 'Employee',
      subtitle: employee.fullName.isEmpty ? null : employee.fullName,
      rows: [
        InfoRow(
          icon: Icons.badge_outlined,
          label: 'Employee ID',
          value: _orDash(employee.employeeId),
        ),
        InfoRow(
          icon: Icons.business_rounded,
          label: 'Company',
          value: _orDash(employee.companyName),
        ),
        InfoRow(
          icon: Icons.apartment_rounded,
          label: 'Department',
          value: _orDash(employee.department),
        ),
        InfoRow(
          icon: Icons.work_outline_rounded,
          label: 'Designation',
          value: _orDash(employee.designation),
        ),
      ],
    );
  }

  Widget _textCard(
    BuildContext context, {
    required IconData icon,
    required Color color,
    required String title,
    required String? text,
    required String emptyText,
  }) {
    final textTheme = Theme.of(context).textTheme;
    final hasText = text != null && text.isNotEmpty;
    return InfoCardDetailed(
      icon: icon,
      color: color,
      title: title,
      rows: [
        SizedBox(
          width: double.infinity,
          child: Text(
            hasText ? text : emptyText,
            style: hasText
                ? textTheme.bodySmall
                : textTheme.labelLarge?.copyWith(fontStyle: FontStyle.italic),
          ),
        ),
      ],
    );
  }

  Widget _auditCard(MyEarlyPayoutDetailModel details) {
    String actor(MyEarlyPayoutActorModel? who) =>
        who == null || who.fullName.isEmpty
        ? '—'
        : '${who.fullName}${who.employeeId.isEmpty ? '' : ' (${who.employeeId})'}';
    return InfoCardDetailed(
      icon: Icons.history_toggle_off_rounded,
      color: Colors.blueGrey,
      title: 'Audit',
      rows: [
        InfoRow(
          icon: Icons.person_add_alt_1_outlined,
          label: 'Created By',
          value: actor(details.createdBy),
        ),
        InfoRow(
          icon: Icons.add_circle_outline_rounded,
          label: 'Created',
          value: formatEarlyPayoutDateTime(details.createdAt),
        ),
        InfoRow(
          icon: Icons.manage_accounts_outlined,
          label: 'Updated By',
          value: actor(details.updatedBy),
        ),
        InfoRow(
          icon: Icons.update_rounded,
          label: 'Last Updated',
          value: formatEarlyPayoutDateTime(details.updatedAt),
        ),
      ],
    );
  }

  Widget? _buildFab(MyEarlyPayoutDetailModel? details) {
    if (details == null || provider.detailsStatus != DataUiStatus.loaded) {
      return null;
    }
    final actions = <ActionButton>[
      ...extraFabActions,
      if (provider.hasDeletePermission && details.canDelete)
        ActionButton(
          onPressed: () => onDelete(details),
          icon: Icons.delete_rounded,
          color: AppTheme.dangerColor,
          tooltip: 'Delete Request',
        ),
      if (provider.hasSubmitPermission && details.canSubmit)
        ActionButton(
          onPressed: onSubmit,
          icon: Icons.send_rounded,
          color: Colors.teal,
          tooltip: 'Submit for Approval',
        ),
      if (provider.hasUpdatePermission && details.canEdit)
        ActionButton(
          onPressed: () => onEdit(details),
          icon: Icons.edit_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Edit Request',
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
}

String _orDash(String value) => value.isEmpty ? '—' : value;
