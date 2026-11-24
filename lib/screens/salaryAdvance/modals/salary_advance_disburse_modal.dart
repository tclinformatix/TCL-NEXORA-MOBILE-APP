import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/cards/info_cards.dart';
import 'package:provider/provider.dart';

import '../../../models/salaryAdvance/salary_advance_management_models.dart';
import '../../../providers/salaryAdvanceProviders/salary_advance_erp_pickers_mixin.dart';
import '../../../providers/salaryAdvanceProviders/salary_advance_management_provider.dart';
import '../../../utils/input_formatting.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/salary_advance_payment_section.dart';
import '../utils/salary_advance_utils.dart';

/// Bulk-disburses the salary advances a list screen selected in selection
/// mode — `POST /salary-advances/disburse-batch/`. See
/// `SalaryAdvanceManagementProvider.disburseSelected` for the request side.
///
/// Each row is paid its own `disbursed_amount` (everything that is left unless
/// lowered, to pay part now and the rest later). Everything else is
/// batch-wide, except a CHEQUE batch's per-item payee (derived from
/// `item.employeeName`, never user-entered) — `cheque_number` is left
/// empty so the backend consumes the next available leaf, and every item
/// carries the batch's user-chosen `cheque_date`. The batch posts one voucher.
///
/// The payment form itself (method, ERP accounts, cheque book) is
/// [SalaryAdvancePaymentSection], shared with the details screen's single
/// disburse.
class SalaryAdvanceBulkDisburseModal extends StatefulWidget {
  final int companyId;
  final List<SalaryAdvanceListItemModel> items;

  const SalaryAdvanceBulkDisburseModal({
    super.key,
    required this.companyId,
    required this.items,
  });

  @override
  State<SalaryAdvanceBulkDisburseModal> createState() =>
      _SalaryAdvanceBulkDisburseModalState();
}

