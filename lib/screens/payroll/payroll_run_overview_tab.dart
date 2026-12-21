import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../models/payroll/payroll_run_models.dart';
import '../../providers/payrollProviders/payroll_run_details_provider.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../widgets/charts/app_charts.dart';
import '../../widgets/dialogs/confirmation_dialogs.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/kpi_grid.dart';
import '../attendance/widgets/analytics_kpi_tile.dart';
import 'utils/payroll_disbursement_utils.dart';
import 'utils/payroll_run_utils.dart';
import 'utils/payroll_run_widgets.dart';

/// The **Overview** tab of a run's page: everything the web shows above its
/// tabs — the warnings (calculation in progress, cost centres, ERP readiness,
/// skipped employees, changed inputs, emergency requests), the lifecycle
/// stepper, the pay-flow and disbursement cards and the four paperwork tiles —
/// followed by the web's own Overview content: the run profile and where the
/// money went.
///
/// Edit, Delete and Audit History live on this tab's FAB.
class PayrollRunOverviewTab extends StatelessWidget {
  final Future<void> Function() onRefresh;
  final ValueChanged<int> onOpenTab;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onHistory;
  final VoidCallback onOpenDisbursement;
  final VoidCallback onAssignCostCenters;
  final VoidCallback onShowLocations;

  const PayrollRunOverviewTab({
    super.key,
    required this.onRefresh,
    required this.onOpenTab,
    required this.onEdit,
    required this.onDelete,
    required this.onHistory,
    required this.onOpenDisbursement,
    required this.onAssignCostCenters,
    required this.onShowLocations,
  });

