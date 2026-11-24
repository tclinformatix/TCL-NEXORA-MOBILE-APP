import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../models/salaryAdvance/emergency_advance_payout_models.dart';
import '../../../models/salaryAdvance/salary_advance_details_models.dart';
import '../../../utils/common_primitives.dart';
import '../../../utils/input_formatting.dart';
import '../../../widgets/cards/outlined_cards.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/sections/payroll_breakdown_view.dart'
    show formatPayrollAmount;
import 'emergency_advance_payout_widgets.dart'
    show EmergencyAdvanceHeadroomCard;

// The pieces of the Salary Advance Management form that depend on the advance
// headroom (`advance-headroom/`): the card that says how much can be taken, the
// amount field that knows the limit, and HR's loan installment choices. The
// form itself (`modals/salary_advance_form_modal.dart`) only wires them up.

const _amountPrefix = Padding(
  padding: EdgeInsets.only(right: 4),
  child: Text('৳'),
);

/// Whether [amount] is over the headroom's [maxRequestable] (null = unknown yet,
/// so nothing is over). The server floors the limit to a whole unit, so a plain
/// comparison is exact.
bool exceedsAdvanceLimit(double amount, double? maxRequestable) =>
    maxRequestable != null && amount > maxRequestable;

// ── Payroll already approved ─────────────────────────────────────────────────

/// Shown in place of the limit when the chosen period's payroll is already
/// approved: no advance can be raised against it, so an early payout is the way.
/// [subject] is whose payroll it is ("This employee's" for HR, "Your" for the
/// employee); [onRequestEarlyPayout] is null when there is no run to raise it
/// against, which hides the button. Shared by both advance forms so they look
/// the same.
class AdvancePayrollApprovedCard extends StatelessWidget {
  final String periodName;
  final String subject;
  final VoidCallback? onRequestEarlyPayout;

  const AdvancePayrollApprovedCard({
    super.key,
    required this.periodName,
    required this.subject,
    this.onRequestEarlyPayout,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final name = periodName.isEmpty ? 'this period' : periodName;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        color: Colors.amber.withAlpha(40),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Row(
            spacing: 6,
            children: [
              const Icon(
                Icons.account_balance_wallet_outlined,
                color: Colors.amber,
              ),
              Expanded(child: Text('$name is already approved')),
            ],
          ),
          Text(
            "$subject payroll for $name is already approved, so an advance "
            "can't be raised against it. Request an early payout instead, or "
            "choose a later recovery period.",
            style: textTheme.labelLarge,
          ),
          Wrap(
            spacing: 6,
            runSpacing: 2,
            children: [
              OutlinedChip(
                label: 'Salary Advance',
                labelStyle: textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                  decoration: TextDecoration.lineThrough,
                  color: Colors.grey,
                ),
                color: Colors.grey,
              ),
              const Icon(Icons.arrow_right_alt, color: Colors.grey),
              OutlinedChip(
                label: 'Early Payout',
                fontSize: textTheme.labelLarge?.fontSize,
                color: Colors.amber,
              ),
            ],
          ),
          if (onRequestEarlyPayout != null)
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: ElevatedButton.icon(
                onPressed: onRequestEarlyPayout,
                icon: const Icon(Icons.open_in_new_rounded, size: 16),
                label: const Text('Request Early Payout'),
                style: ElevatedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  backgroundColor: Colors.orange,
                  foregroundColor: Colors.white,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ── Headroom card ────────────────────────────────────────────────────────────

/// The headroom's loading / failure / answer, in the one slot the form gives it.
/// The answer is the same card the Emergency Advance form uses.
///
/// The form re-projects (and shows a spinner in this slot) every time HR changes
/// a loan installment, which is when the projected payslip is worth watching, so
/// whether it is open is remembered here rather than in the card that comes and
/// goes.
class SalaryAdvanceHeadroomPanel extends StatefulWidget {
  final DataUiStatus status;
  final String? error;
  final EmergencyAdvanceHeadroomEvaluation? evaluation;
  final String periodName;

  /// What is typed in the amount field, so the meters fill as it is entered.
  final double amount;
  final VoidCallback onRetry;

  const SalaryAdvanceHeadroomPanel({
    super.key,
    required this.status,
    required this.error,
    required this.evaluation,
    required this.periodName,
    required this.amount,
    required this.onRetry,
  });

  @override
  State<SalaryAdvanceHeadroomPanel> createState() =>
      _SalaryAdvanceHeadroomPanelState();
}

class _SalaryAdvanceHeadroomPanelState
    extends State<SalaryAdvanceHeadroomPanel> {
  bool _showPayslip = false;

  @override
  Widget build(BuildContext context) {
    final status = widget.status;
    switch (status) {
      case DataUiStatus.initial:
      case DataUiStatus.loading:
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 12,
            children: [
              const SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              Flexible(
                child: Text(
                  'Working out how much can be advanced…',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ),
            ],
          ),
        );
      case DataUiStatus.error:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            OutlinedErrorCard(
              icon: Icons.error_outline_rounded,
              title: 'Could not work out the advance limit',
              message: widget.error,
              isExpanded: true,
            ),
            TextButton.icon(
              onPressed: widget.onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry'),
            ),
          ],
        );
      case DataUiStatus.empty:
      case DataUiStatus.loaded:
        return EmergencyAdvanceHeadroomCard(
          evaluation: widget.evaluation,
          periodName: widget.periodName,
          amount: widget.amount,
          initiallyShowPayslip: _showPayslip,
          // Remembered, not rebuilt: the card already shows its own state.
          onShowPayslipChanged: (show) => _showPayslip = show,
        );
    }
  }
}