class _SalaryAdvanceBulkDisburseModalState
    extends State<SalaryAdvanceBulkDisburseModal> {
  // Advances are usually handed over in cash.
  final _payment = SalaryAdvancePaymentController(
    initialMethod: SalaryAdvancePaymentMethod.cash,
  );
  bool _submitting = false;

  /// What to pay each advance now, by advance id. It starts at everything that
  /// is left, and can be lowered to pay part now and the rest later.
  late final Map<int, TextEditingController> _amounts;

  @override
  void initState() {
    super.initState();
    _amounts = {
      for (final item in widget.items)
        item.id: TextEditingController(text: item.outstandingToDisburse)
          ..addListener(_rebuild),
    };
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _payment.dispose();
    for (final controller in _amounts.values) {
      controller.dispose();
    }
    super.dispose();
  }

  double _leftOf(SalaryAdvanceListItemModel item) =>
      double.tryParse(item.outstandingToDisburse) ?? 0;

  String? _errorOf(SalaryAdvanceListItemModel item) =>
      disbursementAmountError(_amounts[item.id]!.text, _leftOf(item));

  double _payNow(SalaryAdvanceListItemModel item) =>
      _errorOf(item) == null ? double.parse(_amounts[item.id]!.text.trim()) : 0;

  Map<String, dynamic> _buildPayload() {
    final isCheque = _payment.isCheque;
    return {
      'items': [
        for (final item in widget.items)
          {
            'id': item.id,
            // Per row: one figure for everyone would overpay the small
            // advances or be refused by the large ones.
            'disbursed_amount': _amounts[item.id]!.text.trim(),
            if (isCheque)
              'cheque': {
                'cheque_number': '',
                'cheque_date': _payment.chequeDateController.text.trim(),
                'payee_name': item.employeeName,
              },
          },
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

    for (final item in widget.items) {
      final error = _errorOf(item);
      if (error != null) {
        CustomToast.showToast(
          '${item.employeeName}: $error',
          type: ToastType.warning,
        );
        return;
      }
    }
    final problem = _payment.validate();
    if (problem != null) {
      CustomToast.showToast(problem, type: ToastType.warning);
      return;
    }

    setState(() => _submitting = true);
    final success = await context
        .read<SalaryAdvanceManagementProvider>()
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
              title: 'Disburse Selected',
              onClose: () => Navigator.pop(context),
            ),
            _buildBody(context),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    final provider = context.read<SalaryAdvanceManagementProvider>();
    final totalNow = widget.items.fold<double>(
      0,
      (sum, item) => sum + _payNow(item),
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
              '${widget.items.length} advance(s) selected  •  Paying now ${formatAmount(totalNow.toString())}  •  1 voucher for this batch',
              style: Theme.of(
                context,
              ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 16),

          for (final item in widget.items) ...[
            _AmountRow(
              item: item,
              controller: _amounts[item.id]!,
              error: _errorOf(item),
              payNow: _payNow(item),
            ),
            const SizedBox(height: 12),
          ],
          const SizedBox(height: 4),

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
          const SizedBox(height: 12),
          InfoCard(
            info:
                "The batch posts one voucher in Submitted status, which moves no balance until Accounting posts it. Payroll recovers what has been disbursed so far, from each advance's recovery period on.",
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

/// One selected advance in the bulk sheet: what is left, what to pay now and
/// what will be left after.
class _AmountRow extends StatelessWidget {
  final SalaryAdvanceListItemModel item;
  final TextEditingController controller;
  final String? error;
  final double payNow;

  const _AmountRow({
    required this.item,
    required this.controller,
    required this.error,
    required this.payNow,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final left = double.tryParse(item.outstandingToDisburse) ?? 0;
    final after = (left - payNow).clamp(0, double.infinity).toDouble();
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: Theme.of(context).dividerColor),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: [
          Text(
            item.employeeName.isEmpty ? '—' : item.employeeName,
            style: textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
          ),
          Text(
            // One employee can have an advance in several periods, often for
            // the same amount: the period tells the rows apart.
            '${item.employeeId}'
            '${item.recoveryPeriodName.isEmpty ? '' : '  •  ${item.recoveryPeriodName}'}'
            '  •  Left to disburse: ${formatAmount(item.outstandingToDisburse)}',
            style: textTheme.labelLarge,
          ),
          CustomTextFormField(
            isDense: true,
            controller: controller,
            label: 'Pay now',
            hint: 'e.g. ${item.outstandingToDisburse}',
            errorText: error,
            textInputType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              InputFormatting.toDecimalPlaces(decimalPlaces: 2),
            ],
          ),
          Text(
            'Left after: ${formatAmount(after.toString())}',
            style: textTheme.labelMedium,
          ),
        ],
      ),
    );
  }
}

/// A CHEQUE batch writes one cheque per employee, payee-named automatically —
/// shown as a read-only chip list so there's nothing per-item to edit.
class _ChequeRecipients extends StatelessWidget {
  final List<SalaryAdvanceListItemModel> items;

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

// ── Single disburse (details screen) ─────────────────────────────────────────

/// Pays out one approved advance — `POST /salary-advances/{pk}/disburse/` — or,
/// with a different [title], one approved loan (`POST /loan/{pk}/disburse/`):
/// the payment is the same form, and the caller supplies the request.
///
/// [onSubmit] runs the request and answers whether it succeeded; the modal
/// stays open on a failure (ERP's message names the account to set or the
/// employee missing a cost centre, and the advance is untouched, so retyping
/// the whole form would be a cost for nothing) and closes on success.
class SalaryAdvanceDisburseModal extends StatefulWidget {
  final int companyId;
  final String employeeName;
  final String employeeId;

  /// What is still to be paid out (`outstanding_to_disburse`), which is also
  /// the amount offered by default and the ceiling for what may be sent.
  final String outstanding;
  final SalaryAdvanceErpPickersMixin pickers;
  final Future<bool> Function(Map<String, dynamic> payload) onSubmit;
  final String title;

  /// The payment method the form opens on.
  final SalaryAdvancePaymentMethod initialMethod;

  /// When recovery from salary starts, for the note under the form.
  final String recoveryNote;

  const SalaryAdvanceDisburseModal({
    super.key,
    required this.companyId,
    required this.employeeName,
    required this.employeeId,
    required this.outstanding,
    required this.pickers,
    required this.onSubmit,
    this.title = 'Disburse Salary Advance',
    this.initialMethod = SalaryAdvancePaymentMethod.bank,
    this.recoveryNote =
        'Recovery from salary starts as soon as the disbursement is recorded',
  });

  @override
  State<SalaryAdvanceDisburseModal> createState() =>
      _SalaryAdvanceDisburseModalState();
}

class _SalaryAdvanceDisburseModalState
    extends State<SalaryAdvanceDisburseModal> {
  late final _payment = SalaryAdvancePaymentController(
    initialMethod: widget.initialMethod,
  );
  final _amountController = TextEditingController();
  bool _submitting = false;

  double get _outstanding => double.tryParse(widget.outstanding) ?? 0;

  @override
  void initState() {
    super.initState();
    if (_outstanding > 0) _amountController.text = widget.outstanding;
    _payment.payeeNameController.text = widget.employeeName;
  }

  @override
  void dispose() {
    _payment.dispose();
    _amountController.dispose();
    super.dispose();
  }

  Map<String, dynamic> _buildPayload() {
    return {
      'disbursed_amount': _amountController.text.trim(),
      ..._payment.baseFields(),
      // Read from a nested object (flat cheque fields are ignored, so the book
      // and payee would be lost).
      if (_payment.isCheque)
        'cheque': {
          'cheque_book_id': _payment.chequeBookId,
          // Left empty so the backend consumes the book's next free leaf.
          'cheque_number': '',
          'cheque_date': _payment.chequeDateController.text.trim(),
          'payee_name': _payment.payeeNameController.text.trim().isEmpty
              ? widget.employeeName
              : _payment.payeeNameController.text.trim(),
          'is_post_dated': _payment.isPostDated,
        },
    };
  }

  Future<void> _submit() async {
    final amount = double.tryParse(_amountController.text.trim());
    if (amount == null || amount <= 0) {
      CustomToast.showToast(
        'Please enter a valid amount',
        type: ToastType.warning,
      );
      return;
    }
    if (amount > _outstanding) {
      CustomToast.showToast(
        'Only ${formatAmount(widget.outstanding)} is left to disburse',
        type: ToastType.warning,
      );
      return;
    }
    final problem = _payment.validate();
    if (problem != null) {
      CustomToast.showToast(problem, type: ToastType.warning);
      return;
    }

    setState(() => _submitting = true);
    final success = await widget.onSubmit(_buildPayload());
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
              title: widget.title,
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(children: _buildChildren(context)),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildChildren(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return [
      Container(
        padding: const EdgeInsets.all(12),
        decoration: ShapeDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 2,
          children: [
            Text(
              widget.employeeName.isEmpty ? '—' : widget.employeeName,
              style: textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            if (widget.employeeId.isNotEmpty)
              Text(widget.employeeId, style: textTheme.labelMedium),
            Text(
              'Still to disburse: ${formatAmount(widget.outstanding)}',
              style: textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),

      CustomTextFormField(
        isRequired: true,
        controller: _amountController,
        label: 'Amount',
        hint: 'e.g. ${widget.outstanding}',
        textInputType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [InputFormatting.toDecimalPlaces(decimalPlaces: 2)],
      ),
      Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(
          'Lower it to pay part now and the rest later.',
          style: textTheme.labelLarge,
        ),
      ),
      const SizedBox(height: 16),

      SalaryAdvancePaymentSection(
        controller: _payment,
        pickers: widget.pickers,
        companyId: widget.companyId,
        chequeExtras: CustomTextFormField(
          controller: _payment.payeeNameController,
          label: 'Payee Name',
          hint: widget.employeeName,
        ),
      ),
      const SizedBox(height: 16),

      InfoCard(
        info:
            'This posts the accounting voucher first and records the disbursement only if it succeeds. The voucher is created in Submitted status and moves no balance until Accounting posts it. ${widget.recoveryNote} — if the ledger refuses, nothing is changed and the reason is shown.',
        color: Colors.blue,
        fontSize: textTheme.labelLarge?.fontSize,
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
        label: const Text('Confirm Disbursement'),
      ),
    ];
  }
}