  Widget? _fab(PayrollRunDetailsProvider provider, PayrollRunDetail run) {
    final can = provider.permissions;
    final locked = provider.actionsLocked;
    final actions = [
      if (can.auditView)
        (
          icon: Icons.history_rounded,
          color: AppTheme.secondaryColor,
          tooltip: 'Audit History',
          onPressed: onHistory,
        ),
      if (can.delete && run.canDelete && !locked)
        (
          icon: Icons.delete_outline_rounded,
          color: AppTheme.dangerColor,
          tooltip: 'Delete Payroll Run',
          onPressed: onDelete,
        ),
      if (can.update && run.canEdit && !locked)
        (
          icon: Icons.edit_outlined,
          color: AppTheme.primaryColor,
          tooltip: 'Edit Payroll Run',
          onPressed: onEdit,
        ),
    ];
    if (actions.isEmpty) return null;
    if (actions.length == 1) {
      final action = actions.single;
      return FloatingActionButton(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        onPressed: action.onPressed,
        tooltip: action.tooltip,
        child: Icon(action.icon),
      );
    }
    return ExpandableFab(
      children: [
        for (final action in actions)
          ActionButton(
            onPressed: action.onPressed,
            icon: action.icon,
            color: action.color,
            tooltip: action.tooltip,
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PayrollRunDetailsProvider>();
    final run = provider.details!;
    final theme = Theme.of(context);
    final calculating = run.isCalculating;
    final can = provider.permissions;
    final unassigned = provider.unassignedEmployees;

    // Figures are cleared while the calculation runs: they are not final.
    double figure(double value) => calculating ? 0 : value;
    final gross = figure(run.totalGrossPay);
    final deductions = figure(run.totalDeductions);
    final net = figure(run.totalNetPay);
    final paid = figure(run.paidAmount);
    final paidCount = calculating ? 0 : run.paidCount;
    final locations = run.locationNames;
    final vouchers = provider.voucherSummary(payrollMoney);
    final advices = provider.advices;

    final children = <Widget>[
      if (calculating)
        const PayrollRunAlert(
          icon: Icons.sync_rounded,
          title: 'Calculation in Progress',
          children: [
            Text(
              'The payroll is currently being calculated. Actions are '
              'disabled and financial values are cleared.',
            ),
          ],
        ),
      if (run.needsCoverage &&
          (unassigned.isNotEmpty ||
              (provider.isCoverageLoading && provider.coverage == null)))
        PayrollCostCenterAlert(
          loading: provider.isCoverageLoading && provider.coverage == null,
          unassignedCount: unassigned.length,
          employees: unassigned,
          onAssign: (provider.coverage?.canAssignAny ?? false)
              ? onAssignCostCenters
              : null,
        ),
      // Shown only when the run is otherwise ready to pay: on a draft or a
      // paid run the company's bank configuration is nobody's problem yet.
      if (provider.cannotDisburse && run.canMarkAsPaid)
        PayrollRunAlert(
          icon: Icons.warning_amber_rounded,
          title: 'This company is not ready for payroll disbursement.',
          children: [
            for (final blocker in provider.disbursementBlockers)
              Text('• $blocker', style: theme.textTheme.labelLarge),
            Text(
              'Fix it under Accounting > Payroll Accounting Configuration. '
              'Approving and accruing this run is unaffected — only paying '
              'it is blocked.',
              style: theme.textTheme.labelLarge,
            ),
          ],
        ),
      if (!(provider.skips?.isEmpty ?? true))
        _SkipsBanner(skips: provider.skips!, canDismiss: can.update),
      if (provider.calculationNotices.isNotEmpty)
        PayrollRunAlert(
          icon: Icons.info_outline_rounded,
          title: 'Everyone was calculated, but check this before you approve',
          children: [
            for (final notice in provider.calculationNotices)
              Text('• $notice', style: theme.textTheme.labelLarge),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton(
                onPressed: provider.dismissCalculationNotices,
                child: const Text('Dismiss'),
              ),
            ),
          ],
        ),
      if (!(provider.syncIssues?.isEmpty ?? true))
        PayrollSyncIssuesBanner(
          issues: provider.syncIssues!,
          canRecalculate: run.canRecalculate && can.calculate,
          canDismiss: can.update,
        ),
      if (!(provider.emergency?.isEmpty ?? true))
        PayrollEmergencyBanner(records: provider.emergency!),
      PayrollRunLifecycleStepper(run: run),
      if (run.canViewPayrollRecords) ...[
        _PayFlowCard(
          gross: gross,
          deductions: deductions,
          net: net,
          employees: run.totalEmployees,
        ),
        _DisbursementCard(
          active: run.inDisbursement && !calculating,
          net: net,
          paid: paid,
          outstanding: figure(run.unpaidAmount),
          held: figure(run.heldAmount),
          heldCount: calculating ? 0 : run.heldCount,
          paidCount: paidCount,
          partialCount: calculating ? 0 : run.partiallyPaidCount,
          employees: run.totalEmployees,
          openLabel: run.canMarkAsPaid ? 'Go to Disbursement' : 'View Payments',
          onOpen: can.canOpenDisbursement ? onOpenDisbursement : null,
        ),
        KpiGrid(
          baseRatio: 1.25,
          tiles: [
            AnalyticsKpiTile(
              icon: Icons.place_outlined,
              label: 'Locations',
              value: locations.isEmpty ? '—' : '${locations.length}',
              detail: locations.isEmpty
                  ? 'none assigned'
                  : locations.take(2).join(', '),
              color: Colors.blue,
              showBorder: true,
              onTap: locations.length > 2 ? onShowLocations : null,
            ),
            AnalyticsKpiTile(
              icon: Icons.groups_outlined,
              label: 'Headcount',
              value: '${run.totalEmployees}',
              detail: run.payPeriodName,
              color: Colors.blueGrey,
              showBorder: true,
            ),
            AnalyticsKpiTile(
              icon: Icons.description_outlined,
              label: 'Vouchers',
              value: vouchers.value,
              detail: vouchers.detail,
              color: payrollToneColor(vouchers.tone),
              showBorder: true,
              onTap: () => onOpenTab(1),
            ),
            AnalyticsKpiTile(
              icon: Icons.mail_outline_rounded,
              label: 'Bank Advices',
              value: advices.isEmpty ? '—' : '${advices.length}',
              detail: advices.isEmpty
                  ? 'none raised'
                  : '${advices.where((a) => a.status == 'DISBURSED').length} '
                        'disbursed · '
                        '${advices.where((a) => a.status == 'ISSUED').length} '
                        'issued',
              color: advices.isEmpty ? Colors.blueGrey : AppTheme.primaryColor,
              showBorder: true,
              onTap: () => onOpenTab(2),
            ),
          ],
        ),
      ],
      _RunProfileCard(
        run: run,
        locations: locations,
        onShowLocations: onShowLocations,
      ),
      if (run.canViewPayrollRecords)
        _MoneyInsightsCard(
          gross: gross,
          net: net,
          paid: paid,
          paidCount: paidCount,
          employees: run.totalEmployees,
          inDisbursement: run.inDisbursement,
          locations: calculating ? const [] : run.locationInsights,
          bands: calculating ? const [] : run.salaryBands,
        ),
    ];

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: _fab(provider, run),
      body: RefreshIndicator(
        onRefresh: onRefresh,
        child: ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
          itemCount: children.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (_, index) => children[index],
        ),
      ),
    );
  }
}

