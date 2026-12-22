import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/general/app_pickers.dart';

import '../../../models/payroll/payroll_disbursement_models.dart';
import '../../../models/salaryAdvance/salary_advance_management_models.dart';
import '../../../providers/salaryAdvanceProviders/salary_advance_erp_pickers_mixin.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../../salaryAdvance/utils/salary_advance_payment_section.dart';
import '../utils/payroll_batch_controller.dart';
import '../utils/payroll_cheque_leaf_picker.dart';
import '../utils/payroll_disbursement_utils.dart';
import '../utils/payroll_disbursement_widgets.dart';

Future<DateTime?> _pickDate(
  BuildContext context,
  DateTime initial, {
  DateTime? lastDate,
}) {
  final last = lastDate ?? DateTime(2100);
  return showAppDatePicker(
    context: context,
    initialDate: initial.isAfter(last) ? last : initial,
    firstDate: DateTime(2000),
    lastDate: last,
  );
}

/// Surfaces a failed on-open fetch — the open dropdown panel itself only shows
/// a spinner or "No options found".
void _toastLoadError(String? error) {
  if (error == null) return;
  CustomToast.showToast(error, type: ToastType.error);
}

Widget _help(BuildContext context, String text) => Padding(
  padding: const EdgeInsets.only(top: 4),
  child: Text(text, style: Theme.of(context).textTheme.labelLarge),
);

/// The three ways to pay, as chips.
class _MethodChips extends StatelessWidget {
  final SalaryAdvancePaymentMethod selected;
  final bool enabled;
  final ValueChanged<SalaryAdvancePaymentMethod> onSelected;

  const _MethodChips({
    required this.selected,
    required this.enabled,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final method in SalaryAdvancePaymentMethod.values)
          ChoiceChip(
            avatar: Icon(
              selected == method ? Icons.check : method.icon,
              size: selected == method ? 20 : 16,
              color: selected == method
                  ? Theme.of(context).chipTheme.checkmarkColor
                  : null,
            ),
            label: Text(method.label),
            selected: selected == method,
            showCheckmark: false,
            onSelected: enabled ? (_) => onSelected(method) : null,
          ),
      ],
    );
  }
}

// ── Step 3: Payment ─────────────────────────────────────────────────────────

/// Payment date, the batch's method and the account behind it — and, for a
/// cheque, the book it is written from.
///
/// The picker lists are loaded when their dropdown opens, from [pickers] (the
/// details provider); the account the company defaults to is selected on
/// entry. With overrides off the company has fixed the method and account, so
/// the fields are read-only.
class PayrollPaymentStep extends StatefulWidget {
  final PayrollBatchController controller;
  final SalaryAdvanceErpPickersMixin pickers;
  final int companyId;

  /// Loads the free pages of a cheque book. Without it the page is not
  /// chosen and the server writes on the book's next free one.
  final Future<List<PayrollChequeLeaf>> Function(String chequeBookId)?
  loadLeaves;

  /// The advice is pinned (the advice tab's own button): it cannot be removed.
  final bool lockAdvice;

  /// A letter was picked here, on the Payment step.
  final void Function(PayrollBankAdvice advice)? onAttachAdvice;

  /// The × on the attached letter: back to the batch as it was.
  final VoidCallback? onDetachAdvice;

  /// Raise a letter from this very batch. `null` hides the button (no
  /// permission, or a batch that is already a letter).
  final VoidCallback? onCreateAdvice;

  /// One salary being paid (the single pay window): no bank advice and no
  /// choice between one cheque and one each.
  final bool singlePayee;

  /// Leave attaching a bank advice off a batch of several (a locked batch);
  /// its reference can still be typed.
  final bool hideAdvice;

  const PayrollPaymentStep({
    super.key,
    required this.controller,
    required this.pickers,
    required this.companyId,
    this.loadLeaves,
    this.lockAdvice = false,
    this.onAttachAdvice,
    this.onDetachAdvice,
    this.onCreateAdvice,
    this.singlePayee = false,
    this.hideAdvice = false,
  });

  @override
  State<PayrollPaymentStep> createState() => _PayrollPaymentStepState();
}

class _PayrollPaymentStepState extends State<PayrollPaymentStep> {
  final _dateController = TextEditingController();
  final _chequeDateController = TextEditingController();
  final _bankSearch = TextEditingController();
  final _cashSearch = TextEditingController();
  final _chequeBookSearch = TextEditingController();
  final _adviceSearch = TextEditingController();

