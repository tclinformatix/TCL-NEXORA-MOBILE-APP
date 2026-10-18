import 'package:material_ui/material_ui.dart';

import '../../../models/salaryAdvance/salary_advance_details_models.dart';
import '../../../providers/salaryAdvanceProviders/salary_advance_details_provider.dart'
    show SalaryAdvanceVoidAttempt, SalaryAdvanceVoidStatus;
import '../../../theme/app_theme.dart';
import '../../../widgets/dialogs/confirmation_dialogs.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../salaryAdvance/utils/salary_advance_utils.dart';

/// Voids [row] on behalf of the loan details page, asking what a void needs
/// asked: why (it goes on the reversing voucher), and — when the disbursement
/// was paid in a bulk batch, whose voucher can only come off whole — whether to
/// void every disbursement on it.
///
/// [attempt] runs the request (`LoanDetailsProvider.voidDisbursement`) and
/// reports how it ended. Returns whether the void went through, so the caller
/// can refresh the list behind it.
Future<bool> runLoanVoidFlow(
  BuildContext context, {
  required SalaryAdvanceDisbursementModel row,
  required Future<SalaryAdvanceVoidAttempt> Function({
    required String reason,
    required bool voidSiblings,
  })
  attempt,
}) async {
  final reason = await _askReason(context, row);
  if (reason == null || !context.mounted) return false;

  var result = await attempt(reason: reason, voidSiblings: false);

  // Paid in a bulk batch: the voucher can only come off whole, so the backend
  // refused and changed nothing. Say which others go with it and ask again.
  if (result.status == SalaryAdvanceVoidStatus.needsSiblingConfirmation) {
    if (!context.mounted) return false;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => ActionConfirmationDialog(
        icon: Icons.warning_amber_rounded,
        primaryColor: AppTheme.dangerColor,
        title: 'Void Every Disbursement On This Voucher?',
        subtitle: result.message,
        isIrreversible: true,
        confirmLabel: 'Void All',
        confirmIcon: Icons.undo_rounded,
        onConfirm: () => Navigator.pop(dialogContext, true),
      ),
    );
    if (confirmed != true || !context.mounted) return false;
    result = await attempt(reason: reason, voidSiblings: true);
  }

  if (result.status != SalaryAdvanceVoidStatus.success) return false;
  final notes = result.result?.needsAttention ?? const <String>[];
  if (notes.isNotEmpty && context.mounted) {
    await _showNeedsAttention(context, notes);
  }
  return true;
}

/// The reason (possibly empty) once the user confirms, or null if they back out.
Future<String?> _askReason(
  BuildContext context,
  SalaryAdvanceDisbursementModel row,
) async {
  var reason = '';
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => ActionConfirmationDialog(
      icon: Icons.undo_rounded,
      primaryColor: AppTheme.dangerColor,
      title: 'Void Disbursement',
      subtitle:
          '${formatAmount(row.disbursedAmount)} paid ${formatDate(row.disbursementDate)}. Voiding reverses the ledger voucher, stops any cheque written for it and reverses the bank transaction. It is refused once payroll has recovered anything against it.',
      content: _VoidReasonField(onChanged: (value) => reason = value),
      isIrreversible: true,
      confirmLabel: 'Void',
      confirmIcon: Icons.undo_rounded,
      onConfirm: () => Navigator.pop(dialogContext, true),
    ),
  );
  return confirmed == true ? reason.trim() : null;
}

/// What the void could not do for itself — e.g. a cheque already presented at
/// the bank. The void succeeded; these are for a person to follow up, so they
/// are a dialog to read, not a toast that disappears.
Future<void> _showNeedsAttention(BuildContext context, List<String> notes) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
      icon: const Icon(Icons.warning_amber_rounded, size: 48),
      iconColor: Colors.orange,
      title: const Text('Needs Attention'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Text(
            'The disbursement was voided, but someone still has to act on:',
            style: Theme.of(dialogContext).textTheme.bodySmall,
          ),
          for (final note in notes)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 6,
              children: [
                const Icon(Icons.circle, size: 6),
                Expanded(
                  child: Text(
                    note,
                    style: Theme.of(dialogContext).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('OK'),
        ),
      ],
    ),
  );
}

/// The reason box of the void dialog. A widget of its own so the controller
/// lives and dies with the dialog (a controller disposed by the caller right
/// after `showDialog` returns is still in use by the closing animation).
class _VoidReasonField extends StatefulWidget {
  final ValueChanged<String> onChanged;

  const _VoidReasonField({required this.onChanged});

  @override
  State<_VoidReasonField> createState() => _VoidReasonFieldState();
}

class _VoidReasonFieldState extends State<_VoidReasonField> {
  final _controller = TextEditingController();

  @override
  void initState() {
    super.initState();
    _controller.addListener(() => widget.onChanged(_controller.text));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CustomTextFormField(
      controller: _controller,
      label: 'Reason',
      hint: 'Why is this being voided? It goes on the reversing voucher.',
      minLines: 2,
      maxLines: 4,
    );
  }
}