// ── Warnings ────────────────────────────────────────────────────────────────

/// Asks how long to hide a warning for. Answers `true` to snooze for 24
/// hours, `false` to dismiss it, `null` when cancelled.
Future<bool?> _askDismiss(
  BuildContext context, {
  required String message,
  required String permanentLabel,
  required String note,
}) {
  var snooze = true;
  return showAppDialog<bool>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setState) => ActionConfirmationDialog(
        icon: Icons.highlight_off_rounded,
        primaryColor: Colors.orange.shade800,
        title: 'Dismiss',
        subtitle: message,
        isIrreversible: false,
        confirmLabel: 'Dismiss',
        confirmIcon: Icons.highlight_off_rounded,
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            SizedBox(
              width: double.infinity,
              child: CupertinoSlidingSegmentedControl<bool>(
                groupValue: snooze,
                children: {
                  true: payrollSegment(context, 'Snooze for 24 hours'),
                  false: payrollSegment(context, permanentLabel),
                },
                onValueChanged: (value) {
                  if (value != null) setState(() => snooze = value);
                },
              ),
            ),
            Text(note, style: Theme.of(context).textTheme.labelLarge),
          ],
        ),
        onConfirm: () => Navigator.pop(dialogContext, snooze),
      ),
    ),
  );
}

/// Employees the last Calculate / Recalculate of this run could not pay.
/// Stored by the backend, so it survives a reload; each row can be snoozed or
/// dismissed until the next calculation.
class _SkipsBanner extends StatelessWidget {
  final PayrollCalculationSkips skips;
  final bool canDismiss;

  const _SkipsBanner({required this.skips, required this.canDismiss});

  Future<void> _dismiss(
    BuildContext context,
    PayrollCalculationSkip skip,
  ) async {
    final provider = context.read<PayrollRunDetailsProvider>();
    final snooze = await _askDismiss(
      context,
      message:
          'Hide the skipped-employee warning for ${skip.employeeName} '
          '(${skip.employeeId})?',
      permanentLabel: 'Until next calculation',
      note:
          'Either way, it shows again when the run is next calculated or '
          'recalculated if this employee is still skipped.',
    );
    if (snooze != null) await provider.dismissSkip(skip.id, snooze: snooze);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final one = skips.skipCount == 1;
    return PayrollRunAlert(
      icon: Icons.warning_amber_rounded,
      title:
          '${skips.skipCount} employee${one ? ' was' : 's were'} skipped '
          'during calculation',
      children: [
        if (skips.dismissedCount > 0)
          Text(
            '${skips.dismissedCount} dismissed skip'
            '${skips.dismissedCount == 1 ? '' : 's'} hidden.',
            style: theme.textTheme.labelLarge,
          ),
        for (final skip in skips.skips)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text.rich(
                  TextSpan(
                    text: '${skip.employeeName} (${skip.employeeId})',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                    children: [
                      TextSpan(
                        text: '\n${skip.reason}',
                        style: const TextStyle(fontWeight: FontWeight.normal),
                      ),
                    ],
                  ),
                  style: theme.textTheme.labelLarge,
                ),
              ),
              if (canDismiss)
                IconButton(
                  tooltip: 'Dismiss',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _dismiss(context, skip),
                  icon: const Icon(Icons.highlight_off_rounded, size: 18),
                ),
            ],
          ),
      ],
    );
  }
}

/// Payroll inputs (advances, loans, allowances, deductions, mess fooding, …)
/// changed for some employees after this run was calculated, so their records
/// no longer match. Recalculating the affected employees clears it. Also shown
/// on the run's Records page; it reads the page's [PayrollRunDetailsProvider].
class PayrollSyncIssuesBanner extends StatefulWidget {
  final PayrollSyncIssues issues;
  final bool canRecalculate;
  final bool canDismiss;

  const PayrollSyncIssuesBanner({
    super.key,
    required this.issues,
    required this.canRecalculate,
    required this.canDismiss,
  });

  @override
  State<PayrollSyncIssuesBanner> createState() =>
      _PayrollSyncIssuesBannerState();
}