  PayrollBatchController get c => widget.controller;

  @override
  void initState() {
    super.initState();
    _syncDates();
    c.addListener(_syncDates);
  }

  @override
  void dispose() {
    c.removeListener(_syncDates);
    _dateController.dispose();
    _chequeDateController.dispose();
    _bankSearch.dispose();
    _cashSearch.dispose();
    _chequeBookSearch.dispose();
    _adviceSearch.dispose();
    super.dispose();
  }

  void _syncDates() {
    _dateController.text = payrollApiDate(c.paymentDate);
    _chequeDateController.text = payrollApiDate(c.chequeDate ?? c.paymentDate);
  }

  Future<void> _loadBankAccounts() async {
    await widget.pickers.loadErpBankAccounts(companyId: widget.companyId);
    _toastLoadError(widget.pickers.erpBankAccountsError);
  }

  Future<void> _loadCashAccounts() async {
    await widget.pickers.loadErpCashAccounts(companyId: widget.companyId);
    _toastLoadError(widget.pickers.erpCashAccountsError);
  }

  /// Scoped to the picked bank account when there is one, otherwise lists the
  /// cheque books of every bank account.
  Future<void> _loadChequeBooks() async {
    await widget.pickers.loadErpChequeBooks(
      companyId: widget.companyId,
      bankAccountId: c.bankAccountId,
    );
    _toastLoadError(widget.pickers.erpChequeBooksError);
  }

  /// The company default has to show even before the list is opened, or the
  /// field would look empty while the form went on sending the id.
  List<SalaryAdvanceErpBankAccountModel> _bankItems() {
    final items = [...widget.pickers.erpBankAccounts];
    final id = c.bankAccountId;
    if (id != null && !items.any((a) => a.id == id)) {
      items.insert(
        0,
        SalaryAdvanceErpBankAccountModel(
          id: id,
          bankName: 'Default account',
          accountNumber: id,
          isDefault: true,
        ),
      );
    }
    return items;
  }

