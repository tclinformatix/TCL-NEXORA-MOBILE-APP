import 'package:nexora/theme/readable_accent.dart';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../models/payroll_breakdown_models.dart';
import '../../../models/salaryAdvance/emergency_advance_payout_models.dart';
import '../../../models/salaryAdvance/my_early_payout_models.dart'
    show MyEarlyPayoutActorModel;
import '../../../theme/app_theme.dart';
import '../../../widgets/cards/info_card.dart';
import '../../../widgets/cards/outlined_cards.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/text_item_display_widgets.dart';
import '../../../widgets/sections/payroll_breakdown_view.dart'
    show PayrollBreakdownView, formatPayrollAmount;
import 'my_early_payout_widgets.dart' show formatEarlyPayoutDateTime;
import '../../../utils/date_formats.dart';

// Building blocks of the Emergency Advance & Early Payouts feature: colours and
// icons, the list card, the empty state, the create form's employee side panels
// and the two "what can be paid" cards (payroll / advance headroom), and the
// details page's step path and activity trail.

/// "14 Oct 2026", or an em dash for no date.
String formatEmergencyAdvanceDate(DateTime? date) =>
    date == null ? '—' : dateFormat('dd MMM yyyy').format(date.toLocal());

Color emergencyAdvanceStatusColor(String status) => switch (status) {
  EmergencyAdvanceStatus.unresolved => Colors.orange,
  EmergencyAdvanceStatus.inProgress => Colors.blue,
  EmergencyAdvanceStatus.resolved => Colors.green,
  _ => Colors.grey,
};

Color emergencyAdvanceRouteColor(String? route) => switch (route) {
  EmergencyAdvanceRoute.payroll => Colors.green,
  EmergencyAdvanceRoute.advance => Colors.indigo,
  _ => Colors.grey,
};

IconData emergencyAdvanceRouteIcon(String? route) => switch (route) {
  EmergencyAdvanceRoute.payroll => Icons.account_balance_wallet_outlined,
  EmergencyAdvanceRoute.advance => Icons.request_quote_outlined,
  _ => Icons.alt_route_rounded,
};

/// The colour of a next step: green to pay, indigo to raise an advance, blue to
/// submit it, cyan while it waits, red when blocked.
Color emergencyAdvanceNextActionColor(String key) => switch (key) {
  EmergencyAdvanceNextAction.payFromPayroll => Colors.green,
  EmergencyAdvanceNextAction.startAdvance => Colors.indigo,
  EmergencyAdvanceNextAction.submitAdvance => Colors.blue,
  EmergencyAdvanceNextAction.awaitApproval => Colors.cyan,
  EmergencyAdvanceNextAction.disburseAdvance => Colors.green,
  EmergencyAdvanceNextAction.convertAdvance => Colors.teal,
  EmergencyAdvanceNextAction.blocked => Colors.red,
  _ => Colors.grey,
};

IconData emergencyAdvanceNextActionIcon(String key) => switch (key) {
  EmergencyAdvanceNextAction.payFromPayroll => Icons.payments_outlined,
  EmergencyAdvanceNextAction.startAdvance => Icons.request_quote_outlined,
  EmergencyAdvanceNextAction.submitAdvance => Icons.send_rounded,
  EmergencyAdvanceNextAction.awaitApproval => Icons.hourglass_top_rounded,
  EmergencyAdvanceNextAction.disburseAdvance => Icons.price_check_rounded,
  EmergencyAdvanceNextAction.convertAdvance => Icons.swap_horiz_rounded,
  EmergencyAdvanceNextAction.blocked => Icons.block_rounded,
  _ => Icons.check_circle_outline_rounded,
};

/// "Tanvir Ahmed (TCL10001)", or an em dash when nobody is recorded (a record
/// that was never resolved has no resolver).
String emergencyAdvanceActorLabel(MyEarlyPayoutActorModel? actor) {
  if (actor == null || actor.fullName.isEmpty) return '—';
  return actor.employeeId.isEmpty
      ? actor.fullName
      : '${actor.fullName} (${actor.employeeId})';
}

/// The record's next step as a soft chip in the colour of the action.
///
/// With [onTap] it is a shortcut to that step (underlined, with its own ink),
/// and the tap does not reach the card around it.
class EmergencyAdvanceNextActionChip extends StatelessWidget {
  final EmergencyAdvanceNextActionInfo action;
  final VoidCallback? onTap;

