import 'package:material_ui/material_ui.dart';

import '../../../models/leaveManagement/my_encashment_request_models.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/input_formatting.dart';
import '../../../widgets/cards/outlined_cards.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/text_item_display_widgets.dart';
import 'my_encashment_widgets.dart';
import 'my_leave_balance_widgets.dart';

// Building blocks shared by the two encashment form modals
// (`MyEncashmentRequestFormModal`, `EmployeeEncashmentFormModal`): the policy &
// balance panel, the day-count validation, the days / payout / remarks fields
// with their buttons, and the loading / retry view for the encashment summary.
// Each modal keeps its own state and hands these widgets the data to show.

/// Why [text] isn't an acceptable number of days to encash under [encashable],
/// or null when it is.
String? encashmentDaysError(String text, MyEncashableModel encashable) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) return 'Enter the number of days to encash.';
  final days = int.tryParse(trimmed);
  if (days == null || days < 1) return 'Enter a whole number of days.';
  final max = encashable.maxEncashableDays;
  if (days > max) {
    return max < 1
        ? 'You have no encashable days available.'
        : 'Limit exceeded! You can only request up to '
              '${formatLeaveDaysLabel(max).toLowerCase()}.';
  }
  return null;
}

/// Shown while the encashment summary loads, or — with [error] — as its error
/// card with a Retry button.
class EncashmentSummaryLoadView extends StatelessWidget {
  final bool isLoading;
  final String? error;
  final VoidCallback onRetry;

  const EncashmentSummaryLoadView({
    super.key,
    required this.isLoading,
    required this.error,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 48),
        child: Center(child: CircularProgressIndicator.adaptive()),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedErrorCard(
          icon: Icons.error_outline_rounded,
          message: error ?? 'Encashment summary is not available.',
          isExpanded: true,
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerRight,
          child: OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Retry'),
          ),
        ),
      ],
    );
  }
}

/// The policy panel (when [encashable] is known), the days field, the payout
/// estimate, the remarks field and the Cancel / Create-or-Save buttons.
///
/// [encashable] is null while there is nothing to validate against yet — the HR
/// form before an employee is picked — which disables the days field and the
/// submit button. A fresh request also needs an eligible policy; an existing one
/// is checked by the day limit alone (the backend excludes it from its own
/// conditions).
class EncashmentRequestFormFields extends StatelessWidget {
  final MyEncashableModel? encashable;
  final TextEditingController daysController;
  final TextEditingController commentsController;
  final bool isEdit;

  /// Validation is hidden until the user has typed or tried to submit, so an
  /// untouched empty field doesn't open on an error.
  final bool showErrors;
  final void Function(String?) onDaysChanged;
  final VoidCallback onCancel;
  final VoidCallback onSubmit;

  const EncashmentRequestFormFields({
    super.key,
    required this.encashable,
    required this.daysController,
    required this.commentsController,
    required this.isEdit,
    required this.showErrors,
    required this.onDaysChanged,
    required this.onCancel,
    required this.onSubmit,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final summary = encashable;
    final days = int.tryParse(daysController.text.trim()) ?? 0;
    final error = showErrors && summary != null
        ? encashmentDaysError(daysController.text, summary)
        : null;
    final blocked = summary == null || (!isEdit && !summary.canEncash);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (summary != null) ...[
          EncashmentPolicyBalancePanel(encashable: summary),
          if (blocked && summary.reasons.isNotEmpty) ...[
            const SizedBox(height: 12),
            EncashmentReasonsCard(reasons: summary.reasons),
          ],
          const SizedBox(height: 16),
        ],
        CustomTextFormField(
          controller: daysController,
          label: 'Number of Days Requested',
          hint: summary == null
              ? 'Select an employee first'
              : 'Enter number of days',
          isRequired: true,
          enabled: !blocked,
          textInputType: TextInputType.number,
          inputFormatters: [InputFormatting.digitsOnly],
          errorText: error,
          onChanged: onDaysChanged,
          labelTrailing: summary == null
              ? null
              : SolidColorChip(
                  label:
                      'Max Allowed: ${formatLeaveDaysLabel(summary.maxEncashableDays).toLowerCase()}',
                  color: AppTheme.dangerColor,
                  fontSize: textTheme.labelLarge?.fontSize,
                ),
        ),
        if (summary != null) ...[
          const SizedBox(height: 16),
          EncashmentEstimatedPayoutPanel(
            total: summary.amountFor(error == null ? days.toDouble() : 0),
            rate: summary.salaryPerDay,
          ),
        ],
        const SizedBox(height: 16),
        CustomTextFormField(
          controller: commentsController,
          label: 'Employee Remarks / Comments',
          hint:
              'Add any specific comments or reason for your encashment request',
          minLines: 3,
          maxLines: 6,
        ),
        const SizedBox(height: 24),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          spacing: 12,
          children: [
            OutlinedButton(onPressed: onCancel, child: const Text('Cancel')),
            ElevatedButton.icon(
              onPressed: blocked ? null : onSubmit,
              icon: Icon(isEdit ? Icons.save_rounded : Icons.add_task_rounded),
              label: Text(isEdit ? 'Save Changes' : 'Create Request'),
            ),
          ],
        ),
      ],
    );
  }
}

/// "Current policy & balance details": usable balance, max encashable and the
/// daily rate, with the eligibility pill.
class EncashmentPolicyBalancePanel extends StatelessWidget {
  final MyEncashableModel encashable;

  const EncashmentPolicyBalancePanel({super.key, required this.encashable});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;

    Widget stat(String label, String value, {Color? color}) {
      return ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 200),
        child: LabelValueText(
          label: label,
          value: value,
          valueStyle: textTheme.bodySmall?.copyWith(
            color: color,
            fontWeight: FontWeight.bold,
          ),
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.blueGrey.withAlpha(30),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.dividerColor.withAlpha(90)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'CURRENT POLICY & BALANCE DETAILS',
                  style: textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              EncashmentEligibilityChip(canEncash: encashable.canEncash),
            ],
          ),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.start,
              alignment: WrapAlignment.spaceBetween,
              spacing: 16,
              runSpacing: 8,
              children: [
                stat(
                  'Usable Earned Balance',
                  formatLeaveDaysLabel(encashable.usableBalance),
                ),
                stat(
                  'Max Encashable',
                  formatLeaveDaysLabel(encashable.maxEncashableDays),
                  color: Colors.blue,
                ),
                stat(
                  'Daily Rate',
                  formatEncashmentAmount(encashable.salaryPerDay),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class EncashmentEstimatedPayoutPanel extends StatelessWidget {
  final double total;
  final double rate;

  const EncashmentEstimatedPayoutPanel({
    super.key,
    required this.total,
    required this.rate,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Text('Estimated Encashment Payout', style: textTheme.labelLarge),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.blueGrey.withAlpha(30),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: theme.dividerColor.withAlpha(90)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text('Estimated Total:', style: textTheme.labelLarge),
              ),
              Text(
                formatEncashmentAmount(total),
                style: textTheme.bodyMedium?.copyWith(
                  color: Colors.green,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
        Text(
          'Valued at ${formatEncashmentAmount(rate)} / day. '
          'Subject to final review and tax deductions.',
          style: textTheme.labelMedium,
        ),
      ],
    );
  }
}