  List<SalaryAdvanceErpCashAccountModel> _cashItems() {
    final items = [...widget.pickers.erpCashAccounts];
    final id = c.cashAccountId;
    if (id != null && !items.any((a) => a.id == id)) {
      items.insert(
        0,
        SalaryAdvanceErpCashAccountModel(
          id: id,
          code: id,
          name: 'Default cash account',
          isDefault: true,
        ),
      );
    }
    return items;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([c, widget.pickers]),
      builder: (context, _) {
        final enabled = c.allowOverride;
        final pickers = widget.pickers;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CustomTextFormField(
              isRequired: true,
              controller: _dateController,
              label: 'Payment Date',
              hint: 'Select date',
              isReadOnly: true,
              suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
              onTap: () async {
                // The voucher date: never later than today. A cheque's own
                // date may be (post-dated).
                final picked = await _pickDate(
                  context,
                  c.paymentDate,
                  lastDate: DateTime.now(),
                );
                if (picked != null) c.setPaymentDate(picked);
              },
            ),
            _help(
              context,
              'Becomes the voucher date: the ledger date the disbursement '
              'voucher posts on, and the month its voucher number is issued in.',
            ),
            const SizedBox(height: 16),
            if (!widget.singlePayee) ...[
              if (widget.hideAdvice)
                ..._adviceReferenceField(context)
              else
                ..._adviceSection(context),
              const SizedBox(height: 16),
            ],
            Text(
              'Payment Method',
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const SizedBox(height: 8),
            _MethodChips(
              selected: c.method,
              enabled: enabled,
              onSelected: (m) {
                c.setMethod(m);
                pickers.clearErpChequeBooks();
              },
            ),
            _help(
              context,
              !enabled
                  ? 'This company requires payroll to be disbursed by the '
                        'configured method.'
                  : widget.singlePayee
                  ? 'How this salary is paid.'
                  : 'Applies to everyone in this batch except the exceptions '
                        'added on the next step.',
            ),
            const SizedBox(height: 16),
            if (c.method == SalaryAdvancePaymentMethod.cash) ...[
              EntityFilterDropdown<SalaryAdvanceErpCashAccountModel>(
                label: 'Cash Account',
                icon: Icons.payments_outlined,
                defaultValue: 'Company Default Cash Account',
                enabled: enabled,
                searchController: _cashSearch,
                filterLocally: true,
                onOpen: _loadCashAccounts,
                isLoading:
                    pickers.erpCashAccountsStatus == DataUiStatus.loading,
                items: _cashItems(),
                displayText: (a) => a.displayName,
                idOf: (a) => a.id,
                selectedId: c.cashAccountId,
                onChanged: (id) => c.setCashAccount(id as String?),
              ),
              _help(
                context,
                "Which float the money comes out of. A site office's cash is "
                "not head office's, and posting both to one account makes "
                'neither countable.',
              ),
            ] else ...[
              EntityFilterDropdown<SalaryAdvanceErpBankAccountModel>(
                label: c.method == SalaryAdvancePaymentMethod.cheque
                    ? 'Drawn On'
                    : 'Paid From',
                icon: Icons.account_balance_outlined,
                defaultValue: c.method == SalaryAdvancePaymentMethod.cheque
                    ? 'Any Bank Account'
                    : 'Company Default Payroll Account',
                enabled: enabled,
                searchController: _bankSearch,
                filterLocally: true,
                onOpen: _loadBankAccounts,
                isLoading:
                    pickers.erpBankAccountsStatus == DataUiStatus.loading,
                items: _bankItems(),
                displayText: (a) => a.displayName,
                idOf: (a) => a.id,
                selectedId: c.bankAccountId,
                onChanged: (id) {
                  c.setBankAccount(id as String?);
                  // The loaded books belong to the previous account.
                  pickers.clearErpChequeBooks();
                },
              ),
              _help(
                context,
                "Which account the money leaves — this is what next month's "
                'bank reconciliation is done against. Leave blank to use the '
                'company default.',
              ),
            ],
            if (c.method == SalaryAdvancePaymentMethod.cheque) ...[
              const SizedBox(height: 16),
              ..._chequeFields(context),
            ],
            if (!enabled) ...[
              const SizedBox(height: 16),
              const PayrollNote(
                icon: Icons.lock_outline_rounded,
                text:
                    'Method and account are fixed in Payroll Disbursement '
                    'Settings for this company.',
              ),
            ],
          ],
        );
      },
    );
  }

  /// The bank advice this batch pays, if any. Pick one, raise one from this very
  /// batch, or leave it free text (a letter written outside the system).
  /// Attaching makes the letter's schedule the batch — the same advice mode the
  /// Employees step's picker turns on — so the letter and the payment can never
  /// name two different sets of people. The × puts the batch back.
  List<Widget> _adviceSection(BuildContext context) {
    final theme = Theme.of(context);
    final attached = c.sourceMode == PayrollBatchSource.advice
        ? c.selectedAdvice
        : null;
    final onCreate = widget.onCreateAdvice;

    return [
      Text('Bank Advice', style: theme.textTheme.labelLarge),
      const SizedBox(height: 8),
      if (attached != null)
        Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
          decoration: ShapeDecoration(
            color: theme.colorScheme.surfaceContainerHighest.withAlpha(120),
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: Row(
            children: [
              const Icon(Icons.description_outlined, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 2,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          attached.referenceNo,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        OutlinedChip(
                          label: attached.isDraft
                              ? 'Draft'
                              : (attached.statusDisplay.isEmpty
                                    ? attached.status
                                    : attached.statusDisplay),
                          color: attached.isDraft ? Colors.grey : Colors.blue,
                          fontSize: theme.textTheme.labelLarge?.fontSize,
                        ),
                      ],
                    ),
                    Text(
                      c.adviceLoading
                          ? 'Loading…'
                          : '${attached.employeeCount} employee(s) · '
                                '${payrollMoney(attached.totalAmount)}',
                      style: theme.textTheme.labelLarge,
                    ),
                  ],
                ),
              ),
              if (!widget.lockAdvice)
                IconButton(
                  tooltip: 'Remove the advice — back to the batch you chose',
                  onPressed: widget.onDetachAdvice,
                  icon: const Icon(
                    Icons.cancel_outlined,
                    color: AppTheme.dangerColor,
                  ),
                ),
            ],
          ),
        )
      else ...[
        EntityFilterDropdown<PayrollBankAdvice>(
          label: 'Pay against a bank advice',
          icon: Icons.description_outlined,
          defaultValue: c.payableAdvices.isEmpty
              ? 'No issued or draft advice for this run'
              : 'Pay against a bank advice…',
          enabled: c.payableAdvices.isNotEmpty && !widget.lockAdvice,
          searchController: _adviceSearch,
          filterLocally: true,
          items: c.payableAdvices,
          displayText: (a) => a.optionLabel(payrollMoney),
          idOf: (a) => a.id,
          selectedId: null,
          onChanged: (id) {
            final advice = c.payableAdvices
                .where((a) => a.id == id)
                .firstOrNull;
            if (advice != null) widget.onAttachAdvice?.call(advice);
          },
        ),
        if (onCreate != null) ...[
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.tonalIcon(
              onPressed: c.selected.isEmpty ? null : onCreate,
              icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
              label: const Text('Create bank advice'),
            ),
          ),
        ],
      ],
      _help(
        context,
        attached == null
            ? 'Optional. Attach a letter to have it tracked and marked '
                  'disbursed, or create one from this batch — part-payments '
                  'included.'
            : attached.isDraft
            ? 'Will be issued when you disburse. The letter is the batch: '
                  'exactly the people and amounts it instructs the bank to '
                  'pay.'
            : 'The letter is the batch: exactly the people and amounts it '
                  'instructs the bank to pay. It is marked disbursed once '
                  'every line is paid.',
      ),
      if (attached != null && c.partLineCount > 0) ...[
        const SizedBox(height: 8),
        PayrollNote(
          icon: Icons.info_outline_rounded,
          color: Colors.blue,
          text:
              '${c.partLineCount} line(s) on this advice pay part of what is '
              'owed. The rest stays outstanding for a later batch.',
        ),
      ],
      if (attached != null && c.keptPartPaymentCount > 0) ...[
        const SizedBox(height: 8),
        const PayrollNote(
          icon: Icons.warning_amber_rounded,
          color: Colors.orange,
          text:
              'The amounts now come from the advice. Your part-payments are '
              'kept and come back if you remove it.',
        ),
      ],
      if (attached == null) ...[
        const SizedBox(height: 16),
        ..._adviceReferenceField(context),
      ],
    ];
  }

  /// The letter's reference typed by hand, for the voucher narration.
  List<Widget> _adviceReferenceField(BuildContext context) => [
    CustomTextFormField(
      controller: c.adviceRefController,
      label: 'Bank Advice Reference',
      hint: 'Optional — appears on the voucher narration',
    ),
    _help(context, 'Narration only — for a letter written outside the system.'),
  ];

  List<Widget> _chequeFields(BuildContext context) {
    final pickers = widget.pickers;
    final enabled = c.allowOverride;
    return [
      if (!widget.singlePayee) ...[
        Text('Cheque Scope', style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              label: const Text('One cheque for the batch'),
              selected: c.chequeMode == payrollChequeConsolidated,
              onSelected: (_) => c.setChequeMode(payrollChequeConsolidated),
            ),
            ChoiceChip(
              label: const Text('One cheque per employee'),
              selected: c.chequeMode == payrollChequePerEmployee,
              onSelected: (_) => c.setChequeMode(payrollChequePerEmployee),
            ),
          ],
        ),
        const SizedBox(height: 16),
      ],
      EntityFilterDropdown<SalaryAdvanceErpChequeBookModel>(
        isRequired: true,
        label: 'Cheque Book',
        icon: Icons.receipt_long_outlined,
        defaultValue: 'Select Cheque Book',
        enabled: enabled,
        searchController: _chequeBookSearch,
        filterLocally: true,
        onOpen: _loadChequeBooks,
        isLoading: pickers.erpChequeBooksStatus == DataUiStatus.loading,
        items: pickers.erpChequeBooks,
        displayText: (b) => b.displayName,
        idOf: (b) => b.id,
        selectedId: c.chequeBookId,
        onChanged: (id) {
          final book = pickers.erpChequeBooks
              .where((b) => b.id == id)
              .firstOrNull;
          // The book belongs to one account, so choosing it settles "Drawn On".
          c.setChequeBook(
            id as String?,
            bankAccountOfBook: book?.bankAccountId,
          );
        },
      ),
      if (c.chequeBookId == null) ...[
        const SizedBox(height: 12),
        const PayrollNote(
          icon: Icons.info_outline_rounded,
          color: Colors.amber,
          text:
              'Choose a cheque book. The cheque numbers come off its free '
              'leaves, so one has to be named before any cheque can be written.',
        ),
      ] else if (widget.loadLeaves != null && c.batchChequeCount > 0) ...[
        const SizedBox(height: 16),
        PayrollChequeLeafPicker(
          chequeBookId: c.chequeBookId,
          loadLeaves: widget.loadLeaves!,
          multiple: c.batchPerEmployee,
          count: c.batchPerEmployee ? c.batchChequeCount : 1,
          value: c.batchPerEmployee ? c.chequeLeafIds : [?c.chequeLeafId],
          enabled: enabled,
          onChanged: (ids, labels) => c.batchPerEmployee
              ? c.setChequeLeaves(ids, labels)
              : c.setChequeLeaf(ids.firstOrNull, labels),
        ),
      ],
      const SizedBox(height: 16),
      CustomTextFormField(
        isRequired: true,
        controller: _chequeDateController,
        label: 'Cheque Date',
        hint: 'Select date',
        isReadOnly: true,
        suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
        onTap: () async {
          final picked = await _pickDate(
            context,
            c.chequeDate ?? c.paymentDate,
          );
          if (picked != null) c.setChequeDate(picked);
        },
      ),
      if (c.chequeMode != payrollChequePerEmployee) ...[
        const SizedBox(height: 16),
        CustomTextFormField(
          controller: c.payeeNameController,
          label: 'Payee Name',
          hint: 'Who the cheque is made out to',
        ),
      ] else
        _help(
          context,
          'Each cheque is made out to the employee it pays — one leaf each.',
        ),
      const SizedBox(height: 8),
      SwitchListTile.adaptive(
        dense: true,
        contentPadding: EdgeInsets.zero,
        value: c.isPostDated,
        onChanged: c.setPostDated,
        title: const Text('Post-dated cheque'),
      ),
      Text(
        'A post-dated cheque is recorded now and posts to the ledger on its '
        'due date, not today.',
        style: Theme.of(context).textTheme.labelLarge,
      ),
    ];
  }
}

