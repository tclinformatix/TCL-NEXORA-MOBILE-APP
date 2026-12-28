import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/payroll/payroll_disbursement_models.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../utils/payroll_batch_controller.dart';
import '../utils/payroll_disbursement_utils.dart';

// Pieces of the pay form shared by the run page's pay window
// (`PayrollDisbursementPayModal`) and the locked batch
// (`PayrollLockedBatchPayModal`).

/// The steps as chips, with who is selected and what it comes to under them.
class PayrollBatchStepRail extends StatelessWidget {
  final PayrollBatchController controller;

  const PayrollBatchStepRail({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              spacing: 8,
              children: [
                for (final (i, step) in controller.steps.indexed)
                  ChoiceChip(
                    avatar: Icon(step.icon, size: 16),
                    label: Text(step.label),
                    selected: i == controller.stepIndex,
                    showCheckmark: false,
                    // Backwards only; see PayrollBatchController.goBackTo.
                    onSelected: i < controller.stepIndex
                        ? (_) => controller.goBackTo(i)
                        : null,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '${controller.selected.length}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const TextSpan(text: ' selected · '),
                TextSpan(
                  text: payrollMoney(controller.selectedTotal),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            style: theme.textTheme.labelLarge,
          ),
        ],
      ),
    );
  }
}

/// The Amounts step: everyone's balance, or less. [percent] and [fixed] are the
/// two bulk fields, owned by the form so they keep their text across steps.
List<Widget> payrollAmountsSlivers(
  BuildContext context, {
  required PayrollBatchController controller,
  required TextEditingController percent,
  required TextEditingController fixed,
}) {
  final theme = Theme.of(context);
  final selected = controller.selected;
  final errors = controller.amountErrors;
  final partial = controller.partialRows;

  return [
    SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 12),
        child: Text(
          'Everyone is paid what they are still owed unless you enter less. '
          'A part-payment posts its own voucher now and leaves the rest owed '
          'for a later batch; the salary only counts as paid once the last '
          'part is.',
          style: theme.textTheme.bodySmall,
        ),
      ),
    ),
    SliverToBoxAdapter(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: ShapeDecoration(
          color: theme.colorScheme.surfaceContainerHighest.withAlpha(120),
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            Row(
              spacing: 8,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: CustomTextFormField(
                    controller: percent,
                    label: '% of what is owed',
                    hint: '50',
                    isDense: true,
                    textInputType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                    ],
                  ),
                ),
                FilledButton.tonal(
                  onPressed: () => controller.applyPercent(
                    double.tryParse(percent.text) ?? 0,
                  ),
                  child: const Text('Apply'),
                ),
              ],
            ),
            Row(
              spacing: 8,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: CustomTextFormField(
                    controller: fixed,
                    label: 'Fixed amount each',
                    hint: '10000',
                    isDense: true,
                    textInputType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                    ],
                  ),
                ),
                FilledButton.tonal(
                  onPressed: () =>
                      controller.applyFixed(double.tryParse(fixed.text) ?? 0),
                  child: const Text('Apply'),
                ),
              ],
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: controller.amounts.isEmpty
                    ? null
                    : controller.payEveryoneInFull,
                icon: const Icon(Icons.restart_alt_rounded),
                label: const Text('Pay everyone in full'),
              ),
            ),
          ],
        ),
      ),
    ),
    SliverList.builder(
      itemCount: selected.length,
      itemBuilder: (context, index) {
        final row = selected[index];
        return _AmountRow(
          controller: controller,
          row: row,
          error: errors[row.employeeId],
        );
      },
    ),
    SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Text(
                partial.isNotEmpty
                    ? '${partial.length} of ${selected.length} paid in part'
                    : 'Everyone paid in full',
                style: theme.textTheme.labelLarge,
              ),
            ),
            Text(
              'Paying ${payrollMoney(controller.selectedTotal)}',
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    ),
  ];
}

/// One selected person on the Amounts step: owed, a field for what to pay now,
/// and what would be left after. Owns its text field, and follows the
/// controller when a bulk action replaces every amount at once.
class _AmountRow extends StatefulWidget {
  final PayrollBatchController controller;
  final PayrollDisbursementRecord row;
  final String? error;

  const _AmountRow({
    required this.controller,
    required this.row,
    required this.error,
  });

  @override
  State<_AmountRow> createState() => _AmountRowState();
}

class _AmountRowState extends State<_AmountRow> {
  late final TextEditingController _text = TextEditingController(
    text: widget.controller.amounts[widget.row.employeeId] ?? '',
  );
  int _revision = 0;

  @override
  void initState() {
    super.initState();
    _revision = widget.controller.amountsRevision;
  }

  @override
  void didUpdateWidget(covariant _AmountRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    final revision = widget.controller.amountsRevision;
    if (revision != _revision) {
      _revision = revision;
      _text.text = widget.controller.amounts[widget.row.employeeId] ?? '';
    }
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final row = widget.row;
    final theme = Theme.of(context);
    final owed = payrollOwed(row);
    final payNow = c.payAmountOf(row);
    final left = (owed - payNow).clamp(0, owed);

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 6,
          children: [
            Text(
              '${row.employeeId}  ${row.employeeFullName}',
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            Wrap(
              spacing: 20,
              runSpacing: 2,
              children: [
                Text(
                  'Net ${payrollMoney(row.netSalary)}',
                  style: theme.textTheme.labelLarge,
                ),
                Text(
                  'Paid ${payrollMoney(row.amountPaid)}',
                  style: theme.textTheme.labelLarge,
                ),
                Text(
                  'Owed ${payrollMoney(owed)}',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            Row(
              spacing: 12,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: CustomTextFormField(
                    controller: _text,
                    label: 'Pay now',
                    hint: payrollAmountText(owed),
                    isDense: true,
                    enabled: owed > 0,
                    textInputType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                    ],
                    onChanged: (v) => c.setAmount(row.employeeId, v ?? ''),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 24),
                  child: Text(
                    'Left ${payrollMoney(left)}',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: left > 0.001 ? Colors.orange : null,
                    ),
                  ),
                ),
              ],
            ),
            if (widget.error != null)
              Text(
                widget.error!,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: AppTheme.dangerColor,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