class _PayrollSyncIssuesBannerState extends State<PayrollSyncIssuesBanner> {
  /// A changed salary structure can put the whole company out of sync, so the
  /// employees are drawn a batch at a time.
  static const int _batch = 30;

  bool _open = false;
  int _shown = _batch;

  void _confirmRecalculate() {
    final provider = context.read<PayrollRunDetailsProvider>();
    final count = widget.issues.recalculableRecordIds.length;
    showAppDialog(
      context: context,
      builder: (dialogContext) => ActionConfirmationDialog(
        icon: Icons.refresh_rounded,
        primaryColor: Colors.orange.shade800,
        title: 'Recalculate',
        subtitle:
            'Recalculate $count employee(s) from their current inputs? '
            'Manual edits on their records in this run are discarded.',
        isIrreversible: true,
        confirmLabel: 'Recalculate',
        confirmIcon: Icons.refresh_rounded,
        onConfirm: () {
          Navigator.pop(dialogContext);
          provider.recalculateAffected();
        },
      ),
    );
  }

  Future<void> _dismiss(PayrollSyncIssue issue, String employeeName) async {
    final provider = context.read<PayrollRunDetailsProvider>();
    final snooze = await _askDismiss(
      context,
      message: 'Hide "${issue.title}" for $employeeName?',
      permanentLabel: "Don't show again",
      note:
          'Either way, it shows again if this '
          '${issue.sourceLabel.toLowerCase()} is changed again. '
          'Recalculating the employee still clears it.',
    );
    if (snooze != null) {
      await provider.dismissSyncIssue(issue.id, snooze: snooze);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final issues = widget.issues;
    final provider = context.watch<PayrollRunDetailsProvider>();
    final recalculable = issues.recalculableRecordIds.isNotEmpty;
    return PayrollRunAlert(
      icon: Icons.sync_problem_rounded,
      title:
          '${issues.employeeCount} employee'
          '${issues.employeeCount == 1 ? '' : 's'} out of sync with this '
          'payroll run',
      children: [
        Text(
          'Changes were made after the run was calculated and are not in it '
          'yet:',
          style: theme.textTheme.labelLarge,
        ),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            for (final source in issues.bySource)
              GenericChip(
                label: '${source.label} ${source.count}',
                color: Colors.orange.shade800,
                fontSize: theme.textTheme.labelLarge?.fontSize,
              ),
          ],
        ),
        if (issues.pendingCount > 0)
          Text(
            '${issues.pendingCount} change'
            '${issues.pendingCount == 1 ? '' : 's'} will stay flagged after '
            'recalculating — waiting on something other than the calculation.',
            style: theme.textTheme.labelLarge,
          ),
        if (issues.dismissedCount > 0)
          Text(
            '${issues.dismissedCount} dismissed change'
            '${issues.dismissedCount == 1 ? '' : 's'} hidden.',
            style: theme.textTheme.labelLarge,
          ),
        Wrap(
          spacing: 8,
          children: [
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
              onPressed: () => setState(() => _open = !_open),
              child: Text(_open ? 'Hide details' : 'Show details'),
            ),
            if (widget.canRecalculate && recalculable)
              FilledButton.tonalIcon(
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                onPressed: provider.actionsLocked ? null : _confirmRecalculate,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Recalculate affected'),
              ),
          ],
        ),
        if (_open) ...[
          for (final employee in issues.employees.take(_shown)) ...[
            Text(
              '${employee.employeeName} (${employee.employeeId})',
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            for (final issue in employee.issues)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      [
                        issue.title,
                        if (issue.summary.isNotEmpty) issue.summary,
                        [
                          if (issue.changedByName.isNotEmpty)
                            'by ${issue.changedByName}',
                          payrollDate(issue.lastDetectedAt),
                        ].join(' · '),
                        if (!issue.clearsOnRecalculate)
                          'Not cleared by recalculating',
                      ].join('\n'),
                      style: theme.textTheme.labelLarge,
                    ),
                  ),
                  if (widget.canDismiss)
                    IconButton(
                      tooltip: 'Dismiss',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _dismiss(issue, employee.employeeName),
                      icon: const Icon(Icons.highlight_off_rounded, size: 18),
                    ),
                ],
              ),
          ],
          if (issues.employees.length > _shown)
            TextButton(
              onPressed: () => setState(() => _shown += _batch),
              child: Text(
                'Show more (${issues.employees.length - _shown} left)',
              ),
            ),
        ],
      ],
    );
  }
}