// ── Step 4: Exceptions ──────────────────────────────────────────────────────

/// The few people paid differently from the rest. Starts empty: each exception
/// is added by name and given its own method and account, and cheque
/// exceptions are written from a cheque book of their own (one cheque each).
class PayrollExceptionsStep extends StatefulWidget {
  final PayrollBatchController controller;
  final SalaryAdvanceErpPickersMixin pickers;
  final int companyId;

  /// Loads the free pages of a cheque book; see [PayrollPaymentStep].
  final Future<List<PayrollChequeLeaf>> Function(String chequeBookId)?
  loadLeaves;

  const PayrollExceptionsStep({
    super.key,
    required this.controller,
    required this.pickers,
    required this.companyId,
    this.loadLeaves,
  });

  @override
  State<PayrollExceptionsStep> createState() => _PayrollExceptionsStepState();
}

class _PayrollExceptionsStepState extends State<PayrollExceptionsStep> {
  final _addSearch = TextEditingController();
  final _exceptionBookSearch = TextEditingController();
  final _exceptionDate = TextEditingController();

  PayrollBatchController get c => widget.controller;

  @override
  void initState() {
    super.initState();
    _syncDate();
    c.addListener(_syncDate);
  }

  @override
  void dispose() {
    c.removeListener(_syncDate);
    _addSearch.dispose();
    _exceptionBookSearch.dispose();
    _exceptionDate.dispose();
    super.dispose();
  }