// ── Amount ───────────────────────────────────────────────────────────────────

/// The amount of an advance (or of an emergency request), aware of the limit for
/// the chosen period.
///
/// Once [maxRequestable] is known the field gains a slider over 0 → limit and
/// quick picks (25 / 50 / 75 % / Max), so the usual answer is one tap rather
/// than typing and checking. Typing stays the precise route; an amount above the
/// limit is marked here, before the server would refuse it.
class AdvanceAmountField extends StatelessWidget {
  final TextEditingController controller;

  /// The headroom's `max_requestable`; null while it is unknown.
  final double? maxRequestable;

  /// The tighter limit is the projected net pay rather than the basic salary.
  final bool netBinding;

  /// Off while the period can't take an advance at all.
  final bool enabled;
  final String label;

  /// Replaces the "limited by…" message when the limit is not an advance cap
  /// (what is left of an approved salary, say).
  final String? capMessage;

  /// The limit is a prediction rather than a ceiling (an emergency record may go
  /// above it once confirmed): an amount over it is not marked as an error here,
  /// the form around the field asks for the confirmation.
  final bool allowOver;

  static const _quickPicks = [25, 50, 75, 100];

  const AdvanceAmountField({
    super.key,
    required this.controller,
    required this.maxRequestable,
    this.netBinding = false,
    this.enabled = true,
    this.label = 'Advance Amount',
    this.capMessage,
    this.allowOver = false,
  });

  /// A slider step that keeps the handle useful at any limit.
  static double _stepFor(double max) => max >= 10000
      ? 100
      : max >= 1000
      ? 10
      : 1;

  static double _targetFor(int pct, double max) =>
      pct == 100 ? max : (max * pct / 100).floorToDouble();

  void _set(double value) {
    // A limit with cents (what is left of a salary) must be reachable exactly.
    final text = value == value.roundToDouble()
        ? value.toStringAsFixed(0)
        : value.toStringAsFixed(2);
    controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  @override
  Widget build(BuildContext context) {
    final max = maxRequestable;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final amount = double.tryParse(controller.text.trim()) ?? 0;
        final over = exceedsAdvanceLimit(amount, max);
        final textTheme = Theme.of(context).textTheme;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            CustomTextFormField(
              label: label,
              isRequired: true,
              enabled: enabled,
              controller: controller,
              hint: 'e.g. 40000',
              prefix: _amountPrefix,
              textInputType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [InputFormatting.toDecimalPlaces()],
              labelTrailing: max == null
                  ? null
                  : Text(
                      'up to ${formatPayrollAmount(max)}',
                      style: textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
              errorText: over && !allowOver
                  ? capMessage ??
                        'Up to ${formatPayrollAmount(max!)} — limited by '
                            '${netBinding ? 'projected net pay' : 'basic salary'}.'
                  : null,
            ),
            if (max != null && max > 0 && enabled) ...[
              Slider(
                min: 0,
                max: max,
                value: math.min(amount, max),
                onChanged: (value) {
                  final step = _stepFor(max);
                  // A limit that isn't a multiple of the step is still
                  // reachable at the far end.
                  _set(
                    value > max - step ? max : (value / step).round() * step,
                  );
                },
              ),
              Wrap(
                spacing: 8,
                children: [
                  for (final pct in _quickPicks)
                    ChoiceChip(
                      label: Text(pct == 100 ? 'Max' : '$pct%'),
                      tooltip: formatPayrollAmount(_targetFor(pct, max)),
                      selected: amount > 0 && amount == _targetFor(pct, max),
                      onSelected: (_) => _set(_targetFor(pct, max)),
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                    ),
                ],
              ),
            ],
          ],
        );
      },
    );
  }
}