/// Emergency requests this payroll run should know about, grouped by what
/// they need: payable now, need an advance, or advance not disbursed. Also
/// shown on the run's Records page.
class PayrollEmergencyBanner extends StatefulWidget {
  final PayrollEmergencyRecords records;

  const PayrollEmergencyBanner({super.key, required this.records});

  @override
  State<PayrollEmergencyBanner> createState() => _PayrollEmergencyBannerState();
}

class _PayrollEmergencyBannerState extends State<PayrollEmergencyBanner> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final records = widget.records;
    final one = records.recordCount == 1;
    return PayrollRunAlert(
      icon: Icons.volunteer_activism_outlined,
      color: payrollToneColor(records.worstSeverity),
      title:
          '${records.recordCount} emergency request${one ? '' : 's'} for '
          '${records.payPeriodName} ${one ? 'needs' : 'need'} attention',
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            for (final group in records.groups)
              GenericChip(
                label: '${group.title} · ${group.count}',
                color: payrollToneColor(group.severity),
                fontSize: theme.textTheme.labelLarge?.fontSize,
              ),
          ],
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton(
            style: OutlinedButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 10),
            ),
            onPressed: () => setState(() => _open = !_open),
            child: Text(_open ? 'Hide details' : 'Show details'),
          ),
        ),
        if (_open)
          for (final group in records.groups) ...[
            Text(
              group.title,
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            if (group.hint.isNotEmpty)
              Text(group.hint, style: theme.textTheme.labelLarge),
            for (final row in group.employees)
              InkWell(
                onTap: () => AppRoutes.navigatorKey.currentState?.pushNamed(
                  AppRoutes.emergencyAdvancePayoutDetails,
                  arguments: row.recordId,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${row.employeeName} (${row.employeeId})'
                          '${row.advanceId == null ? '' : '\nAdvance #${row.advanceId} · ${row.advanceStatusDisplay}'}',
                          style: theme.textTheme.labelLarge,
                        ),
                      ),
                      Text(
                        payrollMoney(row.amount),
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded, size: 18),
                    ],
                  ),
                ),
              ),
          ],
      ],
    );
  }
}

// ── Summary cards ───────────────────────────────────────────────────────────

class _Legend extends StatelessWidget {
  final Color color;
  final String label;
  final String value;
  final String? hint;
  final VoidCallback? onTap;