  const EmergencyAdvanceNextActionChip({
    super.key,
    required this.action,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = readableAccent(
      context,
      emergencyAdvanceNextActionColor(action.key),
    );
    final textTheme = Theme.of(context).textTheme;
    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(8),
        ),
        color: color.withAlpha(40),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 4,
        children: [
          Icon(
            emergencyAdvanceNextActionIcon(action.key),
            size: 14,
            color: color,
          ),
          Flexible(
            child: Text(
              action.displayLabel,
              style: textTheme.labelLarge?.copyWith(
                color: color,
                fontWeight: FontWeight.bold,
                decoration: onTap == null ? null : TextDecoration.underline,
                decorationColor: color,
              ),
            ),
          ),
          if (onTap != null)
            Icon(Icons.chevron_right_rounded, size: 14, color: color),
        ],
      ),
    );
    final tap = onTap;
    if (tap == null) return chip;
    return Tooltip(
      message: '${action.displayLabel} now',
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: tap,
          customBorder: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(8),
          ),
          child: chip,
        ),
      ),
    );
  }
}

/// List card for one request: its status and next step, the employee, the pay
/// period and payroll position, the amount, which flow resolves it (and the
/// advance, once one is raised), and the reason.
///
/// Tapping opens the details page, where it is resolved; [onViewHistory] adds a
/// "View History" popup menu. With [onNextStep], a next step that is one of
/// [EmergencyAdvanceNextAction.shortcuts] becomes a tappable chip that hands
/// its key back (to open the record with that step's sheet open).
class EmergencyAdvancePayoutListCard extends StatelessWidget {
  final EmergencyAdvancePayoutListItem item;
  final Map<String, String>? statusLabels;
  final VoidCallback onTap;
  final VoidCallback? onViewHistory;
  final ValueChanged<String>? onNextStep;