  void _syncDate() {
    _exceptionDate.text = payrollApiDate(
      c.exceptionCheque.chequeDate ?? c.paymentDate,
    );
  }

  /// Exception cheques may be drawn on any account, so the list is every book,
  /// not the batch's account's.
  Future<void> _loadExceptionBooks() async {
    widget.pickers.clearErpChequeBooks();
    await widget.pickers.loadErpChequeBooks(companyId: widget.companyId);
    _toastLoadError(widget.pickers.erpChequeBooksError);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([c, widget.pickers]),
      builder: (context, _) {
        final rows = c.exceptionRows;
        final candidates = c.exceptionCandidates;
        final pickers = widget.pickers;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text.rich(
              TextSpan(
                children: [
                  const TextSpan(text: 'Everyone in this batch is paid by '),
                  TextSpan(
                    text: c.method.label,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const TextSpan(
                    text:
                        '. Add only the people paid differently — most batches '
                        'have none, so this step is usually a pass.',
                  ),
                ],
              ),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            EntityFilterDropdown<PayrollDisbursementRecord>(
              label: 'Add Exception',
              icon: Icons.person_add_alt_1_rounded,
              defaultValue: candidates.isEmpty
                  ? 'Everyone selected is already an exception'
                  : 'Search a selected employee to pay differently',
              enabled: candidates.isNotEmpty,
              searchController: _addSearch,
              filterLocally: true,
              items: candidates,
              displayText: (r) => '${r.employeeId} — ${r.employeeFullName}',
              idOf: (r) => r.employeeId,
              onChanged: (id) {
                final row = candidates
                    .where((r) => r.employeeId == id)
                    .firstOrNull;
                if (row != null) c.addException(row);
                _addSearch.clear();
              },
            ),
            const SizedBox(height: 12),
            if (rows.isEmpty)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 24),
                alignment: Alignment.center,
                decoration: ShapeDecoration(
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: Theme.of(context).dividerColor),
                  ),
                ),
                child: Text(
                  'No exceptions.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              )
            else
              for (final entry in rows)
                _ExceptionTile(
                  key: ValueKey(entry.key.employeeId),
                  controller: c,
                  pickers: pickers,
                  companyId: widget.companyId,
                  row: entry.key,
                  exception: entry.value,
                ),
            if (c.exceptionChequeCount > 0) ...[
              const SizedBox(height: 12),
              _exceptionChequePanel(context),
            ],
          ],
        );
      },
    );
  }

  Widget _exceptionChequePanel(BuildContext context) {
    final pickers = widget.pickers;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        color: Theme.of(
          context,
        ).colorScheme.surfaceContainerHighest.withAlpha(120),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${c.exceptionChequeCount} exception(s) are paid by cheque — one '
            'cheque each, made out to the employee, on the pages chosen below.',
            style: Theme.of(context).textTheme.labelLarge,
          ),
          const SizedBox(height: 12),
          EntityFilterDropdown<SalaryAdvanceErpChequeBookModel>(
            isRequired: true,
            label: 'Cheque Book',
            icon: Icons.receipt_long_outlined,
            defaultValue: 'Select Cheque Book',
            searchController: _exceptionBookSearch,
            filterLocally: true,
            onOpen: _loadExceptionBooks,
            isLoading: pickers.erpChequeBooksStatus == DataUiStatus.loading,
            items: pickers.erpChequeBooks,
            displayText: (b) => b.displayName,
            idOf: (b) => b.id,
            selectedId: c.exceptionCheque.chequeBookId,
            onChanged: (id) {
              final book = pickers.erpChequeBooks
                  .where((b) => b.id == id)
                  .firstOrNull;
              c.setExceptionChequeBook(
                id as String?,
                bankAccountOfBook: book?.bankAccountId,
              );
            },
          ),
          if (c.exceptionCheque.chequeBookId != null &&
              widget.loadLeaves != null) ...[
            const SizedBox(height: 12),
            PayrollChequeLeafPicker(
              chequeBookId: c.exceptionCheque.chequeBookId,
              loadLeaves: widget.loadLeaves!,
              multiple: true,
              count: c.exceptionChequeCount,
              value: c.exceptionCheque.leafIds,
              onChanged: c.setExceptionChequeLeaves,
            ),
          ],
          const SizedBox(height: 12),
          CustomTextFormField(
            controller: _exceptionDate,
            label: 'Cheque Date',
            hint: 'Select date',
            isReadOnly: true,
            suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
            onTap: () async {
              final picked = await _pickDate(
                context,
                c.exceptionCheque.chequeDate ?? c.paymentDate,
              );
              if (picked != null) c.setExceptionChequeDate(picked);
            },
          ),
          // A ListTile paints on the nearest Material; inside this tinted panel
          // that would be hidden behind the panel's own background.
          Material(
            type: MaterialType.transparency,
            child: SwitchListTile.adaptive(
              dense: true,
              contentPadding: EdgeInsets.zero,
              value: c.exceptionCheque.isPostDated,
              onChanged: c.setExceptionPostDated,
              title: const Text('Post-dated cheques'),
            ),
          ),
        ],
      ),
    );
  }
}

