import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/loan/loan_settlement_models.dart';
import '../../../repositories/loanRepositories/loan_settlement_repository.dart';
import '../../../utils/error_message.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/app_pickers.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../../payroll/utils/payroll_disbursement_utils.dart';
import '../../payroll/utils/payroll_disbursement_widgets.dart';
import '../utils/loan_settlement_widgets.dart';
import '../utils/loan_utils.dart' show trimTrailingZeros;

/// Asks for a settlement of one of the employee's loans, or changes a Draft
/// ([initial]). Like every form modal it saves nothing: it pops the request
/// body for the caller. What is owed is worked out by the server for the day
/// chosen, so the figures here are the ones the request will be held to.
class LoanSettlementFormModal extends StatefulWidget {
  final int loanId;
  final LoanSettlementDetails? initial;

  const LoanSettlementFormModal({
    super.key,
    required this.loanId,
    this.initial,
  });

  @override
  State<LoanSettlementFormModal> createState() =>
      _LoanSettlementFormModalState();
}

class _LoanSettlementFormModalState extends State<LoanSettlementFormModal> {
  final _amount = TextEditingController();
  final _date = TextEditingController();
  final _reason = TextEditingController();

  late DateTime _paymentDate;
  late String _type;
  late String _reschedule;
  late String _method;

  LoanSettlementQuote? _quote;
  String? _quoteError;
  int _quoteToken = 0;