  const _Legend({
    required this.color,
    required this.label,
    required this.value,
    this.hint,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            Container(
              width: 4,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label.toUpperCase(), style: theme.textTheme.labelMedium),
                  Text(
                    value,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: color,
                    ),
                  ),
                  if (hint != null)
                    Text(hint!, style: theme.textTheme.labelLarge),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Gross → deductions → net as one bar: the net share and the deducted share
/// side by side, so the proportion is seen rather than worked out.
class _PayFlowCard extends StatelessWidget {
  final double gross;
  final double deductions;
  final double net;
  final int employees;

  const _PayFlowCard({
    required this.gross,
    required this.deductions,
    required this.net,
    required this.employees,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final netShare = payrollShare(net, gross);
    final deductionShare = payrollShare(deductions, gross);
    return PayrollRunSection(
      icon: Icons.payments_outlined,
      title: 'Pay flow',
      trailing: Text('$employees employees', style: theme.textTheme.labelLarge),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [
          Text.rich(
            TextSpan(
              text: payrollMoney(gross),
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
              children: [
                TextSpan(
                  text: '  gross pay',
                  style: theme.textTheme.labelLarge,
                ),
              ],
            ),
          ),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 12,
              child: gross <= 0
                  ? ColoredBox(color: theme.dividerColor)
                  : Row(
                      children: [
                        Expanded(
                          flex: (netShare * 10).round().clamp(1, 1000),
                          child: const ColoredBox(color: AppTheme.primaryColor),
                        ),
                        if (deductionShare > 0)
                          Expanded(
                            flex: (deductionShare * 10).round().clamp(1, 1000),
                            child: const ColoredBox(
                              color: AppTheme.dangerColor,
                            ),
                          ),
                      ],
                    ),
            ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              Expanded(
                child: _Legend(
                  color: AppTheme.primaryColor,
                  label: 'Net pay · ${netShare.toStringAsFixed(1)}%',
                  value: payrollMoney(net),
                  hint: 'what employees receive',
                ),
              ),
              Expanded(
                child: _Legend(
                  color: AppTheme.dangerColor,
                  label: 'Deductions · ${deductionShare.toStringAsFixed(1)}%',
                  value: payrollMoney(deductions),
                  hint: 'tax, loans, advances, funds',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// How far the money has gone out: the share paid, and the amounts that
/// explain the rest. Before approval there is nothing to pay yet.
class _DisbursementCard extends StatelessWidget {
  final bool active;
  final double net;
  final double paid;
  final double outstanding;
  final double held;
  final int heldCount;
  final int paidCount;
  final int partialCount;
  final int employees;
  final String openLabel;
  final VoidCallback? onOpen;

  const _DisbursementCard({
    required this.active,
    required this.net,
    required this.paid,
    required this.outstanding,
    required this.held,
    required this.heldCount,
    required this.paidCount,
    required this.partialCount,
    required this.employees,
    required this.openLabel,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final share = active ? payrollShare(paid, net) : 0.0;
    return PayrollRunSection(
      icon: Icons.send_to_mobile_outlined,
      title: 'Disbursement',
      trailing: active && onOpen != null
          ? TextButton.icon(
              style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
              onPressed: onOpen,
              icon: const Icon(Icons.north_east_rounded, size: 16),
              label: Text(openLabel),
            )
          : null,
      child: Row(
        spacing: 16,
        children: [
          SizedBox(
            width: 84,
            height: 84,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox.expand(
                  child: CircularProgressIndicator(
                    value: share / 100,
                    strokeWidth: 8,
                    color: share >= 100 ? Colors.green : AppTheme.primaryColor,
                    backgroundColor: theme.dividerColor,
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${share.round()}%',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text('paid', style: theme.textTheme.labelMedium),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: active
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 8,
                    children: [
                      _Legend(
                        color: Colors.green,
                        label: 'Disbursed',
                        value: payrollMoney(paid),
                        hint:
                            '$paidCount of $employees paid in full'
                            '${partialCount > 0 ? ' · $partialCount part-paid' : ''}',
                      ),
                      _Legend(
                        color: outstanding > 0
                            ? Colors.orange.shade800
                            : Colors.green,
                        label: 'Outstanding',
                        value: payrollMoney(outstanding),
                        hint: outstanding > 0
                            ? 'still to pay'
                            : 'everyone paid',
                      ),
                      if (heldCount > 0)
                        _Legend(
                          color: AppTheme.dangerColor,
                          label: 'On hold',
                          value: payrollMoney(held),
                          hint: '$heldCount salary hold(s)',
                          onTap: onOpen,
                        ),
                    ],
                  )
                : Text(
                    'Nothing is paid before the run is approved. Once it is, '
                    'this shows how much has gone out and what is still owed.',
                    style: theme.textTheme.labelLarge,
                  ),
          ),
        ],
      ),
    );
  }
}

// ── Run profile ─────────────────────────────────────────────────────────────

/// Everything about the run that is not money: what it is, who prepared it,
/// what it was told to include, and when each step happened.
class _RunProfileCard extends StatelessWidget {
  final PayrollRunDetail run;
  final List<String> locations;
  final VoidCallback onShowLocations;

  const _RunProfileCard({
    required this.run,
    required this.locations,
    required this.onShowLocations,
  });

  Widget _fact(ThemeData theme, IconData icon, String label, Widget value) {
    return Row(
      spacing: 8,
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: ShapeDecoration(
            color: AppTheme.primaryColor.withAlpha(28),
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: Icon(icon, size: 18, color: AppTheme.primaryColor),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: theme.textTheme.labelLarge),
              value,
            ],
          ),
        ),
      ],
    );
  }

  Widget _heading(ThemeData theme, String text) => Text(
    text.toUpperCase(),
    style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.bold),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final chipSize = theme.textTheme.labelLarge?.fontSize;
    final bold = theme.textTheme.bodySmall?.copyWith(
      fontWeight: FontWeight.bold,
    );
    final creator = run.createdBy;
    final settings = [
      ('Overtime', run.includeOvertime),
      ('Bonuses', run.includeBonuses),
      ('Loans', run.includeLoans),
      ('Advances', run.includeAdvances),
      ('Rebate override', run.overrideRebateRequirement),
      ('Loan skips', run.skipLoanForEmployee),
    ];
    final steps = [
      ('Created', run.createdAt),
      ('Calculation started', run.calculationStartedAt),
      ('Calculated', run.calculationCompletedAt),
      ('Approved', run.approvedAt),
      ('Last updated', run.updatedAt),
    ];

    return PayrollRunSection(
      icon: Icons.badge_outlined,
      title: 'Run profile',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          _fact(
            theme,
            Icons.apartment_rounded,
            'Company',
            Text(run.companyName.isEmpty ? '—' : run.companyName, style: bold),
          ),
          _fact(
            theme,
            Icons.event_note_outlined,
            'Pay period',
            Text(
              run.payPeriodName.isEmpty ? '—' : run.payPeriodName,
              style: bold,
            ),
          ),
          Row(
            children: [
              Expanded(
                child: _fact(
                  theme,
                  Icons.groups_outlined,
                  'Employees',
                  Text('${run.totalEmployees}', style: bold),
                ),
              ),
              Expanded(
                child: _fact(
                  theme,
                  Icons.flag_outlined,
                  'Status',
                  Align(
                    alignment: Alignment.centerLeft,
                    child: PayrollRunStatusChip(status: run.status),
                  ),
                ),
              ),
            ],
          ),
          if (run.notes.isNotEmpty)
            _fact(
              theme,
              Icons.notes_rounded,
              'Notes',
              Text(run.notes, style: theme.textTheme.bodySmall),
            ),
          _heading(theme, 'Locations · ${locations.length}'),
          if (locations.isEmpty)
            Text('None assigned', style: theme.textTheme.labelLarge)
          else
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final name in locations.take(6))
                  GenericChip(
                    label: name,
                    color: Colors.blue,
                    fontSize: chipSize,
                  ),
                if (locations.length > 6)
                  InkWell(
                    onTap: onShowLocations,
                    child: OutlinedChip(
                      label: '+${locations.length - 6} more',
                      color: Colors.blue,
                      fontSize: chipSize,
                    ),
                  ),
              ],
            ),
          _heading(theme, 'Prepared by'),
          if (creator.isRecorded)
            Row(
              spacing: 10,
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: AppTheme.primaryColor,
                  child: Text(
                    payrollInitials(creator.fullName),
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(creator.fullName, style: bold),
                      Text(
                        [
                          creator.designation,
                          creator.department,
                          creator.employeeId,
                        ].where((s) => s.isNotEmpty).join(' · '),
                        style: theme.textTheme.labelLarge,
                      ),
                    ],
                  ),
                ),
              ],
            )
          else
            Text('Not recorded', style: theme.textTheme.labelLarge),
          _heading(theme, 'Included in this run'),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final (label, on) in settings)
                GenericChip(
                  label: '${on ? '✓' : '✕'} $label',
                  color: on ? Colors.green : Colors.grey,
                  fontSize: chipSize,
                ),
            ],
          ),
          _heading(theme, 'Timeline'),
          for (final (label, at) in steps)
            Row(
              spacing: 8,
              children: [
                Icon(
                  at == null
                      ? Icons.radio_button_unchecked_rounded
                      : Icons.check_circle_rounded,
                  size: 16,
                  color: at == null ? Colors.grey : Colors.green,
                ),
                Expanded(child: Text(label, style: theme.textTheme.bodySmall)),
                Text(payrollDateTime(at), style: theme.textTheme.labelLarge),
              ],
            ),
        ],
      ),
    );
  }
}