/// One exception: the person, their own method, and — for bank or cash — the
/// account it leaves from. Owns its dropdown's search box.
class _ExceptionTile extends StatefulWidget {
  final PayrollBatchController controller;
  final SalaryAdvanceErpPickersMixin pickers;
  final int companyId;
  final PayrollDisbursementRecord row;
  final PayrollPaymentException exception;

  const _ExceptionTile({
    super.key,
    required this.controller,
    required this.pickers,
    required this.companyId,
    required this.row,
    required this.exception,
  });

  @override
  State<_ExceptionTile> createState() => _ExceptionTileState();
}

class _ExceptionTileState extends State<_ExceptionTile> {
  final _accountSearch = TextEditingController();

  @override
  void dispose() {
    _accountSearch.dispose();
    super.dispose();
  }

  Future<void> _loadBank() async {
    await widget.pickers.loadErpBankAccounts(companyId: widget.companyId);
    _toastLoadError(widget.pickers.erpBankAccountsError);
  }

  Future<void> _loadCash() async {
    await widget.pickers.loadErpCashAccounts(companyId: widget.companyId);
    _toastLoadError(widget.pickers.erpCashAccountsError);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final pickers = widget.pickers;
    final exception = widget.exception;
    final row = widget.row;
    final theme = Theme.of(context);

    final Widget account;
    switch (exception.method) {
      case SalaryAdvancePaymentMethod.cheque:
        account = Text(
          'Written from the exception cheque book, below.',
          style: theme.textTheme.labelLarge,
        );
      case SalaryAdvancePaymentMethod.cash:
        account = EntityFilterDropdown<SalaryAdvanceErpCashAccountModel>(
          key: ValueKey('cash-${row.employeeId}'),
          label: 'Cash Account',
          icon: Icons.payments_outlined,
          defaultValue: 'Company default cash account',
          searchController: _accountSearch,
          filterLocally: true,
          onOpen: _loadCash,
          isLoading: pickers.erpCashAccountsStatus == DataUiStatus.loading,
          items: pickers.erpCashAccounts,
          displayText: (a) => a.displayName,
          idOf: (a) => a.id,
          selectedId: exception.cashAccountId,
          onChanged: (id) {
            final account = pickers.erpCashAccounts
                .where((a) => a.id == id)
                .firstOrNull;
            c.setExceptionAccount(
              row,
              id: id as String?,
              label: account?.displayName ?? '',
            );
          },
        );
      case SalaryAdvancePaymentMethod.bank:
        account = EntityFilterDropdown<SalaryAdvanceErpBankAccountModel>(
          key: ValueKey('bank-${row.employeeId}'),
          label: 'Paid From',
          icon: Icons.account_balance_outlined,
          defaultValue: 'Company default bank account',
          searchController: _accountSearch,
          filterLocally: true,
          onOpen: _loadBank,
          isLoading: pickers.erpBankAccountsStatus == DataUiStatus.loading,
          items: pickers.erpBankAccounts,
          displayText: (a) => a.displayName,
          idOf: (a) => a.id,
          selectedId: exception.bankAccountId,
          onChanged: (id) {
            final account = pickers.erpBankAccounts
                .where((a) => a.id == id)
                .firstOrNull;
            c.setExceptionAccount(
              row,
              id: id as String?,
              label: account?.displayName ?? '',
            );
          },
        );
    }

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${row.employeeId}  ${row.employeeFullName}',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        '${row.locationName} · ${payrollMoney(c.payAmountOf(row))}',
                        style: theme.textTheme.labelLarge,
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () => c.removeException(row),
                  child: const Text(
                    'Remove',
                    style: TextStyle(color: AppTheme.dangerColor),
                  ),
                ),
              ],
            ),
            _MethodChips(
              selected: exception.method,
              enabled: true,
              onSelected: (m) => c.setExceptionMethod(row, m),
            ),
            account,
          ],
        ),
      ),
    );
  }
}