// ── Loan installments (HR only) ──────────────────────────────────────────────

enum LoanInstallmentMode { scheduled, skip, custom }

/// What HR chose for one loan's installment in the recovery period. A loan with
/// no choice is taken as scheduled.
class LoanInstallmentChoice {
  final LoanInstallmentMode mode;

  /// The typed amount; only meaningful for [LoanInstallmentMode.custom].
  final String amount;

  const LoanInstallmentChoice(this.mode, [this.amount = '']);
}

/// Editor state → the `[{loan, amount}]` the API takes (`0` = skip). A custom
/// choice with no amount yet is ignored, and the list is ordered by loan so the
/// same choices always produce the same request.
List<Map<String, dynamic>> loanAdjustmentsPayload(
  Map<int, LoanInstallmentChoice> choices,
) {
  final rows = <Map<String, dynamic>>[];
  for (final entry in choices.entries) {
    final choice = entry.value;
    switch (choice.mode) {
      case LoanInstallmentMode.skip:
        rows.add({'loan': entry.key, 'amount': 0});
      case LoanInstallmentMode.custom:
        final amount = double.tryParse(choice.amount.trim());
        if (amount != null) rows.add({'loan': entry.key, 'amount': amount});
      case LoanInstallmentMode.scheduled:
        break;
    }
  }
  rows.sort((a, b) => (a['loan'] as int).compareTo(b['loan'] as int));
  return rows;
}

/// An advance's saved adjustments → editor state: `0` was a skip, anything else
/// a custom amount.
Map<int, LoanInstallmentChoice> loanChoicesFromSaved(
  List<SalaryAdvanceLoanAdjustment> saved,
) => {
  for (final row in saved)
    row.loanId: row.isSkip
        ? const LoanInstallmentChoice(LoanInstallmentMode.skip)
        : LoanInstallmentChoice(
            LoanInstallmentMode.custom,
            (double.tryParse(row.amount) ?? 0).toString().replaceFirst(
              RegExp(r'\.0$'),
              '',
            ),
          ),
};

/// HR only: the employee's loan installments for the period the advance is
/// repaid from, each of which can be taken as scheduled, skipped, or replaced
/// with a custom amount. The projection is re-run with the choice, and once the
/// advance is approved payroll takes the same installment. Never offered from My
/// Advances — the employee endpoint doesn't accept adjustments.
class SalaryAdvanceLoanAdjustmentsEditor extends StatelessWidget {
  final List<EmergencyAdvanceHeadroomLoan> loans;
  final Map<int, LoanInstallmentChoice> choices;
  final ValueChanged<Map<int, LoanInstallmentChoice>> onChanged;
  final String? periodName;
  final bool enabled;

  const SalaryAdvanceLoanAdjustmentsEditor({
    super.key,
    required this.loans,
    required this.choices,
    required this.onChanged,
    this.periodName,
    this.enabled = true,
  });