  bool get _isEdit => widget.initial != null;
  bool get _isFull => _type == SettlementType.full;
  double get _typed => double.tryParse(_amount.text.trim()) ?? 0;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _type = initial?.settlementType ?? SettlementType.full;
    _reschedule =
        initial?.rescheduleOption ?? SettlementReschedule.finishSooner;
    _method = initial?.preferredPaymentMethod ?? '';
    _reason.text = initial?.reason ?? '';
    if (initial != null && !initial.isFull) {
      _amount.text = trimTrailingZeros(initial.amount.toString());
    }
    _paymentDate = initial?.settlementDate ?? DateTime.now();
    _date.text = payrollApiDate(_paymentDate);
    _amount.addListener(() => setState(() {}));
    _loadQuote();
  }

  @override
  void dispose() {
    _amount.dispose();
    _date.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _loadQuote() async {
    final token = ++_quoteToken;
    LoanSettlementQuote? quote;
    String? error;
    try {
      quote = await context.read<LoanSettlementRepository>().fetchQuote(
        loanId: widget.loanId,
        date: _date.text,
        settlementType: _type,
      );
    } catch (e) {
      error = describeError(e, fallback: 'Failed to work out what is owed');
    }
    // Only the answer to the last question counts.
    if (!mounted || token != _quoteToken) return;
    setState(() {
      _quote = quote;
      _quoteError = error;
    });
  }

  void _askAgain(VoidCallback change) {
    setState(() {
      change();
      _quote = null;
      _quoteError = null;
    });
    _loadQuote();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showAppDatePicker(
      context: context,
      initialDate: _paymentDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 5, 12, 31),
    );
    if (picked == null || !mounted) return;
    _askAgain(() {
      _paymentDate = picked;
      _date.text = payrollApiDate(picked);
    });
  }

  /// Why the server would refuse this, found before asking it.
  String? _blocked(LoanSettlementQuote quote) {
    if (!quote.canSettle) {
      return 'This loan has nothing left to settle, or has not been paid out yet.';
    }
    final open = quote.openSettlementId;
    if (open != null && open != widget.initial?.id) {
      return 'This loan already has an open settlement (#$open). Finish or cancel it first.';
    }
    if (_isFull && quote.undisbursed > 0) {
      return '${payrollMoney(quote.undisbursed)} of this loan has not been paid out yet, so it cannot be settled in full. Make a part payment instead.';
    }
    return null;
  }

  String? _amountProblem(LoanSettlementQuote quote) {
    if (_isFull || _amount.text.trim().isEmpty) return null;
    if (_typed <= 0) return 'Enter an amount above zero.';
    if (_typed >= quote.fullPayoff) {
      return 'That pays the whole loan (${payrollMoney(quote.fullPayoff)}). Choose "Pay in full" instead.';
    }
    return null;
  }

  void _save() {
    if (!_isFull && _typed <= 0) {
      CustomToast.showToast(
        'Enter an amount above zero.',
        type: ToastType.warning,
      );
      return;
    }
    Navigator.pop(context, <String, dynamic>{
      if (!_isEdit) 'loan': widget.loanId,
      'settlement_type': _type,
      'settlement_date': _date.text,
      'preferred_payment_method': _method,
      'reason': _reason.text.trim(),
      // The server prices a full settlement itself.
      if (!_isFull) ...{
        'amount': _amount.text.trim(),
        'reschedule_option': _reschedule,
      },
    });
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 8,
          bottom: MediaQuery.viewInsetsOf(context).bottom + 8,
        ),
        child: CustomScrollView(
          slivers: [
            ModalHeaderSliverAppBar(
              icon: Icons.price_check_rounded,
              title: _isEdit ? 'Edit Settlement' : 'Settle Loan',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(children: _fields(context)),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _fields(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final quote = _quote;
    final blocked = quote == null ? null : _blocked(quote);
    final amountProblem = quote == null ? null : _amountProblem(quote);
    return [
      SegmentedButton<String>(
        showSelectedIcon: false,
        segments: const [
          ButtonSegment(value: SettlementType.full, label: Text('Pay in full')),
          ButtonSegment(
            value: SettlementType.partial,
            label: Text('Part payment'),
          ),
        ],
        selected: {_type},
        onSelectionChanged: (value) => _askAgain(() => _type = value.first),
      ),
      const SizedBox(height: 16),
      CustomTextFormField(
        isRequired: true,
        controller: _date,
        label: 'Payment Date',
        hint: 'Select date',
        isReadOnly: true,
        suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
        onTap: _pickDate,
      ),
      if (!_isFull) ...[
        const SizedBox(height: 16),
        CustomTextFormField(
          isRequired: true,
          controller: _amount,
          label: 'Amount',
          hint: 'How much you will pay',
          textInputType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
          ],
          errorText: amountProblem,
        ),
        const SizedBox(height: 16),
        Text('After this payment', style: text.labelLarge),
        RadioGroup<String>(
          groupValue: _reschedule,
          onChanged: (value) =>
              setState(() => _reschedule = value ?? _reschedule),
          child: const Column(
            children: [
              RadioListTile<String>(
                contentPadding: EdgeInsets.zero,
                value: SettlementReschedule.finishSooner,
                title: Text('Finish sooner'),
                subtitle: Text('Same monthly installment, fewer months'),
              ),
              RadioListTile<String>(
                contentPadding: EdgeInsets.zero,
                value: SettlementReschedule.payLess,
                title: Text('Pay less each month'),
                subtitle: Text('Same end date, smaller installment'),
              ),
            ],
          ),
        ),
      ],
      const SizedBox(height: 16),
      if (_quoteError case final error?) ...[
        PayrollNote(
          icon: Icons.error_outline_rounded,
          text: error,
          color: Theme.of(context).colorScheme.error,
        ),
        TextButton.icon(
          onPressed: () => _askAgain(() {}),
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('Retry'),
        ),
      ] else if (quote == null)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 24),
          child: Center(child: CircularProgressIndicator.adaptive()),
        )
      else if (blocked != null)
        PayrollNote(
          icon: Icons.block_rounded,
          text: blocked,
          color: Colors.orange,
        )
      else
        LoanSettlementQuoteCard(
          quote: quote,
          partAmount: _isFull ? null : _typed,
        ),
      const SizedBox(height: 16),
      Text('How you will pay (optional)', style: text.labelLarge),
      const SizedBox(height: 8),
      SegmentedButton<String>(
        showSelectedIcon: false,
        emptySelectionAllowed: true,
        segments: [
          for (final method in const ['BANK', 'CASH', 'CHEQUE'])
            ButtonSegment(
              value: method,
              label: Text(payrollMethodLabel(method)),
            ),
        ],
        selected: {if (_method.isNotEmpty) _method},
        onSelectionChanged: (value) =>
            setState(() => _method = value.isEmpty ? '' : value.first),
      ),
      const SizedBox(height: 16),
      CustomTextFormField(
        controller: _reason,
        label: 'Reason',
        hint: 'Anything your approver should know (optional)',
        minLines: 2,
        maxLines: 4,
      ),
      const SizedBox(height: 24),
      ElevatedButton.icon(
        onPressed: quote == null || blocked != null || amountProblem != null
            ? null
            : _save,
        icon: const Icon(Icons.save_rounded),
        // It is a Draft until it is submitted, so this does not say "submit".
        label: Text(_isEdit ? 'Save Changes' : 'Save Draft'),
      ),
    ];
  }
}