// ── Step 5: Review ──────────────────────────────────────────────────────────

/// Totals by method and by location, the partial-payment and advice notes, the
/// grand total and — if the batch cannot go yet — why. The list of who is paid
/// follows as its own sliver (it can be thousands of rows).
class PayrollReviewSummary extends StatelessWidget {
  final PayrollBatchController controller;

  const PayrollReviewSummary({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final theme = Theme.of(context);
    final partial = c.partialRows;
    final blocking = c.blockingReason;

    Widget group(String title, List<Widget> rows) => Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: theme.dividerColor),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: [
          Text(
            title.toUpperCase(),
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          ...rows,
        ],
      ),
    );

    Widget line(String label, int count, double total) => Row(
      children: [
        Expanded(child: Text(label, style: theme.textTheme.bodySmall)),
        Text('$count', style: theme.textTheme.labelLarge),
        const SizedBox(width: 16),
        Text(
          payrollMoney(total),
          style: theme.textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        group('By method', [
          for (final m in c.byMethod) line(m.method.label, m.count, m.total),
        ]),
        group('By location', [
          for (final l in c.byLocation) line(l.location, l.count, l.total),
        ]),
        if (c.chequePageRows.isNotEmpty)
          group('Cheque pages', [
            for (final page in c.chequePageRows)
              Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 2,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(page.who, style: theme.textTheme.bodySmall),
                        if (page.tag == 'Exception')
                          OutlinedChip(
                            label: 'Exception',
                            color: Colors.orange,
                            fontSize: theme.textTheme.labelLarge?.fontSize,
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    page.page.isEmpty ? '—' : page.page,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
          ]),
        if (partial.isNotEmpty)
          PayrollNote(
            icon: Icons.pie_chart_outline_rounded,
            color: Colors.orange,
            text:
                '${partial.length} employee(s) are paid only part of what '
                'they are owed. Their salary stays unpaid — and their payslip '
                'unsent — until the rest is paid.',
          ),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: ShapeDecoration(
            color: Colors.green.withAlpha(25),
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('TOTAL', style: theme.textTheme.labelLarge),
                    Text(
                      '${c.selected.length} employee(s) · '
                      '${payrollApiDate(c.paymentDate)}'
                      '${partial.isEmpty ? '' : ' · ${partial.length} part-payment(s)'}'
                      '${c.exceptionRows.isEmpty ? '' : ' · ${c.exceptionRows.length} exception(s)'}',
                      style: theme.textTheme.labelLarge,
                    ),
                  ],
                ),
              ),
              Text(
                payrollMoney(c.selectedTotal),
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: Colors.green,
                ),
              ),
            ],
          ),
        ),
        if (c.sourceMode == PayrollBatchSource.advice)
          PayrollNote(
            icon: Icons.description_outlined,
            text:
                'Paying ${c.selected.length} of ${c.adviceRows.length} line(s) '
                'on ${c.adviceRefController.text}.'
                '${c.selected.length < c.adviceRows.length ? ' The advice stays Issued until the rest are paid.' : ''}'
                ' Each line is paid exactly what the letter told the bank.',
          ),
        if (blocking != null)
          PayrollNote(
            icon: Icons.warning_amber_rounded,
            color: Colors.orange,
            text: blocking,
          ),
        const PayrollNote(
          icon: Icons.info_outline_rounded,
          color: Colors.blue,
          text:
              'The voucher posts first; nobody is marked paid unless it '
              'succeeds. It is created in Submitted status and moves no '
              'ledger balance until Accounting posts it, along with the bank '
              'transactions and cheques it carries.',
        ),
        const SizedBox(height: 4),
        Text(
          'WHO IS PAID',
          style: theme.textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}

