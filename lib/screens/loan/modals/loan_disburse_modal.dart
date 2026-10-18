import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/cards/info_cards.dart';
import 'package:provider/provider.dart';

import '../../../models/loan/loan_management_models.dart';
import '../../../providers/loanProviders/loan_management_provider.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../../salaryAdvance/utils/salary_advance_payment_section.dart';
import '../../salaryAdvance/utils/salary_advance_utils.dart';

/// Bulk-disburses the loans a list screen selected in selection mode —
/// `POST /loan/disburse-batch/`, ONE voucher for the lot. See
/// `LoanManagementProvider.disburseSelected` for the request side.
///
/// The payment form itself (method, ERP accounts, cheque book) is
/// [SalaryAdvancePaymentSection], shared with every other disbursement. As in
/// the salary advance modal, the batch-wide values go in once and a CHEQUE
/// batch's per-item payee is the employee's own name — `cheque_number` is left
/// empty so the backend consumes the next free leaf — so there is nothing to
/// edit per loan, just a read-only list of who is being paid.
///
/// A single loan is paid out from its own details page, with
/// `SalaryAdvanceDisburseModal` (same form, one amount).
class LoanBulkDisburseModal extends StatefulWidget {
  final int companyId;
  final List<LoanListItemModel> items;

  const LoanBulkDisburseModal({
    super.key,
    required this.companyId,
    required this.items,
  });

  @override
  State<LoanBulkDisburseModal> createState() => _LoanBulkDisburseModalState();
}

class _LoanBulkDisburseModalState extends State<LoanBulkDisburseModal> {
  final _payment = SalaryAdvancePaymentController();
  bool _submitting = false;

  @override
  void dispose() {
    _payment.dispose();
    super.dispose();
  }

  Map<String, dynamic> _buildPayload() {
    final isCheque = _payment.isCheque;
    return {
      'items': [
        for (final item in widget.items)
          if (isCheque)
            {
              'id': item.id,
              'cheque': {
                'cheque_number': '',
                'cheque_date': _payment.chequeDateController.text.trim(),
                'payee_name': item.employeeName,
              },
            }
          else
            {'id': item.id},
      ],
      ..._payment.baseFields(),
      if (isCheque)
        'cheque': {
          'cheque_book_id': _payment.chequeBookId,
          'is_post_dated': _payment.isPostDated,
        },
    };
  }

  Future<void> _submit() async {
    if (widget.items.isEmpty) return;

    final problem = _payment.validate();
    if (problem != null) {
      CustomToast.showToast(problem, type: ToastType.warning);
      return;
    }

    setState(() => _submitting = true);
    final success = await context
        .read<LoanManagementProvider>()
        .disburseSelected(_buildPayload());
    if (!mounted) return;
    setState(() => _submitting = false);
    if (success) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 8,
          bottom: MediaQuery.of(context).viewInsets.bottom + 8,
        ),
        child: CustomScrollView(
          slivers: [
            ModalHeaderSliverAppBar(
              icon: Icons.payments_outlined,
              title: 'Disburse Selected Loans',
              onClose: () => Navigator.pop(context),
            ),
            _buildBody(context),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    final provider = context.read<LoanManagementProvider>();
    final totalAmount = widget.items.fold<double>(
      0,
      (sum, item) => sum + (double.tryParse(item.loanAmount) ?? 0),
    );

    return SliverPadding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      sliver: SliverList.list(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: ShapeDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              '${widget.items.length} loan(s) selected  •  Total ${formatAmount(totalAmount.toString())}',
              style: Theme.of(
                context,
              ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 16),

          SalaryAdvancePaymentSection(
            controller: _payment,
            pickers: provider,
            companyId: widget.companyId,
            chequeExtras: _ChequeRecipients(items: widget.items),
          ),
          const SizedBox(height: 16),

          ListenableBuilder(
            listenable: _payment,
            builder: (context, _) => _payment.isCheque
                ? InfoCard(
                    info:
                        "One cheque per employee, each on the next free leaf of the chosen book — ${widget.items.length} leaves in all. The payee is the employee's own name.",
                    color: Colors.teal,
                    fontSize: Theme.of(context).textTheme.labelLarge?.fontSize,
                  )
                : const SizedBox.shrink(),
          ),
          const SizedBox(height: 8),
          InfoCard(
            info:
                'Whatever is still owed on each loan is paid. All or nothing: the batch is one voucher, so if the ledger refuses, no loan is disbursed.',
            color: Colors.blue,
            fontSize: Theme.of(context).textTheme.labelLarge?.fontSize,
          ),
          const SizedBox(height: 24),

          ElevatedButton.icon(
            onPressed: _submitting ? null : _submit,
            icon: _submitting
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.payments_outlined),
            label: Text('Disburse Selected (${widget.items.length})'),
          ),
        ],
      ),
    );
  }
}

/// A CHEQUE batch writes one cheque per employee, payee-named automatically —
/// shown as a read-only chip list so there's nothing per-item to edit.
class _ChequeRecipients extends StatelessWidget {
  final List<LoanListItemModel> items;

  const _ChequeRecipients({required this.items});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: ShapeDecoration(
        color: Colors.blueGrey.withAlpha(30),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(8),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: [
          Text(
            'Each employee below will receive their own cheque (next available leaf), payee-named automatically:',
            style: Theme.of(context).textTheme.labelLarge,
          ),
          Wrap(
            spacing: 8,
            children: [
              for (final item in items)
                Chip(
                  visualDensity: VisualDensity.compact,
                  backgroundColor: Colors.teal.withAlpha(80),
                  shape: RoundedSuperellipseBorder(
                    side: BorderSide.none,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  label: Text(item.employeeName),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
