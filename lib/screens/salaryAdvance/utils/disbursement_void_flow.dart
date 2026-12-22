import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../../models/salaryAdvance/salary_advance_details_models.dart';
import '../../../providers/salaryAdvanceProviders/salary_advance_details_provider.dart'
    show SalaryAdvanceVoidAttempt, SalaryAdvanceVoidStatus;
import '../../../theme/app_theme.dart';
import '../../../widgets/dialogs/confirmation_dialogs.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/show_toast_message.dart';
import 'salary_advance_utils.dart';

/// Voids [row] on behalf of a salary advance or loan details page, asking what
/// a void needs asked: why (required — it goes on the reversing voucher and the
/// audit trail), and — when the disbursement was paid in a bulk batch, whose
/// voucher can only come off whole — whether to void every disbursement on it,
/// naming them.
///
/// [attempt] runs the request (`…DetailsProvider.voidDisbursement`) and reports
/// how it ended. Returns whether the void went through, so the caller can
/// refresh the list behind it.
Future<bool> runDisbursementVoidFlow(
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
    final confirmed = await showAppDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final others = result.siblings.length;
        return ActionConfirmationDialog(
          icon: Icons.warning_amber_rounded,
          primaryColor: AppTheme.dangerColor,
          title: others == 0
              ? 'Void Every Disbursement On This Voucher?'
              : 'Void All ${others + 1} Disbursements?',
          subtitle: sharedVoucherMessage(result),
          content: SharedVoucherList(row: row, siblings: result.siblings),
          isIrreversible: true,
          confirmLabel: others == 0 ? 'Void All' : 'Void All ${others + 1}',
          confirmIcon: Icons.undo_rounded,
          onConfirm: () => Navigator.pop(dialogContext, true),
        );
      },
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

/// The sentence over the "void all" confirmation: the web's wording when the
/// refusal listed the others, else the backend's own message.
String sharedVoucherMessage(SalaryAdvanceVoidAttempt attempt) {
  final others = attempt.siblings.length;
  if (others == 0) return attempt.message ?? '';
  return 'This disbursement was paid in a batch, on one voucher'
      '${attempt.voucherNo == null ? '' : ' (${attempt.voucherNo})'} with '
      '$others other${others == 1 ? '' : 's'}. A voucher is reversed whole, so '
      'voiding it voids every disbursement on it. Each one goes back to waiting '
      'for disbursement and can be paid again.';
}

/// This disbursement and the others on its voucher, with what each was paid.
class SharedVoucherList extends StatelessWidget {
  final SalaryAdvanceDisbursementModel row;
  final List<SharedVoucherSibling> siblings;

  const SharedVoucherList({
    super.key,
    required this.row,
    required this.siblings,
  });

  @override
  Widget build(BuildContext context) {
    if (siblings.isEmpty) return const SizedBox.shrink();
    final textTheme = Theme.of(context).textTheme;
    Widget line(String title, String? subtitle, String amount) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        spacing: 12,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: textTheme.bodySmall),
                if (subtitle != null && subtitle.isNotEmpty)
                  Text(subtitle, style: textTheme.labelMedium),
              ],
            ),
          ),
          Text(
            formatAmount(amount),
            style: textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );

    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 220),
      child: SingleChildScrollView(
        child: Column(
          children: [
            line(
              'This disbursement',
              formatDate(row.disbursementDate),
              row.disbursedAmount,
            ),
            for (final sibling in siblings)
              line(sibling.employeeName, sibling.employeeId, sibling.amount),
          ],
        ),
      ),
    );
  }
}

/// The reason once the user confirms, or null if they back out. A void with no
/// reason is refused by the server, so the dialog does not close on an empty one.
Future<String?> _askReason(
  BuildContext context,
  SalaryAdvanceDisbursementModel row,
) async {
  var reason = '';
  final confirmed = await showAppDialog<bool>(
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
      onConfirm: () {
        if (reason.trim().isEmpty) {
          CustomToast.showToast(
            'Give a reason for voiding this disbursement',
            type: ToastType.warning,
          );
          return;
        }
        Navigator.pop(dialogContext, true);
      },
    ),
  );
  return confirmed == true ? reason.trim() : null;
}

/// What the void could not do for itself — e.g. a cheque already presented at
/// the bank. The void succeeded; these are for a person to follow up, so they
/// are a dialog to read, not a toast that disappears.
Future<void> _showNeedsAttention(BuildContext context, List<String> notes) {
  return showAppDialog<void>(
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
      isRequired: true,
      controller: _controller,
      label: 'Reason',
      hint: 'Why is this being voided? It goes on the reversing voucher.',
      minLines: 2,
      maxLines: 4,
    );
  }
}