// ── Money insights ──────────────────────────────────────────────────────────

/// Where the money went: how much of gross reaches employees, how much of
/// that has been paid and how many people are paid in full; each site's net
/// pay with the paid part filled in; and how many people fall in each
/// take-home band.
class _MoneyInsightsCard extends StatefulWidget {
  final double gross;
  final double net;
  final double paid;
  final int paidCount;
  final int employees;
  final bool inDisbursement;
  final List<PayrollRunLocationInsight> locations;
  final List<PayrollRunSalaryBand> bands;

  const _MoneyInsightsCard({
    required this.gross,
    required this.net,
    required this.paid,
    required this.paidCount,
    required this.employees,
    required this.inDisbursement,
    required this.locations,
    required this.bands,
  });

  @override
  State<_MoneyInsightsCard> createState() => _MoneyInsightsCardState();
}

class _MoneyInsightsCardState extends State<_MoneyInsightsCard> {
  static const int _locationsShown = 5;
  bool _allLocations = false;

  Widget _ring(
    ThemeData theme,
    Color color,
    String label,
    double share,
    String detail,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 3,
      children: [
        Row(
          children: [
            Expanded(child: Text(label, style: theme.textTheme.labelLarge)),
            Text(
              '${share.toStringAsFixed(1)}%',
              style: theme.textTheme.labelLarge?.copyWith(
                color: color,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(
            value: share / 100,
            minHeight: 6,
            color: color,
            backgroundColor: theme.dividerColor,
          ),
        ),
        Text(detail, style: theme.textTheme.labelLarge),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final w = widget;
    final rows = _allLocations
        ? w.locations
        : w.locations.take(_locationsShown).toList();
    final biggest = w.locations.fold<double>(
      1,
      (m, r) => r.net > m ? r.net : m,
    );
    final totalPeople = w.bands.fold<int>(0, (s, b) => s + b.headcount);
    final peak = w.bands.isEmpty
        ? null
        : w.bands.reduce((a, b) => b.headcount > a.headcount ? b : a);

    return PayrollRunSection(
      icon: Icons.pie_chart_outline_rounded,
      title: 'Where the money went',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          if (w.gross <= 0)
            Center(
              child: Text(
                'Nothing calculated yet.',
                style: theme.textTheme.labelLarge,
              ),
            )
          else ...[
            _ring(
              theme,
              Colors.indigo,
              'Reaches employees',
              payrollShare(w.net, w.gross),
              '${payrollCompactMoney(w.net)} of '
                  '${payrollCompactMoney(w.gross)}',
            ),
            if (w.inDisbursement) ...[
              _ring(
                theme,
                Colors.green,
                'Paid out',
                payrollShare(w.paid, w.net),
                '${payrollCompactMoney(w.paid)} of '
                    '${payrollCompactMoney(w.net)}',
              ),
              _ring(
                theme,
                Colors.amber.shade800,
                'People paid in full',
                payrollShare(w.paidCount, w.employees),
                '${w.paidCount} of ${w.employees}',
              ),
            ] else
              Text(
                'Payment figures appear once the run is approved.',
                style: theme.textTheme.labelLarge,
              ),
          ],
          if (w.locations.isNotEmpty) ...[
            Divider(height: 1, color: theme.dividerColor),
            Text(
              'NET PAY BY LOCATION${w.inDisbursement ? '  (green = paid)' : ''}',
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            for (final row in rows)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 3,
                children: [
                  Row(
                    spacing: 6,
                    children: [
                      Expanded(
                        child: Text(
                          row.name,
                          style: theme.textTheme.bodySmall,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        '${row.headcount}',
                        style: theme.textTheme.labelLarge,
                      ),
                      Text(
                        payrollCompactMoney(row.net),
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  FractionallySizedBox(
                    widthFactor: (row.net / biggest).clamp(0.02, 1).toDouble(),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: LinearProgressIndicator(
                        value: w.inDisbursement
                            ? payrollShare(row.paid, row.net) / 100
                            : 1,
                        minHeight: 6,
                        color: w.inDisbursement
                            ? Colors.green
                            : AppTheme.primaryColor,
                        backgroundColor: AppTheme.primaryColor.withAlpha(50),
                      ),
                    ),
                  ),
                ],
              ),
            if (w.locations.length > _locationsShown)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () =>
                      setState(() => _allLocations = !_allLocations),
                  child: Text(
                    _allLocations
                        ? 'Show fewer'
                        : 'Show all ${w.locations.length}',
                  ),
                ),
              ),
          ],
          if (totalPeople > 0 && peak != null) ...[
            Divider(height: 1, color: theme.dividerColor),
            Text(
              'TAKE-HOME SPREAD',
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              'Most take home ${peak.label} — '
              '${(peak.headcount / totalPeople * 100).round()}% of '
              '$totalPeople people.',
              style: theme.textTheme.labelLarge,
            ),
            AppBarChart(
              height: 180,
              fallbackColor: Colors.indigo.shade200,
              showValueLabels: true,
              valueFormatter: (v) => v.toStringAsFixed(0),
              data: [
                for (final band in w.bands)
                  ChartDataPoint(
                    name: band.label,
                    value: band.headcount.toDouble(),
                    color: identical(band, peak) ? Colors.indigo : null,
                  ),
              ],
              tooltipData: {
                for (final band in w.bands)
                  band.label: {
                    'People': band.headcount,
                    'Net': payrollMoney(band.net),
                  },
              },
            ),
          ],
        ],
      ),
    );
  }
}