  const EmergencyAdvancePayoutListCard({
    super.key,
    required this.item,
    required this.onTap,
    this.statusLabels,
    this.onViewHistory,
    this.onNextStep,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final hasActions = onViewHistory != null;
    final route = item.routeLabel;
    final nextStep = onNextStep;
    final nextKey = item.nextAction.key;
    final shortcut =
        nextStep != null &&
            EmergencyAdvanceNextAction.shortcuts.contains(nextKey)
        ? () => nextStep(nextKey)
        : null;
    return InkWell(
      onTap: onTap,
      child: Card(
        margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 0, 0, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(
                        top: 10,
                        right: hasActions ? 4 : 10,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 4,
                        children: [
                          SizedBox(
                            width: double.infinity,
                            child: Wrap(
                              spacing: 12,
                              runSpacing: 4,
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                SolidColorChip(
                                  label: item.statusLabel(statusLabels),
                                  color: emergencyAdvanceStatusColor(
                                    item.status,
                                  ),
                                  fontSize: textTheme.labelLarge?.fontSize,
                                ),
                                if (!item.nextAction.isResolved)
                                  EmergencyAdvanceNextActionChip(
                                    action: item.nextAction,
                                    onTap: shortcut,
                                  ),
                              ],
                            ),
                          ),
                          if (item.employeeName.isNotEmpty)
                            Text(
                              item.employeeId.isEmpty
                                  ? item.employeeName
                                  : '${item.employeeName} (${item.employeeId})',
                              style: textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                        ],
                      ),
                    ),
                  ),
                  if (hasActions)
                    PopupMenuButton<void>(
                      padding: EdgeInsets.zero,
                      itemBuilder: (context) => [
                        PopupMenuItem(
                          onTap: onViewHistory,
                          child: const Text('View History'),
                        ),
                      ],
                    ),
                ],
              ),
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(right: 10),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: ShapeDecoration(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  color: Colors.blueGrey.withAlpha(40),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Wrap(
                      spacing: 24,
                      runSpacing: 2,
                      children: [
                        TitleValueText(
                          title: 'Period:',
                          value: item.payPeriodName,
                          style: textTheme.labelLarge,
                        ),
                        TitleValueText(
                          title: 'Payroll:',
                          value: item.payrollLabel,
                          style: textTheme.labelLarge,
                        ),
                      ],
                    ),
                    TitleValueText(
                      title: 'Amount:',
                      value: formatPayrollAmount(item.amount),
                      style: textTheme.labelLarge,
                    ),
                    if (route != null)
                      TitleValueText(
                        title: item.isResolved ? 'Resolved Through:' : 'Via:',
                        value: item.salaryAdvanceId == null
                            ? route
                            : '$route (Advance #${item.salaryAdvanceId})',
                        style: textTheme.labelLarge,
                      ),
                    // Blank until money has gone out, so left off until then.
                    if (item.disbursementDate != null)
                      TitleValueText(
                        title: 'Disbursed:',
                        value: formatEmergencyAdvanceDate(
                          item.disbursementDate,
                        ),
                        style: textTheme.labelLarge,
                      ),
                    if (item.reason.isNotEmpty)
                      TitleValueText(
                        title: 'Reason:',
                        value: item.reason,
                        style: textTheme.labelLarge,
                        maxLines: 2,
                        textOverflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: Text(
                  'Created ${formatEarlyPayoutDateTime(item.createdAt)}',
                  style: textTheme.labelLarge,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The empty list: "No Results Found" when [filtered], otherwise the feature's
/// own empty state, with an optional [action] (create).
class EmergencyAdvanceEmptySliver extends StatelessWidget {
  final bool filtered;
  final Widget? action;

  const EmergencyAdvanceEmptySliver({
    super.key,
    required this.filtered,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              filtered ? Icons.search_off_rounded : Icons.emergency_outlined,
              size: 60,
            ),
            const SizedBox(height: 12),
            Text(
              filtered ? 'No Results Found' : 'No Emergency Advances',
              style: textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              filtered
                  ? 'Try adjusting your search or filters.'
                  : 'No emergency advances or early payouts have been recorded yet.',
              textAlign: TextAlign.center,
              style: textTheme.bodySmall,
            ),
            if (action != null && !filtered) ...[
              const SizedBox(height: 16),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}

/// The create form's two side panels, shown once an employee is picked: their
/// last salary payment and their last salary advance, plus any requests they
/// already have open. Either panel can be empty.
class EmergencyAdvanceContextPanels extends StatelessWidget {
  final EmergencyAdvanceEmployeeContext? employeeContext;
  final bool loading;
  final String? error;

  const EmergencyAdvanceContextPanels({
    super.key,
    required this.employeeContext,
    required this.loading,
    this.error,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    if (loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(child: CircularProgressIndicator.adaptive()),
      );
    }
    if (error != null) {
      return OutlinedErrorCard(
        icon: Icons.error_outline_rounded,
        message: error,
        isExpanded: true,
      );
    }
    final data = employeeContext;
    if (data == null) return const SizedBox.shrink();

    final salary = data.lastSalary;
    final advance = data.lastAdvance;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InfoCardDetailed(
          icon: Icons.account_balance_wallet_outlined,
          color: Colors.green,
          title: 'Last Salary Disbursement',
          fontSizeFactor: 0.95,
          rows: salary == null
              ? [_emptyNote(textTheme, 'No salary has been paid yet.')]
              : [
                  _row(
                    Icons.calendar_month_outlined,
                    'Pay Period',
                    salary.payPeriodName,
                  ),
                  _row(
                    Icons.event_repeat_rounded,
                    'Payroll Run',
                    salary.payrollRunName,
                  ),
                  _row(
                    Icons.payments_outlined,
                    'Net Salary',
                    formatPayrollAmount(salary.netSalary),
                  ),
                  _row(
                    Icons.check_circle_outline_rounded,
                    'Amount Paid',
                    formatPayrollAmount(salary.amountPaid),
                  ),
                  _row(
                    Icons.flag_outlined,
                    'Payment',
                    salary.paymentStatus.isEmpty ? '—' : salary.paymentStatus,
                  ),
                  _row(
                    Icons.event_available_outlined,
                    'Paid On',
                    formatEmergencyAdvanceDate(salary.paymentDate),
                  ),
                  _row(
                    Icons.account_balance_outlined,
                    'Method',
                    salary.paymentMethod ?? '—',
                  ),
                ],
        ),
        const SizedBox(height: 12),
        InfoCardDetailed(
          icon: Icons.request_quote_outlined,
          color: AppTheme.secondaryColor,
          title: 'Last Salary Advance',
          fontSizeFactor: 0.95,
          rows: advance == null
              ? [_emptyNote(textTheme, 'Never taken a salary advance.')]
              : [
                  _row(
                    Icons.payments_outlined,
                    'Amount',
                    formatPayrollAmount(advance.advanceAmount),
                  ),
                  _row(
                    Icons.event_outlined,
                    'Date',
                    formatEmergencyAdvanceDate(advance.advanceDate),
                  ),
                  _row(
                    Icons.flag_outlined,
                    'Status',
                    advance.statusDisplay.isEmpty
                        ? advance.status
                        : advance.statusDisplay,
                  ),
                  _row(
                    Icons.repeat_rounded,
                    'Recovery',
                    advance.isSinglePeriod
                        ? 'In full from ${advance.recoveryPeriodName ?? '—'}'
                        : '${advance.recoveryInstallments} × '
                              '${formatPayrollAmount(advance.installmentAmount)}'
                              '${advance.recoveryPeriodName == null ? '' : ' from ${advance.recoveryPeriodName}'}',
                  ),
                  _row(
                    Icons.done_all_rounded,
                    'Recovered',
                    formatPayrollAmount(advance.totalRecovered),
                  ),
                  _row(
                    Icons.hourglass_bottom_rounded,
                    'Remaining',
                    formatPayrollAmount(advance.remainingBalance),
                  ),
                ],
        ),
        if (data.openRecords.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            'Still open for this employee: ${data.openRecords.map((entry) => '${entry.payPeriodName} (${formatPayrollAmount(entry.amount)}, ${entry.statusLabel.toLowerCase()})').join(', ')}',
            style: textTheme.labelLarge,
          ),
        ],
      ],
    );
  }

  static Widget _row(IconData icon, String label, String value) =>
      InfoRow(icon: icon, label: label, value: value.isEmpty ? '—' : value);

  static Widget _emptyNote(TextTheme textTheme, String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Text(
      text,
      style: textTheme.labelLarge?.copyWith(fontStyle: FontStyle.italic),
    ),
  );
}

// ── What can be paid ──────────────────────────────────────────────────────────

/// A tinted card with a small caption, a big figure and a line under it — the
/// head of both "what can be paid" cards.
class _FigureHeader extends StatelessWidget {
  final Color color;
  final String caption;
  final String figure;
  final bool figureIsProblem;
  final Widget footer;

  const _FigureHeader({
    required this.color,
    required this.caption,
    required this.figure,
    required this.footer,
    this.figureIsProblem = false,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [color.withAlpha(30), Colors.blueGrey.withAlpha(40)],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 2,
        children: [
          Text(
            caption.toUpperCase(),
            style: textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w600,
              letterSpacing: 0.6,
            ),
          ),
          Text(
            figure,
            style: textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
              color: figureIsProblem ? Colors.red : color,
            ),
          ),
          footer,
        ],
      ),
    );
  }
}

