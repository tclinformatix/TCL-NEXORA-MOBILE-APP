import 'package:material_ui/material_ui.dart';

import '../../../models/loan/loan_management_models.dart';
import '../../../utils/input_formatting.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../salaryAdvance/utils/salary_advance_utils.dart';
import 'loan_utils.dart';

// The terms half of the loan request forms — the HR create/edit form and the
// employee's own — which differ only in who the loan is for and where the loan
// types come from.

/// The selected loan type's parameters, so the borrower sees the ceilings
/// before the form would complain about them.
class LoanTypeReferenceCard extends StatelessWidget {
  final LoanTypeOptionModel type;

  const LoanTypeReferenceCard({super.key, required this.type});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final max = type.maxLoanAmount;

    Widget figure(String label, String value) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: textTheme.labelMedium),
        Text(
          value,
          style: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold),
        ),
      ],
    );

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        color: Colors.blue.withAlpha(25),
        shape: RoundedSuperellipseBorder(
          side: BorderSide(color: Colors.blue.withAlpha(120)),
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Text(
            'Loan type reference',
            style: textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.bold,
              color: Colors.blue,
            ),
          ),
          Wrap(
            spacing: 24,
            runSpacing: 8,
            children: [
              figure(
                'Max Loan Amount',
                // A percentage-of-salary type has no fixed ceiling: the server
                // works it out from the employee's salary.
                max == null ? 'Based on salary' : formatAmount(max.toString()),
              ),
              figure('Max Period', '${type.maxRepaymentPeriodMonths} months'),
              figure(
                'Interest Rate',
                formatPercent(type.interestRate.toString()),
              ),
              figure(
                'Repayment Type',
                type.repaymentType.isEmpty ? '—' : type.repaymentType,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Amount, loan date, installments, repayment start, interest rate, the reason
/// (mandatory) and — on the management form only — remarks.
class LoanTermsFields extends StatelessWidget {
  final TextEditingController amountController;
  final TextEditingController loanDateController;
  final TextEditingController installmentsController;
  final TextEditingController repaymentStartController;
  final TextEditingController interestController;
  final TextEditingController reasonController;

  /// Asks for the reason in the reader's own terms: the borrower's form says
  /// "you", HR's doesn't.
  final String reasonHint;

  /// Null leaves the Remarks field out.
  final TextEditingController? remarksController;

  /// Live problems with the terms typed so far (the type's ceilings, date order).
  final LoanTermsProblems problems;

  /// "Estimated installment" under the installments field; hidden when zero.
  final double estimate;
  final VoidCallback onPickLoanDate;
  final VoidCallback onPickRepaymentStart;

  const LoanTermsFields({
    super.key,
    required this.amountController,
    required this.loanDateController,
    required this.installmentsController,
    required this.repaymentStartController,
    required this.interestController,
    required this.reasonController,
    required this.reasonHint,
    this.remarksController,
    required this.problems,
    required this.estimate,
    required this.onPickLoanDate,
    required this.onPickRepaymentStart,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        CustomTextFormField(
          isRequired: true,
          controller: amountController,
          label: 'Loan Amount',
          hint: 'e.g. 50000',
          textInputType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [InputFormatting.toDecimalPlaces(decimalPlaces: 2)],
          errorText: problems.amount,
        ),
        CustomTextFormField(
          isRequired: true,
          controller: loanDateController,
          label: 'Loan Date',
          hint: 'Select date',
          isReadOnly: true,
          suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
          onTap: onPickLoanDate,
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            CustomTextFormField(
              isRequired: true,
              controller: installmentsController,
              label: 'Total Installments',
              hint: 'Number of monthly installments',
              textInputType: TextInputType.number,
              inputFormatters: [InputFormatting.digitsOnly],
              errorText: problems.installments,
            ),
            if (estimate > 0 && problems.installments == null)
              Text(
                'Estimated installment: ${formatAmount(estimate.toStringAsFixed(2))} / month',
                style: textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
          ],
        ),
        CustomTextFormField(
          isRequired: true,
          controller: repaymentStartController,
          label: 'Repayment Start Date',
          hint: 'Select date',
          isReadOnly: true,
          suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
          onTap: onPickRepaymentStart,
          errorText: problems.repaymentStart,
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            CustomTextFormField(
              controller: interestController,
              label: 'Interest Rate (%)',
              hint: 'Set by the loan type',
              isReadOnly: true,
              enabled: false,
            ),
            Text(
              'Pre-configured by the selected loan type.',
              style: textTheme.labelLarge,
            ),
          ],
        ),
        CustomTextFormField(
          isRequired: true,
          controller: reasonController,
          label: 'Reason',
          hint: reasonHint,
          minLines: 3,
          maxLines: 6,
        ),
        if (remarksController case final controller?)
          CustomTextFormField(
            controller: controller,
            label: 'Remarks',
            hint: 'Add notes...',
            minLines: 3,
            maxLines: 6,
          ),
      ],
    );
  }
}
