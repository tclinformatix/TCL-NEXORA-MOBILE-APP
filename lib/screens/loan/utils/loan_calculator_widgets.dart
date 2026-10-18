import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/loan/loan_calculator_models.dart';
import '../../../utils/input_formatting.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/kpi_grid.dart';
import '../../../widgets/general/kpi_tiles.dart';
import '../../salaryAdvance/utils/salary_advance_utils.dart';

// The pieces the four Loan Calculator tabs share: a form card with its
// Calculate / Clear row, the result card shell with its empty state, the figure
// grid, and the amount / rate / installments / method inputs the Installment
// and Schedule tabs both open with.

/// "৳1,234.50" for a calculated figure.
String calculatorMoney(double value) => formatAmount(value.toStringAsFixed(2));

/// "12.5%" / "12%" / "6.62%" for a rate or share: two decimals at most, none
/// of them trailing zeros.
String calculatorPercent(double value) {
  final text = value
      .toStringAsFixed(2)
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceFirst(RegExp(r'\.$'), '');
  return '$text%';
}

/// The tenure ceiling the backend enforces on every projection.
const int maxCalculatorInstallments = 600;

/// A titled card: the inputs of one calculation.
class CalculatorFormCard extends StatelessWidget {
  final String title;
  final List<Widget> children;

  const CalculatorFormCard({
    super.key,
    required this.title,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 16,
          children: [
            Text(
              title,
              style: textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            ...children,
          ],
        ),
      ),
    );
  }
}

/// The Calculate / Clear row under a form. Calculate is off while a run is in
/// flight, and — with the reason shown — when the user may view the calculator
/// but not run it.
class CalculatorActions extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool running;
  final bool canCalculate;
  final VoidCallback onCalculate;
  final VoidCallback onClear;

  const CalculatorActions({
    super.key,
    required this.label,
    required this.icon,
    required this.running,
    required this.canCalculate,
    required this.onCalculate,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Row(
          spacing: 12,
          children: [
            Expanded(
              child: ElevatedButton.icon(
                onPressed: running || !canCalculate ? null : onCalculate,
                icon: running
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(icon),
                label: Text(label),
              ),
            ),
            OutlinedButton.icon(
              onPressed: running ? null : onClear,
              icon: const Icon(Icons.restart_alt_rounded),
              label: const Text('Clear'),
            ),
          ],
        ),
        if (!canCalculate)
          Text(
            'You can view the calculator but do not have permission to run calculations.',
            style: textTheme.labelLarge,
          ),
      ],
    );
  }
}

/// A titled card for a calculation's outcome; [child] is the empty state until
/// there is one.
class CalculatorResultCard extends StatelessWidget {
  final String title;
  final Widget child;

  const CalculatorResultCard({
    super.key,
    required this.title,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            Text(
              title,
              style: textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            child,
          ],
        ),
      ),
    );
  }
}

class CalculatorEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;

  const CalculatorEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(
        spacing: 4,
        children: [
          Icon(icon, size: 40, color: Theme.of(context).disabledColor),
          Text(
            title,
            style: textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          Text(
            message,
            textAlign: TextAlign.center,
            style: textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

/// A label / value pair in a result's breakdown.
class CalculatorFigureTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const CalculatorFigureTile({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) => TotalsHeaderKpiTiles(
    label: label,
    value: value,
    icon: icon,
    color: color,
  );
}

/// The headline figures of a result, two to a row.
class CalculatorFigures extends StatelessWidget {
  final List<CalculatorFigureTile> tiles;

  const CalculatorFigures({super.key, required this.tiles});

  @override
  Widget build(BuildContext context) => KpiGrid(tiles: tiles);
}

/// A "Label ........ value" line of a result's breakdown.
class CalculatorLine extends StatelessWidget {
  final String label;
  final String value;

  const CalculatorLine({super.key, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: textTheme.labelLarge),
          Text(
            value,
            style: textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}

/// A note in the amber of the loan screens' warnings.
class CalculatorNote extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;

  const CalculatorNote({super.key, required this.message, this.onRetry});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        color: Colors.amber.withAlpha(40),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          const Icon(Icons.warning_amber_rounded, size: 18),
          Expanded(child: Text(message, style: textTheme.labelLarge)),
          if (onRetry != null)
            TextButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }
}

// ── Inputs ──────────────────────────────────────────────────────────────────

/// The loan amount, annual rate and installments every projection starts from.
/// Live errors only for what the backend would refuse outright (a rate over
/// 100, a tenure over [maxCalculatorInstallments]); emptiness is the Calculate
/// button's concern.
class LoanProjectionFields extends StatelessWidget {
  final TextEditingController amountController;
  final TextEditingController rateController;
  final TextEditingController installmentsController;

  const LoanProjectionFields({
    super.key,
    required this.amountController,
    required this.rateController,
    required this.installmentsController,
  });

  @override
  Widget build(BuildContext context) {
    final rate = double.tryParse(rateController.text.trim());
    final installments = int.tryParse(installmentsController.text.trim());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        CustomTextFormField(
          isRequired: true,
          controller: amountController,
          label: 'Loan Amount',
          hint: 'e.g. 100000',
          textInputType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [InputFormatting.toDecimalPlaces(decimalPlaces: 2)],
        ),
        CustomTextFormField(
          isRequired: true,
          controller: rateController,
          label: 'Annual Interest Rate (%)',
          hint: 'e.g. 12',
          textInputType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [InputFormatting.toDecimalPlaces(decimalPlaces: 2)],
          errorText: rate != null && rate > 100
              ? 'The rate cannot be more than 100%'
              : null,
        ),
        CustomTextFormField(
          isRequired: true,
          controller: installmentsController,
          label: 'Total Installments',
          hint: 'Monthly installments, e.g. 24',
          textInputType: TextInputType.number,
          inputFormatters: [InputFormatting.digitsOnly],
          errorText:
              installments != null && installments > maxCalculatorInstallments
              ? 'At most $maxCalculatorInstallments installments'
              : null,
        ),
      ],
    );
  }
}

/// Flat rate or reducing balance, with what the choice means underneath.
class LoanMethodSelector extends StatelessWidget {
  final LoanCalculationMethod method;
  final ValueChanged<LoanCalculationMethod> onChanged;

  const LoanMethodSelector({
    super.key,
    required this.method,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Text('Calculation Method', style: textTheme.labelLarge),
        SizedBox(
          width: double.infinity,
          child: CupertinoSlidingSegmentedControl<LoanCalculationMethod>(
            groupValue: method,
            children: {
              LoanCalculationMethod.simple: _segment(context, 'Flat Rate'),
              LoanCalculationMethod.compound: _segment(
                context,
                'Reducing Balance',
              ),
            },
            onValueChanged: (value) {
              if (value != null) onChanged(value);
            },
          ),
        ),
        Text(method.help, style: textTheme.labelLarge),
      ],
    );
  }
}

Widget _segment(BuildContext context, String label) {
  final color = Theme.of(context).brightness == Brightness.dark
      ? Colors.white
      : null;
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
    child: Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
        fontWeight: FontWeight.w600,
        color: color,
      ),
    ),
  );
}

/// The problem with the projection inputs, or null when they can be sent.
/// A message per field, in the order they are read, so the first is what the
/// user sees.
String? projectionProblem({
  required String amount,
  required String rate,
  required String installments,
}) {
  final a = double.tryParse(amount.trim());
  final r = double.tryParse(rate.trim());
  final n = int.tryParse(installments.trim());
  if (a == null || a <= 0) return 'Enter an amount greater than 0';
  if (r == null || r < 0) return 'Enter a rate of 0 or more';
  if (r > 100) return 'The rate cannot be more than 100%';
  if (n == null || n < 1) return 'Enter at least 1 installment';
  if (n > maxCalculatorInstallments) {
    return 'At most $maxCalculatorInstallments installments';
  }
  return null;
}