class _LedgerRow extends StatelessWidget {
  final String label;
  final String value;
  final bool strong;

  const _LedgerRow({
    required this.label,
    required this.value,
    this.strong = false,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Expanded(child: Text(label, style: textTheme.labelLarge)),
          Text(
            value,
            style: textTheme.labelLarge?.copyWith(
              fontWeight: strong ? FontWeight.bold : null,
            ),
          ),
        ],
      ),
    );
  }
}

/// Beside the create form when the employee's payroll for the period is
/// approved: the salary is already computed, so the request will be paid from
/// it. Shows what is left to pay, which is also the most that can be asked for,
/// and goes red when [amount] is over it.
class EmergencyAdvancePayableCard extends StatelessWidget {
  final EmergencyAdvancePayrollSnapshot payroll;
  final String periodName;
  final double amount;
  final List<String> warnings;

  const EmergencyAdvancePayableCard({
    super.key,
    required this.payroll,
    required this.periodName,
    required this.amount,
    this.warnings = const [],
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final outstanding = payroll.outstanding ?? 0;
    final over = amount > outstanding;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        _FigureHeader(
          color: Colors.green,
          caption: 'Payable from payroll',
          figure: formatPayrollAmount(outstanding),
          figureIsProblem: over,
          footer: Text(
            '${payroll.runName ?? 'Payroll'} is approved for $periodName',
            style: textTheme.labelLarge,
          ),
        ),
        _LedgerRow(
          label: 'Net salary',
          value: formatPayrollAmount(payroll.netSalary ?? 0),
        ),
        _LedgerRow(
          label: 'Already paid',
          value: formatPayrollAmount(payroll.amountPaid ?? 0),
        ),
        _LedgerRow(
          label: 'Left to pay',
          value: formatPayrollAmount(outstanding),
          strong: true,
        ),
        const OutlinedInfoCard(
          icon: Icons.alt_route_rounded,
          isExpanded: true,
          message:
              'Nothing is paid now. Whoever resolves the request pays it '
              'through payroll disbursement — the same voucher and payslip as '
              'a normal salary payment.',
        ),
        for (final warning in warnings)
          OutlinedInfoCard(
            icon: Icons.warning_amber_rounded,
            color: Colors.orange,
            isExpanded: true,
            message: warning,
          ),
      ],
    );
  }
}