/// One person in the review list: what they are paid now, how, and any tag.
class PayrollReviewRow extends StatelessWidget {
  final PayrollBatchController controller;
  final PayrollDisbursementRecord row;

  const PayrollReviewRow({
    super.key,
    required this.controller,
    required this.row,
  });

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final theme = Theme.of(context);
    final pay = c.payAmountOf(row);
    final owed = payrollOwed(row);
    final isPartial = pay < owed - 0.001;
    final exception = c.overrides[row.employeeId];

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(
                  '${row.employeeId}  ${row.employeeFullName}',
                  style: theme.textTheme.bodySmall,
                ),
                Wrap(
                  spacing: 6,
                  runSpacing: 2,
                  children: [
                    Text(
                      '${c.methodOf(row).label} · ${row.locationName}',
                      style: theme.textTheme.labelLarge,
                    ),
                    if (exception != null)
                      OutlinedChip(
                        label: exception.accountLabel.isEmpty
                            ? 'exception'
                            : 'exception · ${exception.accountLabel}',
                        color: Colors.blue,
                        fontSize: theme.textTheme.labelLarge?.fontSize,
                      ),
                    if (isPartial)
                      OutlinedChip(
                        label: 'part · ${payrollMoney(owed - pay)} left',
                        color: Colors.orange,
                        fontSize: theme.textTheme.labelLarge?.fontSize,
                      ),
                  ],
                ),
              ],
            ),
          ),
          Text(
            payrollMoney(pay),
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}
