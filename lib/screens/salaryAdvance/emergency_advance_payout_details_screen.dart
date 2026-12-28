import 'package:nexora/theme/readable_accent.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../models/payroll/payroll_disbursement_models.dart'
    show PayrollDisbursementRecord;
import '../../modals/audit_history_by_id_modal.dart';
import '../../models/permission_models.dart';
import '../../models/salaryAdvance/emergency_advance_payout_models.dart';
import '../../providers/salaryAdvanceProviders/emergency_advance_payout_details_provider.dart';
import '../../providers/salaryAdvanceProviders/emergency_advance_payouts_provider.dart';
import '../../routes/app_routes.dart';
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
import '../../widgets/sections/payroll_breakdown_view.dart'
    show formatPayrollAmount;
import 'modals/emergency_advance_payout_form_modal.dart';
import 'modals/salary_advance_disburse_modal.dart';
import 'utils/emergency_advance_payout_widgets.dart';
import 'utils/my_early_payout_widgets.dart'
    show EarlyPayoutMessageSliver, formatEarlyPayoutDateTime;
import 'utils/salary_advance_payment_section.dart'
    show SalaryAdvancePaymentMethod;
import 'utils/salary_advance_utils.dart' show SalaryAdvanceDetailsArgs;
import '../payroll/modals/payroll_single_pay_modal.dart';

/// Details page for one Emergency Advance / Early Payout request — and the place
/// it gets resolved.
///
/// A single scrolling page: the **Resolution** card (the path the request is on,
/// and the one next step the server names, with the button that takes it), then
/// the request, the employee's payroll for the period, the reason and remarks,
/// the activity trail and the record's own details.
///
/// The next step opens the real flows — pay from the approved payroll, or raise
/// a salary advance and then submit and disburse it (the same sheets Salary
/// Advance Management uses) — so a request is never paid by anything but payroll
/// or an advance. A user without the permissions for a step still sees it, and is
/// told who has to take it.
///
/// Edit and delete are FAB actions, each needing its permission **and** the
/// response's `can_edit` / `can_delete` (true only while the request is
/// unresolved with no advance in progress); the record's audit history
/// (`audit-view`) sits beside them. The model-wide history belongs to the list
/// screen only.
///
/// Route argument that also asks for a step's sheet on arrival; the route
/// takes a bare record id too.
class EmergencyAdvancePayoutDetailsArgs {
  final int recordId;
  final String? openStep;

  const EmergencyAdvancePayoutDetailsArgs({
    required this.recordId,
    this.openStep,
  });
}

/// [openStep] (from the list's next-step chip, one of
/// [EmergencyAdvanceNextAction.shortcuts]) opens that step's sheet once the
/// record has loaded — if it is still the record's next step and the user may
/// take it; a step that has moved on only toasts.
class EmergencyAdvancePayoutDetailsScreen extends StatefulWidget {
  final int recordId;
  final String? openStep;

  const EmergencyAdvancePayoutDetailsScreen({
    super.key,
    required this.recordId,
    this.openStep,
  });

  @override
  State<EmergencyAdvancePayoutDetailsScreen> createState() =>
      _EmergencyAdvancePayoutDetailsScreenState();
}