/// One advance limit as a slim meter: what is already committed, the request,
/// and anything over the limit.
class _CapMeter extends StatelessWidget {
  final String label;
  final double limit;
  final double committed;
  final double request;
  final bool limiting;

  const _CapMeter({
    required this.label,
    required this.limit,
    required this.committed,
    required this.request,
    required this.limiting,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scale = math.max(math.max(limit, committed + request), 1.0);
    final left = math.max(0.0, limit - committed);
    final fitting = math.min(request, left);
    final overflow = math.max(0.0, request - left);
    final over = committed + request > limit;

    Widget segment(double value, Color color) => Expanded(
      // Flex needs an int; per-mille keeps the proportions without a unit.
      flex: math.max((value / scale * 1000).round(), 0),
      child: ColoredBox(color: color, child: const SizedBox(height: 8)),
    );

    final filled = committed + fitting + overflow;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        Row(
          spacing: 6,
          children: [
            Expanded(
              child: Text(
                limiting ? '$label · limit' : label,
                style: textTheme.labelLarge?.copyWith(
                  fontWeight: limiting ? FontWeight.bold : null,
                ),
              ),
            ),
            Text(
              over
                  ? '${formatPayrollAmount(overflow)} over'
                  : '${formatPayrollAmount(math.max(0.0, left - request))} left',
              style: textTheme.labelLarge?.copyWith(
                color: over ? Colors.red : null,
                fontWeight: over ? FontWeight.bold : null,
              ),
            ),
          ],
        ),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: ColoredBox(
            color: Colors.green.withAlpha(50),
            child: Row(
              children: [
                if (committed > 0) segment(committed, Colors.blueGrey),
                if (fitting > 0) segment(fitting, AppTheme.primaryColor),
                if (overflow > 0) segment(overflow, Colors.red),
                // The unfilled remainder of the track.
                Expanded(
                  flex: math.max(((scale - filled) / scale * 1000).round(), 0),
                  child: const SizedBox(height: 8),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// How much salary advance the employee may still take against the pay period —
/// beside the create form and in the raise-advance sheet.
///
/// An advance is repaid in full from one period's salary, so two limits apply:
/// the other advances repaid from that period plus this request may not exceed
/// the basic salary, and this request plus the other advances recovering from
/// the same salary may not exceed what that salary is projected to pay. The card
/// leads with the answer, draws each limit as a meter that fills as [amount] is
/// typed, and lists what the payroll engine assumed (teal) and what it warns
/// about (amber). [evaluation] without figures (the period cannot take an
/// advance) shows its reason instead.
///
/// "See the projected payslip" opens the payslip the figures came from under the
/// card and scrolls it into view, as the web form does. It is the same
/// [PayrollBreakdownView] an early payout's details show, marked as an estimate.
/// A parent that rebuilds the card from scratch (the form swaps it for a
/// spinner while it re-projects) keeps the payslip open through
/// [initiallyShowPayslip] / [onShowPayslipChanged].
///
/// Shared by the emergency flow and the Salary Advance Management form, whose
/// HR-only loan installment choices show up in the ledger as `loan: a → b`.
class EmergencyAdvanceHeadroomCard extends StatefulWidget {
  final EmergencyAdvanceHeadroomEvaluation? evaluation;
  final String periodName;
  final double amount;
  final bool initiallyShowPayslip;
  final ValueChanged<bool>? onShowPayslipChanged;

  const EmergencyAdvanceHeadroomCard({
    super.key,
    required this.evaluation,
    required this.periodName,
    required this.amount,
    this.initiallyShowPayslip = false,
    this.onShowPayslipChanged,
  });

  @override
  State<EmergencyAdvanceHeadroomCard> createState() =>
      _EmergencyAdvanceHeadroomCardState();
}

class _EmergencyAdvanceHeadroomCardState
    extends State<EmergencyAdvanceHeadroomCard> {
  final _payslipKey = GlobalKey();
  late bool _showPayslip = widget.initiallyShowPayslip;

  String get periodName => widget.periodName;

  void _setShowPayslip(bool show) {
    setState(() => _showPayslip = show);
    widget.onShowPayslipChanged?.call(show);
    if (!show) return;
    // The payslip lands under the fold of the modal: bring it into view once it
    // has been laid out.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _payslipKey.currentContext;
      if (!mounted || target == null) return;
      Scrollable.ensureVisible(
        target,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.evaluation;
    if (data == null) return const SizedBox.shrink();
    final figures = data.figures;
    if (figures == null) {
      return OutlinedErrorCard(
        icon: Icons.lock_outline_rounded,
        title: data.isBlocked
            ? 'No advance is possible for this period'
            : data.isEarlyPayout
            ? 'Payroll for this period is already approved'
            : 'This period cannot take an advance',
        message: data.reason,
        isExpanded: true,
      );
    }

    final textTheme = Theme.of(context).textTheme;
    final request = math.max(0.0, widget.amount);
    final max = figures.maxRequestable;
    final over = request > max;
    final netBinding = figures.isNetBinding;
    final breakdown = data.breakdown;
    final card = Container(
      decoration: ShapeDecoration(
        shape: RoundedRectangleBorder(
          side: BorderSide(color: Theme.of(context).dividerColor.withAlpha(60)),
          borderRadius: BorderRadius.circular(14),
        ),
      ),
      child: ClipRSuperellipse(
        borderRadius: BorderRadius.circular(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _FigureHeader(
              color: Colors.green,
              caption: request > 0 ? 'Still available' : 'You can request',
              figure: formatPayrollAmount(over ? 0 : max - request),
              figureIsProblem: max <= 0 || over,
              footer: Text(
                'Repaid in full from $periodName · limited by '
                '${netBinding ? 'net pay' : 'basic salary'}',
                style: textTheme.labelLarge,
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _CapMeter(
                    label: 'Basic salary',
                    limit: figures.basicCap,
                    committed: figures.samePeriodAdvances,
                    request: request,
                    limiting: !netBinding,
                  ),
                  const SizedBox(height: 12),
                  _CapMeter(
                    label: 'Projected net pay',
                    limit: figures.projectedNet,
                    committed: figures.pendingSamePeriodAdvances,
                    request: request,
                    limiting: netBinding,
                  ),
                  const SizedBox(height: 12),
                  Column(
                    spacing: 4,
                    children: [
                      _LedgerRow(
                        label: 'Basic salary',
                        value: formatPayrollAmount(figures.basicCap),
                      ),
                      _LedgerRow(
                        label: 'Other advances repaid from $periodName',
                        value: formatPayrollAmount(figures.samePeriodAdvances),
                      ),
                      _LedgerRow(
                        label: 'Projected net pay for $periodName',
                        value: formatPayrollAmount(figures.projectedNet),
                      ),
                      if (figures.pendingSamePeriodAdvances > 0)
                        _LedgerRow(
                          label: 'Other advances recovering from it',
                          value: formatPayrollAmount(
                            figures.pendingSamePeriodAdvances,
                          ),
                        ),
                      for (final loan in figures.adjustedLoans)
                        _LedgerRow(
                          label: '${loan.name}: installment adjusted by HR',
                          value:
                              '${formatPayrollAmount(loan.scheduledAmount)} → '
                              '${formatPayrollAmount(loan.adjustedAmount!)}',
                        ),
                      if (figures.skippedOutstanding > 0)
                        _LedgerRow(
                          label: 'Outstanding not counted in this limit',
                          value: formatPayrollAmount(
                            figures.skippedOutstanding,
                          ),
                        ),
                      if (figures.carriedForward > 0)
                        _LedgerRow(
                          label: 'Carried forward from earlier periods',
                          value: formatPayrollAmount(figures.carriedForward),
                        ),
                      _LedgerRow(
                        label: 'Most that can be advanced',
                        value: formatPayrollAmount(max),
                        strong: true,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  for (final note in data.assumptions)
                    OutlinedInfoCard(
                      icon: Icons.info_outline_rounded,
                      iconSize: textTheme.bodySmall?.fontSize,
                      color: Colors.teal,
                      message: note.message,
                      isExpanded: true,
                      visualDensity: VisualDensity.compact,
                    ),
                  for (final note in data.warnings)
                    OutlinedInfoCard(
                      icon: Icons.warning_amber_rounded,
                      iconSize: textTheme.bodySmall?.fontSize,
                      color: Theme.of(context).brightness == Brightness.light
                          ? Colors.amber.shade800
                          : Colors.amber,
                      message: note.message,
                      isExpanded: true,
                      visualDensity: VisualDensity.compact,
                    ),
                  if (breakdown != null) ...[
                    const SizedBox(height: 8),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton.icon(
                        onPressed: () => _setShowPayslip(!_showPayslip),
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                        ),
                        icon: Icon(
                          _showPayslip
                              ? Icons.keyboard_arrow_up_rounded
                              : Icons.description_outlined,
                          size: textTheme.bodyMedium?.fontSize,
                        ),
                        label: Text(
                          _showPayslip
                              ? 'Hide projected payslip'
                              : 'See the projected payslip',
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
    if (!_showPayslip || breakdown == null) return card;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        card,
        _ProjectedPayslipSection(
          key: _payslipKey,
          breakdown: breakdown,
          periodName: periodName,
          onClose: () => _setShowPayslip(false),
        ),
      ],
    );
  }
}

/// The projected payslip opened under the headroom card: the same ledger an
/// early payout's details show, marked as an estimate.
class _ProjectedPayslipSection extends StatelessWidget {
  final PayrollBreakdownModel breakdown;
  final String periodName;
  final VoidCallback onClose;

  const _ProjectedPayslipSection({
    super.key,
    required this.breakdown,
    required this.periodName,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: Theme.of(context).dividerColor.withAlpha(60)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Row(
            spacing: 8,
            children: [
              const Icon(
                Icons.description_outlined,
                color: AppTheme.primaryColor,
              ),
              Expanded(
                child: Text(
                  periodName.isEmpty
                      ? 'How the net pay was projected'
                      : "How $periodName's net pay was projected",
                  style: TextStyle(
                    fontSize: textTheme.bodySmall?.fontSize,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              IconButton(
                onPressed: onClose,
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
                icon: const Icon(Icons.close_rounded, size: 18),
                tooltip: 'Close',
              ),
            ],
          ),
          PayrollBreakdownView(
            breakdown: breakdown,
            payPeriodName: periodName,
            title: 'Projected payslip',
            projected: true,
          ),
        ],
      ),
    );
  }
}

// ── Details: the path and the trail ───────────────────────────────────────────

/// The path the request is on, from the server's `resolution.steps`: Recorded →
/// Payroll approved → Paid, or Recorded → Advance raised → Submitted → Approved
/// → Disbursed. A vertical list, since five steps side by side don't fit a phone.
class EmergencyAdvanceStepper extends StatelessWidget {
  final List<EmergencyAdvanceStep> steps;

  const EmergencyAdvanceStepper({super.key, required this.steps});

  static Color _color(String state) => switch (state) {
    EmergencyAdvanceStepState.done => Colors.green,
    EmergencyAdvanceStepState.current => AppTheme.primaryColor,
    EmergencyAdvanceStepState.failed => Colors.red,
    _ => Colors.grey,
  };

  static IconData _icon(String state) => switch (state) {
    EmergencyAdvanceStepState.done => Icons.check_rounded,
    EmergencyAdvanceStepState.current => Icons.more_horiz_rounded,
    EmergencyAdvanceStepState.failed => Icons.close_rounded,
    _ => Icons.circle_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      children: [
        for (var i = 0; i < steps.length; i++)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10,
              children: [
                SizedBox(
                  width: 28,
                  child: Column(
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color:
                              steps[i].state ==
                                      EmergencyAdvanceStepState.done ||
                                  steps[i].state ==
                                      EmergencyAdvanceStepState.failed ||
                                  steps[i].state ==
                                      EmergencyAdvanceStepState.current
                              ? _color(steps[i].state)
                              : null,
                          border: Border.all(
                            color: _color(steps[i].state),
                            width: 2,
                          ),
                        ),
                        child: Icon(
                          _icon(steps[i].state),
                          size: 16,
                          color:
                              steps[i].state == EmergencyAdvanceStepState.todo
                              ? _color(steps[i].state)
                              : Colors.white,
                        ),
                      ),
                      if (i < steps.length - 1)
                        Expanded(
                          child: VerticalDivider(
                            width: 2,
                            thickness: 2,
                            color:
                                steps[i].state == EmergencyAdvanceStepState.done
                                ? Colors.green
                                : Colors.grey.withAlpha(90),
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      bottom: i < steps.length - 1 ? 12 : 0,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          steps[i].label,
                          style: textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.bold,
                            color:
                                steps[i].state == EmergencyAdvanceStepState.todo
                                ? Colors.grey
                                : null,
                          ),
                        ),
                        Text(_caption(steps[i]), style: textTheme.labelMedium),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  static String _caption(EmergencyAdvanceStep step) {
    final what =
        step.note ??
        (step.at != null
            ? formatEarlyPayoutDateTime(step.at)
            : step.state == EmergencyAdvanceStepState.current
            ? 'Next'
            : '');
    final by = step.by == null ? '' : ' · ${step.by}';
    final text = '$what$by'.trim();
    return text.isEmpty ? ' ' : text;
  }
}

IconData _eventIcon(String event) => switch (event) {
  'CREATED' => Icons.note_add_outlined,
  'EDITED' => Icons.edit_outlined,
  'PAYROLL_PAID' => Icons.account_balance_wallet_outlined,
  'PAYROLL_REVERSED' => Icons.undo_rounded,
  'ADVANCE_CREATED' => Icons.request_quote_outlined,
  'ADVANCE_SUBMITTED' => Icons.send_rounded,
  'ADVANCE_APPROVED' => Icons.verified_outlined,
  'ADVANCE_REJECTED' => Icons.cancel_outlined,
  'ADVANCE_DISBURSED' => Icons.price_check_rounded,
  'ADVANCE_VOIDED' => Icons.undo_rounded,
  'ADVANCE_RECOVERED' => Icons.done_all_rounded,
  'ADVANCE_UPDATED' => Icons.refresh_rounded,
  'ADVANCE_REMOVED' => Icons.delete_outline_rounded,
  'RESOLVED' => Icons.check_circle_outline_rounded,
  'AUTO_RESOLVED' => Icons.auto_fix_high_rounded,
  'REOPENED' => Icons.restart_alt_rounded,
  'MIGRATED' => Icons.archive_outlined,
  _ => Icons.circle_outlined,
};

Color _eventColor(String event) => switch (event) {
  'CREATED' || 'ADVANCE_CREATED' => AppTheme.primaryColor,
  'PAYROLL_PAID' ||
  'ADVANCE_APPROVED' ||
  'ADVANCE_DISBURSED' ||
  'ADVANCE_RECOVERED' ||
  'RESOLVED' ||
  'AUTO_RESOLVED' => Colors.green,
  'PAYROLL_REVERSED' || 'ADVANCE_REJECTED' || 'ADVANCE_REMOVED' => Colors.red,
  'ADVANCE_VOIDED' || 'REOPENED' => Colors.orange,
  'ADVANCE_SUBMITTED' => Colors.blue,
  _ => Colors.blueGrey,
};

/// How the request got where it is, newest first — each line written by the flow
/// that took the step.
class EmergencyAdvanceTimeline extends StatelessWidget {
  final List<EmergencyAdvanceEvent> events;

  const EmergencyAdvanceTimeline({super.key, required this.events});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    if (events.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(
          'Nothing has happened yet.',
          style: textTheme.labelLarge?.copyWith(fontStyle: FontStyle.italic),
        ),
      );
    }
    return Column(
      children: [
        for (var i = 0; i < events.length; i++)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10,
              children: [
                SizedBox(
                  width: 28,
                  child: Column(
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _eventColor(events[i].event).withAlpha(40),
                        ),
                        child: Icon(
                          _eventIcon(events[i].event),
                          size: 15,
                          color: _eventColor(events[i].event),
                        ),
                      ),
                      if (i < events.length - 1)
                        Expanded(
                          child: VerticalDivider(
                            width: 2,
                            thickness: 1.5,
                            color: Colors.grey.withAlpha(90),
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      bottom: i < events.length - 1 ? 12 : 0,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          events[i].eventDisplay.isEmpty
                              ? events[i].event
                              : events[i].eventDisplay,
                          style: textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          formatEarlyPayoutDateTime(events[i].createdAt),
                          style: textTheme.labelMedium,
                        ),
                        if (events[i].message.isNotEmpty)
                          Text(events[i].message, style: textTheme.labelLarge),
                        if (events[i].actor != null)
                          Text(
                            'by ${events[i].actor}',
                            style: textTheme.labelMedium,
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