  void _update(int loanId, LoanInstallmentChoice? choice) {
    final next = Map<int, LoanInstallmentChoice>.of(choices);
    if (choice == null || choice.mode == LoanInstallmentMode.scheduled) {
      next.remove(loanId);
    } else {
      next[loanId] = choice;
    }
    onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    if (loans.isEmpty) return const SizedBox.shrink();
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      decoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: Theme.of(context).dividerColor),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  periodName == null || periodName!.isEmpty
                      ? 'Loan installments'
                      : 'Loan installments in $periodName',
                  style: textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              if (choices.isNotEmpty)
                TextButton(
                  onPressed: enabled ? () => onChanged(const {}) : null,
                  child: const Text('Reset'),
                ),
            ],
          ),
          Text(
            'Skip or reduce an installment so the advance fits this salary. It '
            'is applied to payroll for this period once the advance is approved.',
            style: textTheme.labelMedium,
          ),
          for (final loan in loans)
            _LoanRow(
              key: ValueKey(loan.id),
              loan: loan,
              choice: choices[loan.id],
              enabled: enabled,
              onChanged: (choice) => _update(loan.id, choice),
            ),
        ],
      ),
    );
  }
}

class _LoanRow extends StatefulWidget {
  final EmergencyAdvanceHeadroomLoan loan;
  final LoanInstallmentChoice? choice;
  final bool enabled;
  final ValueChanged<LoanInstallmentChoice?> onChanged;

  const _LoanRow({
    super.key,
    required this.loan,
    required this.choice,
    required this.enabled,
    required this.onChanged,
  });

  @override
  State<_LoanRow> createState() => _LoanRowState();
}

class _LoanRowState extends State<_LoanRow> {
  late final TextEditingController _amountController;

  @override
  void initState() {
    super.initState();
    _amountController = TextEditingController(
      text: widget.choice?.amount ?? '',
    );
  }

  @override
  void didUpdateWidget(_LoanRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Reset (or a re-seeded edit) changes the choice from outside.
    final amount = widget.choice?.amount ?? '';
    if (_amountController.text != amount) _amountController.text = amount;
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  LoanInstallmentMode get _mode =>
      widget.choice?.mode ?? LoanInstallmentMode.scheduled;

  static const _labels = {
    LoanInstallmentMode.scheduled: 'As scheduled',
    LoanInstallmentMode.skip: 'Skip',
    LoanInstallmentMode.custom: 'Custom',
  };

  void _setMode(LoanInstallmentMode mode) {
    widget.onChanged(switch (mode) {
      LoanInstallmentMode.scheduled => null,
      LoanInstallmentMode.skip => const LoanInstallmentChoice(
        LoanInstallmentMode.skip,
      ),
      LoanInstallmentMode.custom => LoanInstallmentChoice(
        LoanInstallmentMode.custom,
        _amountController.text,
      ),
    });
  }

  @override
  Widget build(BuildContext context) {
    final loan = widget.loan;
    final textTheme = Theme.of(context).textTheme;
    final typed = double.tryParse(_amountController.text.trim());
    final overOwed =
        _mode == LoanInstallmentMode.custom &&
        typed != null &&
        typed > loan.remainingBalance;
    final other = loan.otherAdjustment;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: [
          Text(
            loan.name,
            style: textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
          ),
          Text(
            'Installment ${formatPayrollAmount(loan.scheduledAmount)}  •  '
            'owed ${formatPayrollAmount(loan.remainingBalance)}',
            style: textTheme.labelLarge,
          ),
          Wrap(
            spacing: 8,
            children: [
              for (final mode in LoanInstallmentMode.values)
                ChoiceChip(
                  label: Text(_labels[mode]!),
                  selected: _mode == mode,
                  onSelected: widget.enabled ? (_) => _setMode(mode) : null,
                ),
            ],
          ),
          if (_mode == LoanInstallmentMode.custom)
            CustomTextFormField(
              isDense: true,
              enabled: widget.enabled,
              controller: _amountController,
              label: 'Deduct',
              hint: loan.scheduledAmount.toStringAsFixed(0),
              prefix: _amountPrefix,
              textInputType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [InputFormatting.toDecimalPlaces()],
              errorText: overOwed
                  ? 'Cannot exceed what is still owed '
                        '(${formatPayrollAmount(loan.remainingBalance)}).'
                  : null,
              onChanged: (value) => widget.onChanged(
                LoanInstallmentChoice(LoanInstallmentMode.custom, value ?? ''),
              ),
            ),
          if (other != null)
            Text(
              'Advance #${other.advanceId} already sets this installment to '
              '${formatPayrollAmount(other.amount)}; the lower amount applies.',
              style: textTheme.labelMedium?.copyWith(color: Colors.blue),
            ),
        ],
      ),
    );
  }
}