class _EmergencyAdvancePayoutDetailsScreenState
    extends State<EmergencyAdvancePayoutDetailsScreen> {
  EmergencyAdvancePayoutDetailsProvider get _provider =>
      context.read<EmergencyAdvancePayoutDetailsProvider>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      _provider.resetState();
      await _refresh();
      if (mounted) _openRequestedStep();
    });
  }

  /// Opens [EmergencyAdvancePayoutDetailsScreen.openStep]'s sheet, once.
  void _openRequestedStep() {
    final wanted = widget.openStep;
    final details = _provider.details;
    if (wanted == null ||
        details == null ||
        !EmergencyAdvanceNextAction.shortcuts.contains(wanted)) {
      return;
    }
    if (details.resolution.nextAction.key != wanted) {
      CustomToast.showToast(
        '"${emergencyAdvanceNextActionLabel(wanted)}" is no longer the next '
        'step for this request.',
        type: ToastType.info,
      );
      return;
    }
    // Without the permissions the page already says who has to take it.
    if (_provider.canTake(wanted)) _takeStep(wanted, details);
  }

  Future<void> _refresh() async {
    final provider = _provider;
    await provider.checkPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.fetchDetails(widget.recordId, force: true);
  }

  void _goBack() => AppRoutes.navigatorKey.currentState?.pop();

  /// The list and this page share no state, so the list is re-synced after
  /// anything that changes the record's status or removes it.
  Future<void> _syncList(EmergencyAdvancePayoutsProvider list) =>
      list.refreshAfterChange();

  Future<void> _openEditModal(EmergencyAdvancePayoutDetail details) async {
    final listProvider = context.read<EmergencyAdvancePayoutsProvider>();
    final result = await showAppSheet<EmergencyAdvanceEditResult>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => EmergencyAdvancePayoutEditModal(details: details),
    );
    if (result == null || !mounted) return;
    // Only what changed is sent: a sent amount is re-checked against what the
    // record's flow can pay today, which would refuse an edit to the reason
    // alone if the limit has fallen since. A moved record always takes its
    // amount along, which the server would otherwise choose itself.
    final periodChanged = result.payPeriodId != null;
    final amountChanged = (result.amount - details.amount).abs() >= 0.005;
    final reasonChanged = result.reason != details.reason;
    final remarksChanged = result.remarks != details.remarks;
    if (!periodChanged &&
        !amountChanged &&
        !reasonChanged &&
        !remarksChanged) {
      CustomToast.showToast('Nothing was changed', type: ToastType.warning);
      return;
    }
    final success = await _provider.updateRecord(
      widget.recordId,
      payPeriodId: result.payPeriodId,
      amount: periodChanged || amountChanged ? result.amount : null,
      reason: reasonChanged ? result.reason : null,
      remarks: remarksChanged ? result.remarks : null,
      acknowledgeOverCap:
          (periodChanged || amountChanged) && result.acknowledgeOverCap,
    );
    if (!success) return;
    await _syncList(listProvider);
  }

  Future<void> _confirmDelete(EmergencyAdvancePayoutDetail details) async {
    final confirmed = await showAppDialog<bool>(
      context: context,
      builder: (dialogContext) => DeleteDialog(
        title: 'Delete Emergency Request',
        subtitle: 'Are you sure you want to delete this request?',
        content: Text(
          '${details.employeeName} — ${formatPayrollAmount(details.amount)} '
          '(${details.payPeriodName})',
          style: Theme.of(
            dialogContext,
          ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        isIrreversible: true,
        onDelete: () => Navigator.pop(dialogContext, true),
      ),
    );
    if (confirmed != true || !mounted) return;
    // Read up front: leaving the page disposes this State.
    final listProvider = context.read<EmergencyAdvancePayoutsProvider>();
    final success = await _provider.deleteRecord(widget.recordId);
    if (!success) return;
    _goBack();
    await _syncList(listProvider);
  }

  void _openHistory(EmergencyAdvancePayoutDetail details) {
    showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => Consumer<EmergencyAdvancePayoutDetailsProvider>(
        builder: (context, current, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () =>
              current.fetchHistoryById(widget.recordId, force: true),
          title: 'Emergency Request History',
          moduleHeaderWidget: Text(
            current.historyById?.moduleData?.employeeName ??
                details.employeeName,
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

  void _openAdvance(int advanceId, {int? companyId}) {
    AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.salaryAdvanceManagementDetails,
      arguments: SalaryAdvanceDetailsArgs(
        advanceId: advanceId,
        companyId: companyId,
      ),
    );
  }

  /// HR's page for an early payout request (it gates its own permission).
  void _openEarlyPayout(int requestId) {
    AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.employeeEarlyPayoutDetails,
      arguments: requestId,
    );
  }

  // ── Resolving steps ──────────────────────────────────────────────────────

  Future<void> _payFromPayroll(EmergencyAdvancePayoutDetail details) async {
    final payroll = details.resolution.payroll;
    final provider = _provider;
    final listProvider = context.read<EmergencyAdvancePayoutsProvider>();
    final paid = await showAppSheet<bool>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => PayrollSinglePayModal(
        title: 'Pay From Payroll',
        companyId: details.companyId,
        record: PayrollDisbursementRecord(
          id: payroll.payrollRecordId ?? 0,
          employeeId: details.employeeId,
          employeeFullName: details.employeeName,
          netSalary: payroll.netSalary ?? 0,
          amountPaid: payroll.amountPaid ?? 0,
          // What the server will pay: the record, up to what is still owed.
          outstanding: details.resolution.payAmount ?? details.amount,
        ),
        periodLabel: [
          details.payPeriodName,
          ?payroll.runName,
        ].where((part) => part.isNotEmpty).join(' · '),
        onSubmit: (payment) =>
            provider.payFromPayroll(widget.recordId, payment: payment),
      ),
    );
    if (paid == true && mounted) await _syncList(listProvider);
  }

  Future<void> _startAdvance(EmergencyAdvancePayoutDetail details) async {
    final provider = _provider;
    final listProvider = context.read<EmergencyAdvancePayoutsProvider>();
    final raised = await showAppSheet<bool>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => EmergencyAdvanceStartAdvanceModal(
        details: details,
        onSubmit: ({required amount, required remarks, required submitNow}) =>
            provider.startAdvance(
              widget.recordId,
              amount: amount,
              remarks: remarks,
              submitNow: submitNow,
            ),
      ),
    );
    if (raised == true) await _syncList(listProvider);
  }

  Future<void> _submitAdvance(EmergencyAdvancePayoutDetail details) async {
    final advance = details.resolution.advance;
    if (advance == null) return;
    final listProvider = context.read<EmergencyAdvancePayoutsProvider>();
    if (await _provider.submitAdvance(
      recordId: widget.recordId,
      advanceId: advance.id,
    )) {
      await _syncList(listProvider);
    }
  }

  Future<void> _disburseAdvance(EmergencyAdvancePayoutDetail details) async {
    final advance = details.resolution.advance;
    if (advance == null) return;
    final provider = _provider;
    final listProvider = context.read<EmergencyAdvancePayoutsProvider>();
    var disbursed = false;
    await showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => SalaryAdvanceDisburseModal(
        companyId: details.companyId,
        employeeName: details.employeeName,
        employeeId: details.employeeId,
        outstanding: advance.toDisburse.toStringAsFixed(2),
        // An emergency is usually paid in cash on the spot (web `80172de57`).
        initialMethod: SalaryAdvancePaymentMethod.cash,
        recoveryNote:
            'Payroll recovers what has been disbursed so far, from the recovery period on',
        pickers: provider,
        onSubmit: (payload) async {
          disbursed = await provider.disburseAdvance(
            recordId: widget.recordId,
            advanceId: advance.id,
            payload: payload,
          );
          return disbursed;
        },
      ),
    );
    if (disbursed) await _syncList(listProvider);
  }

  void _takeStep(String nextAction, EmergencyAdvancePayoutDetail details) =>
      switch (nextAction) {
        EmergencyAdvanceNextAction.payFromPayroll => _payFromPayroll(details),
        EmergencyAdvanceNextAction.startAdvance => _startAdvance(details),
        EmergencyAdvanceNextAction.submitAdvance => _submitAdvance(details),
        EmergencyAdvanceNextAction.disburseAdvance => _disburseAdvance(details),
        // Converting is the advance's own action (it pays through payroll).
        EmergencyAdvanceNextAction.convertAdvance => _openAdvance(
          details.resolution.advance?.id ?? details.salaryAdvanceId ?? 0,
          companyId: details.companyId,
        ),
        _ => null,
      };

  // ── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<EmergencyAdvancePayoutDetailsProvider>();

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
                PermissionFeature.emergencyAdvancePayout,
                PermissionAction.view,
              ),
            ),
          ),
        ),
      );
    }

    final details = provider.details;
    return Scaffold(
      floatingActionButton: _buildFab(provider, details),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: CustomScrollView(
            slivers: [
              CustomSliverAppBar(
                floating: true,
                pinned: true,
                leading: IconButton(
                  tooltip: 'Back',
                  onPressed: _goBack,
                  icon: const Icon(Icons.arrow_back_ios_new_rounded),
                ),
                title: details == null
                    ? 'Emergency Request'
                    : 'Emergency Request #${details.id}',
                subtitle: details == null
                    ? null
                    : 'Recorded: ${formatEarlyPayoutDateTime(details.createdAt)}',
              ),
              ..._buildBody(provider, details),
            ],
          ),
        ),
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

  List<Widget> _buildBody(
    EmergencyAdvancePayoutDetailsProvider provider,
    EmergencyAdvancePayoutDetail? details,
  ) {
    switch (provider.detailsStatus) {
      case DataUiStatus.initial:
      case DataUiStatus.loading:
        return const [
          SliverFillRemaining(
            child: GenericSkeletonLoader(itemCount: 3, itemHeight: 170),
          ),
        ];
      case DataUiStatus.error:
        return [
          EarlyPayoutMessageSliver(
            message:
                provider.detailsError ??
                'Failed to load emergency advance details',
          ),
        ];
      case DataUiStatus.empty:
      case DataUiStatus.loaded:
        if (details == null) {
          return const [
            EarlyPayoutMessageSliver(message: 'No details available'),
          ];
        }
        final textTheme = Theme.of(context).textTheme;
        return [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 68),
            sliver: SliverList.list(
              children: [
                _resolutionCard(provider, details),
                const SizedBox(height: 12),
                _requestCard(details),
                const SizedBox(height: 12),
                _payrollCard(details),
                const SizedBox(height: 12),
                _textCard(
                  textTheme,
                  icon: Icons.help_outline_rounded,
                  color: Colors.deepOrange,
                  title: 'Reason',
                  text: details.reason,
                  emptyText: 'No reason provided.',
                ),
                const SizedBox(height: 12),
                _textCard(
                  textTheme,
                  icon: Icons.notes_rounded,
                  color: Colors.teal,
                  title: 'Remarks',
                  text: details.remarks,
                  emptyText: 'No remarks provided.',
                ),
                const SizedBox(height: 12),
                InfoCardDetailed(
                  icon: Icons.timeline_rounded,
                  color: Colors.blue,
                  title: 'Activity',
                  rows: [EmergencyAdvanceTimeline(events: details.events)],
                ),
                const SizedBox(height: 12),
                _recordCard(details),
              ],
            ),
          ),
        ];
    }
  }

  /// The path the request is on and the one thing to do next.
  Widget _resolutionCard(
    EmergencyAdvancePayoutDetailsProvider provider,
    EmergencyAdvancePayoutDetail details,
  ) {
    final resolution = details.resolution;
    final route = resolution.route;
    return InfoCardDetailed(
      icon: emergencyAdvanceRouteIcon(route),
      color: readableAccent(context, emergencyAdvanceRouteColor(route)),
      title: 'Resolution',
      subtitle: route == null
          ? 'Not started'
          : '${details.isResolved ? 'Resolved through' : 'Through'} '
                '${emergencyAdvanceRouteLabel(route).toLowerCase()}',
      rows: [
        if (resolution.steps.isNotEmpty)
          EmergencyAdvanceStepper(steps: resolution.steps),
        const SizedBox(height: 12),
        details.isResolved
            ? _ResolvedPanel(
                details: details,
                onOpenAdvance: (id) =>
                    _openAdvance(id, companyId: details.companyId),
                onOpenEarlyPayout: _openEarlyPayout,
              )
            : _NextStepPanel(
                details: details,
                canTake: provider.canTake(resolution.nextAction.key),
                busy: provider.isActing,
                onTake: () => _takeStep(resolution.nextAction.key, details),
                onOpenAdvance: (id) =>
                    _openAdvance(id, companyId: details.companyId),
              ),
      ],
    );
  }

  Widget _requestCard(EmergencyAdvancePayoutDetail details) {
    final employee = details.employee;
    final name = employee.fullName.isNotEmpty
        ? employee.fullName
        : details.employeeName;
    final statusColor = emergencyAdvanceStatusColor(details.status);
    return InfoCardDetailed(
      icon: Icons.emergency_outlined,
      color: statusColor,
      title: 'Request',
      subtitle: name.isEmpty ? null : name,
      rows: [
        InfoRow(
          icon: Icons.flag_outlined,
          iconColor: statusColor,
          label: 'Status',
          valueWidget: SolidColorChip(
            label: details.statusLabel(),
            color: statusColor,
          ),
        ),
        InfoRow(
          icon: Icons.payments_outlined,
          label: 'Amount Needed',
          value: formatPayrollAmount(details.amount),
        ),
        if (details.suggestedAmount != null)
          InfoRow(
            icon: Icons.fact_check_outlined,
            label: 'Payable When Recorded',
            value:
                '${formatPayrollAmount(details.suggestedAmount!)}'
                '${details.amountBasisDisplay == null ? '' : ' (${details.amountBasisDisplay})'}',
          ),
        InfoRow(
          icon: Icons.calendar_month_outlined,
          label: 'Pay Period',
          value: _orDash(details.payPeriodName),
        ),
        InfoRow(
          icon: Icons.badge_outlined,
          label: 'Employee ID',
          value: _orDash(
            employee.employeeId.isNotEmpty
                ? employee.employeeId
                : details.employeeId,
          ),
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

  /// The employee's payroll for the period — the figures the route depends on.
  Widget _payrollCard(EmergencyAdvancePayoutDetail details) {
    final textTheme = Theme.of(context).textTheme;
    final payroll = details.resolution.payroll;
    final advance = details.resolution.advance;
    final request = payroll.earlyPayoutRequest;
    return InfoCardDetailed(
      icon: Icons.account_balance_wallet_outlined,
      color: Colors.teal,
      title: 'Payroll for the Period',
      subtitle: details.payPeriodName,
      rows: [
        InfoRow(
          icon: Icons.event_repeat_rounded,
          label: 'Payroll Run',
          value: payroll.runName ?? 'No payroll run yet',
        ),
        InfoRow(
          icon: Icons.verified_outlined,
          label: 'Payroll Status',
          valueWidget: GenericChip(
            label: payroll.statusLabel,
            color: payroll.hasRun ? Colors.teal : Colors.blueGrey,
          ),
        ),
        if (payroll.paymentStatus != null)
          InfoRow(
            icon: Icons.flag_outlined,
            label: 'Payment',
            value: payroll.paymentStatus!,
          ),
        InfoRow(
          icon: Icons.payments_outlined,
          label: 'Net Salary',
          value: payroll.netSalary == null
              ? '—'
              : formatPayrollAmount(payroll.netSalary!),
        ),
        InfoRow(
          icon: Icons.hourglass_bottom_rounded,
          label: 'Left to Pay',
          value: payroll.outstanding == null
              ? '—'
              : formatPayrollAmount(payroll.outstanding!),
        ),
        if (payroll.onHold)
          const InfoRow(
            icon: Icons.pause_circle_outline_rounded,
            label: 'Salary Hold',
            valueWidget: GenericChip(label: 'On hold', color: Colors.orange),
          ),
        if (request != null)
          InfoRow(
            icon: Icons.request_page_outlined,
            label: 'Early Payout Request',
            value: '#${request.id} (${request.statusDisplay.toLowerCase()})',
          ),
        if (advance != null)
          InfoRow(
            icon: Icons.request_quote_outlined,
            label: 'Salary Advance',
            // Flexible: a long status must wrap rather than push the label out.
            valueWidget: Flexible(
              child: _AdvanceLink(
                advance: advance,
                textTheme: textTheme,
                onTap: () =>
                    _openAdvance(advance.id, companyId: details.companyId),
              ),
            ),
          ),
      ],
    );
  }

  Widget _textCard(
    TextTheme textTheme, {
    required IconData icon,
    required Color color,
    required String title,
    required String text,
    required String emptyText,
  }) {
    final hasText = text.isNotEmpty;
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

  Widget _recordCard(EmergencyAdvancePayoutDetail details) {
    return InfoCardDetailed(
      icon: Icons.history_toggle_off_rounded,
      color: Colors.blueGrey,
      title: 'Record',
      rows: [
        InfoRow(
          icon: Icons.person_add_alt_1_outlined,
          label: 'Recorded By',
          value: emergencyAdvanceActorLabel(details.createdBy),
        ),
        InfoRow(
          icon: Icons.add_circle_outline_rounded,
          label: 'Recorded At',
          value: formatEarlyPayoutDateTime(details.createdAt),
        ),
        if (details.routeStartedAt != null)
          InfoRow(
            icon: Icons.alt_route_rounded,
            label: 'Advance Raised By',
            value: emergencyAdvanceActorLabel(details.routeStartedBy),
          ),
        if (details.routeStartedAt != null)
          InfoRow(
            icon: Icons.schedule_rounded,
            label: 'Advance Raised At',
            value: formatEarlyPayoutDateTime(details.routeStartedAt),
          ),
        InfoRow(
          icon: Icons.manage_accounts_outlined,
          label: 'Updated By',
          value: emergencyAdvanceActorLabel(details.updatedBy),
        ),
        InfoRow(
          icon: Icons.update_rounded,
          label: 'Last Updated',
          value: formatEarlyPayoutDateTime(details.updatedAt),
        ),
        InfoRow(
          icon: Icons.verified_user_outlined,
          label: 'Resolved By',
          value: emergencyAdvanceActorLabel(details.resolvedBy),
        ),
        InfoRow(
          icon: Icons.event_available_outlined,
          label: 'Resolved At',
          value: formatEarlyPayoutDateTime(details.resolvedAt),
        ),
        // Blank, not a dash, until money has gone out (as on the web).
        InfoRow(
          icon: Icons.payments_outlined,
          label: 'Disbursement Date',
          value: details.disbursementDate == null
              ? ''
              : formatEmergencyAdvanceDate(details.disbursementDate),
        ),
      ],
    );
  }

  Widget? _buildFab(
    EmergencyAdvancePayoutDetailsProvider provider,
    EmergencyAdvancePayoutDetail? details,
  ) {
    if (details == null || provider.detailsStatus != DataUiStatus.loaded) {
      return null;
    }
    final actions = <ActionButton>[
      if (provider.hasAuditViewPermission)
        ActionButton(
          onPressed: () => _openHistory(details),
          icon: Icons.history_rounded,
          color: AppTheme.secondaryColor,
          tooltip: 'View Audit History',
        ),
      if (provider.hasDeletePermission && details.canDelete)
        ActionButton(
          onPressed: () => _confirmDelete(details),
          icon: Icons.delete_rounded,
          color: AppTheme.dangerColor,
          tooltip: 'Delete',
        ),
      if (provider.hasUpdatePermission && details.canEdit)
        ActionButton(
          onPressed: () => _openEditModal(details),
          icon: Icons.edit_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Edit',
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

/// "Advance #12 · Approved", tappable.
class _AdvanceLink extends StatelessWidget {
  final EmergencyAdvanceLinkedAdvance advance;
  final TextTheme textTheme;
  final VoidCallback onTap;

  const _AdvanceLink({
    required this.advance,
    required this.textTheme,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Text(
        'Advance #${advance.id} · ${advance.statusLabel}',
        textAlign: TextAlign.end,
        style: textTheme.labelLarge?.copyWith(
          color: AppTheme.primaryColor,
          fontWeight: FontWeight.bold,
          decoration: TextDecoration.underline,
        ),
      ),
    );
  }
}

/// The big circular icon + text block both step panels lead with.
class _PanelFrame extends StatelessWidget {
  final Color color;
  final IconData icon;
  final List<Widget> children;

  const _PanelFrame({
    required this.color,
    required this.icon,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: color.withAlpha(90)),
        ),
        color: color.withAlpha(24),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(shape: BoxShape.circle, color: color),
            child: Icon(icon, color: Colors.white, size: 22),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: children,
            ),
          ),
        ],
      ),
    );
  }
}

/// A resolved request: what met the need, when and by whom, and the payment or
/// advance behind it.
class _ResolvedPanel extends StatelessWidget {
  final EmergencyAdvancePayoutDetail details;
  final void Function(int advanceId) onOpenAdvance;
  final void Function(int requestId) onOpenEarlyPayout;

  const _ResolvedPanel({
    required this.details,
    required this.onOpenAdvance,
    required this.onOpenEarlyPayout,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final payment = details.payrollPayment;
    final advance = details.resolution.advance;
    final resolver = details.resolvedBy?.fullName;
    return _PanelFrame(
      color: Colors.green,
      icon: Icons.check_circle_outline_rounded,
      children: [
        Text(
          'Resolved',
          style: textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        Text(
          emergencyAdvanceSourceLabel(details.resolutionSource),
          style: textTheme.bodySmall,
        ),
        Text(
          '${formatEarlyPayoutDateTime(details.resolvedAt)}'
          '${resolver == null || resolver.isEmpty ? '' : ' · $resolver'}',
          style: textTheme.labelMedium,
        ),
        if (payment != null)
          Text(
            '${formatPayrollAmount(payment.amount)} paid from '
            '${payment.payrollRunName}'
            '${payment.paymentMethod == null ? '' : ' · ${payment.paymentMethod}'}',
            style: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold),
          ),
        // Early payout requests the same payment settled: closed by this
        // record's payment, or the request whose payment resolved it.
        for (final request in details.earlyPayoutRequests)
          Tooltip(
            message: request.closedByThisRecord
                ? 'Closed by the payment made from this record'
                : 'Its payment resolved this record',
            child: InkWell(
              onTap: () => onOpenEarlyPayout(request.id),
              child: Text(
                'Early payout #${request.id} · '
                '${formatPayrollAmount(request.amount)} · '
                '${request.statusLabel}',
                style: textTheme.labelLarge?.copyWith(
                  color: AppTheme.primaryColor,
                  fontWeight: FontWeight.bold,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ),
        if (advance != null)
          InkWell(
            onTap: () => onOpenAdvance(advance.id),
            child: Text(
              'Advance #${advance.id} · '
              '${formatPayrollAmount(advance.advanceAmount)} · '
              '${advance.statusLabel}',
              style: textTheme.labelLarge?.copyWith(
                color: AppTheme.primaryColor,
                fontWeight: FontWeight.bold,
                decoration: TextDecoration.underline,
              ),
            ),
          ),
      ],
    );
  }
}

/// The one thing to do next, from the server's `resolution.next_action`, with the
/// button that does it. A user without the permissions sees the same guidance and
/// no button — they know who has to act and on what.
class _NextStepPanel extends StatelessWidget {
  final EmergencyAdvancePayoutDetail details;
  final bool canTake;
  final bool busy;
  final VoidCallback onTake;
  final void Function(int advanceId) onOpenAdvance;

  const _NextStepPanel({
    required this.details,
    required this.canTake,
    required this.busy,
    required this.onTake,
    required this.onOpenAdvance,
  });

  static const _takeable = {
    EmergencyAdvanceNextAction.payFromPayroll,
    EmergencyAdvanceNextAction.startAdvance,
    EmergencyAdvanceNextAction.submitAdvance,
    EmergencyAdvanceNextAction.disburseAdvance,
    EmergencyAdvanceNextAction.convertAdvance,
  };

  String _buttonLabel(
    EmergencyAdvanceResolution resolution,
  ) => switch (resolution.nextAction.key) {
    EmergencyAdvanceNextAction.payFromPayroll =>
      'Pay ${formatPayrollAmount(resolution.payAmount ?? details.amount)} from payroll',
    EmergencyAdvanceNextAction.startAdvance => 'Raise salary advance',
    EmergencyAdvanceNextAction.submitAdvance => 'Submit for approval',
    EmergencyAdvanceNextAction.disburseAdvance =>
      'Disburse ${formatPayrollAmount(resolution.advance?.advanceAmount ?? 0)}',
    EmergencyAdvanceNextAction.convertAdvance => 'Open advance to convert',
    _ => resolution.nextAction.displayLabel,
  };

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final resolution = details.resolution;
    final action = resolution.nextAction;
    final color = readableAccent(
      context,
      emergencyAdvanceNextActionColor(action.key),
    );
    final payroll = resolution.payroll;
    final advance = resolution.advance;
    final guidance = resolution.blockedReason ?? action.hint;
    final isTakeable = _takeable.contains(action.key);
    return _PanelFrame(
      color: color,
      icon: emergencyAdvanceNextActionIcon(action.key),
      children: [
        Text(
          'NEXT STEP',
          style: textTheme.labelMedium?.copyWith(
            fontWeight: FontWeight.w600,
            letterSpacing: 0.6,
          ),
        ),
        Text(
          action.displayLabel,
          style: textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        if (guidance != null) Text(guidance, style: textTheme.labelLarge),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            GenericChip(
              label:
                  '${payroll.runName ?? 'No payroll run'} · ${payroll.statusLabel}',
              color: Colors.blueGrey,
            ),
            if (payroll.outstanding != null)
              GenericChip(
                label:
                    'Left to pay ${formatPayrollAmount(payroll.outstanding!)}',
                color: Colors.blueGrey,
              ),
            if (advance != null)
              InkWell(
                onTap: () => onOpenAdvance(advance.id),
                child: GenericChip(
                  label: 'Advance #${advance.id} · ${advance.statusLabel}',
                  color: AppTheme.primaryColor,
                ),
              ),
          ],
        ),
        if (isTakeable && !canTake)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 6,
            children: [
              const Icon(Icons.lock_outline_rounded, size: 14),
              Expanded(
                child: Text(
                  'You can see this step but not take it — someone with the '
                  'resolve permission (and access to the flow it uses) has to.',
                  style: textTheme.labelMedium?.copyWith(color: Colors.orange),
                ),
              ),
            ],
          ),
        if (isTakeable && canTake)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: busy ? null : onTake,
                icon: busy
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(emergencyAdvanceNextActionIcon(action.key)),
                label: Text(_buttonLabel(resolution)),
              ),
            ),
          ),
      ],
    );
  }
}