// ── Outstanding deductions (HR only) ─────────────────────────────────────────

/// The skipped items → the `[{run, key, source}]` the API takes, in a stable
/// order so the same choices always produce the same request.
List<Map<String, dynamic>> outstandingSkipsPayload(
  List<SalaryAdvanceOutstandingSkip> skips,
) {
  final sorted = [...skips]..sort((a, b) => a.id.compareTo(b.id));
  return [for (final skip in sorted) skip.toJson()];
}

/// HR only: every deduction earlier periods could not collect, by category,
/// each of which can be left out of the advance limit on its own. One category
/// can hold several (the same arrear from two periods, or from two advances in
/// one period). Skipping only raises the limit: payroll still collects these as
/// usual, so any shortfall carries forward as outstanding.
class SalaryAdvanceOutstandingSkipsEditor extends StatelessWidget {
  final List<EmergencyAdvanceHeadroomOutstanding> items;
  final List<SalaryAdvanceOutstandingSkip> skips;
  final ValueChanged<List<SalaryAdvanceOutstandingSkip>> onChanged;
  final String? periodName;
  final bool enabled;

  const SalaryAdvanceOutstandingSkipsEditor({
    super.key,
    required this.items,
    required this.skips,
    required this.onChanged,
    this.periodName,
    this.enabled = true,
  });

  void _set(EmergencyAdvanceHeadroomOutstanding item, bool skipped) {
    final others = skips.where((s) => s.id != item.id).toList();
    onChanged([
      ...others,
      if (skipped)
        SalaryAdvanceOutstandingSkip(
          run: item.run,
          key: item.key,
          source: item.source,
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final textTheme = Theme.of(context).textTheme;
    final skippedIds = {for (final skip in skips) skip.id};

    // Grouped by category, in the order the server listed them.
    final categories = <String, List<EmergencyAdvanceHeadroomOutstanding>>{};
    for (final item in items) {
      categories.putIfAbsent(item.key, () => []).add(item);
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: Theme.of(context).dividerColor),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  periodName == null || periodName!.isEmpty
                      ? 'Outstanding deductions'
                      : 'Outstanding deductions in $periodName',
                  style: textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              if (skips.isNotEmpty)
                TextButton(
                  onPressed: enabled ? () => onChanged(const []) : null,
                  child: const Text('Reset'),
                ),
            ],
          ),
          Text(
            'Skip any of these to raise how much can be advanced against this '
            'salary. Payroll still collects them as usual, so any shortfall '
            'carries forward as outstanding.',
            style: textTheme.labelMedium,
          ),
          for (final entry in categories.entries) ...[
            const SizedBox(height: 4),
            Text(
              entry.key,
              style: textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
            ),
            for (final item in entry.value)
              _OutstandingRow(
                key: ValueKey(item.id),
                item: item,
                skipped: skippedIds.contains(item.id),
                enabled: enabled,
                onChanged: (skipped) => _set(item, skipped),
              ),
          ],
        ],
      ),
    );
  }
}

class _OutstandingRow extends StatelessWidget {
  final EmergencyAdvanceHeadroomOutstanding item;
  final bool skipped;
  final bool enabled;
  final ValueChanged<bool> onChanged;

  const _OutstandingRow({
    super.key,
    required this.item,
    required this.skipped,
    required this.enabled,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final label = item.sourceLabel;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        spacing: 8,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  formatPayrollAmount(item.amount),
                  style: textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  'from ${item.periodName}${label == null ? '' : ' · $label'}',
                  style: textTheme.labelMedium,
                ),
              ],
            ),
          ),
          Wrap(
            spacing: 6,
            children: [
              ChoiceChip(
                label: const Text('Include'),
                selected: !skipped,
                onSelected: enabled && skipped ? (_) => onChanged(false) : null,
              ),
              ChoiceChip(
                label: const Text('Skip'),
                selected: skipped,
                onSelected: enabled && !skipped ? (_) => onChanged(true) : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
