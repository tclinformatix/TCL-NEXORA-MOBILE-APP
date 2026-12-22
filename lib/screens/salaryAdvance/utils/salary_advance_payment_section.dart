import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/cards/info_cards.dart';
import 'package:nexora/widgets/general/app_pickers.dart';

import '../../../models/salaryAdvance/salary_advance_management_models.dart';
import '../../../providers/salaryAdvanceProviders/salary_advance_erp_pickers_mixin.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../../payroll/utils/payroll_cheque_leaf_picker.dart';
import '../../payroll/utils/payroll_cheque_leaves.dart';
import 'package:nexora/providers/safe_change_notifier.dart';
import '../../../utils/date_formats.dart';

enum SalaryAdvancePaymentMethod { bank, cash, cheque }

extension SalaryAdvancePaymentMethodX on SalaryAdvancePaymentMethod {
  String get apiValue => switch (this) {
    SalaryAdvancePaymentMethod.bank => 'BANK',
    SalaryAdvancePaymentMethod.cash => 'CASH',
    SalaryAdvancePaymentMethod.cheque => 'CHEQUE',
  };

  String get label => switch (this) {
    SalaryAdvancePaymentMethod.bank => 'Bank Transfer',
    SalaryAdvancePaymentMethod.cash => 'Cash',
    SalaryAdvancePaymentMethod.cheque => 'Cheque',
  };

  IconData get icon => switch (this) {
    SalaryAdvancePaymentMethod.bank => Icons.account_balance_outlined,
    SalaryAdvancePaymentMethod.cash => Icons.payments_outlined,
    SalaryAdvancePaymentMethod.cheque => Icons.receipt_long_outlined,
  };
}

String _formatDate(DateTime date) => dateFormat('yyyy-MM-dd').format(date);

/// The state of a disbursement form's payment half — date, reference, method,
/// the account / cheque-book choices and remarks — shared by the bulk modal
/// (list screen) and the single-disburse modal (details screen). Each modal
/// owns one, builds its own request from [baseFields], and adds what is
/// specific to it (the items and per-employee cheque payees for a batch; the
/// amount and a payee name for a single payout).
class SalaryAdvancePaymentController extends SafeChangeNotifier {
  final referenceNoController = TextEditingController();
  final remarksController = TextEditingController();
  final disbursementDateController = TextEditingController();
  final chequeDateController = TextEditingController();
  final payeeNameController = TextEditingController();
  final bankSearchController = TextEditingController();
  final cashSearchController = TextEditingController();
  final chequeBookSearchController = TextEditingController();

  SalaryAdvancePaymentMethod _method;
  DateTime _disbursementDate = DateTime.now();
  DateTime _chequeDate = DateTime.now();
  String? _bankAccountId;
  String? _cashAccountId;
  String? _chequeBookId;
  List<String> _chequeLeafIds = const [];

  /// `{pageId: pageNumber}` of the whole book, in page order.
  Map<String, String> _chequeLeafLabels = const {};
  bool _isPostDated = false;

  /// [initialMethod] is what the form opens on: advances are usually paid in
  /// cash, loans through the bank.
  SalaryAdvancePaymentController({
    SalaryAdvancePaymentMethod initialMethod = SalaryAdvancePaymentMethod.bank,
  }) : _method = initialMethod {
    disbursementDateController.text = _formatDate(_disbursementDate);
    chequeDateController.text = _formatDate(_chequeDate);
  }

  SalaryAdvancePaymentMethod get method => _method;
  DateTime get disbursementDate => _disbursementDate;
  DateTime get chequeDate => _chequeDate;
  String? get bankAccountId => _bankAccountId;
  String? get cashAccountId => _cashAccountId;
  String? get chequeBookId => _chequeBookId;
  List<String> get chequeLeafIds => _chequeLeafIds;
  bool get isPostDated => _isPostDated;
  bool get isCheque => _method == SalaryAdvancePaymentMethod.cheque;

  void setMethod(SalaryAdvancePaymentMethod value) {
    _method = value;
    _chequeBookId = null;
    _clearChequeLeaves();
    notifyListeners();
  }

  void setBankAccount(String? id) {
    _bankAccountId = id;
    _chequeBookId = null;
    _clearChequeLeaves();
    notifyListeners();
  }

  void setCashAccount(String? id) {
    _cashAccountId = id;
    notifyListeners();
  }

  void setChequeBook(String? id) {
    if (id == _chequeBookId) return;
    _chequeBookId = id;
    _clearChequeLeaves();
    notifyListeners();
  }

  void setChequeLeaves(List<String> ids, Map<String, String> labels) {
    _chequeLeafIds = ids;
    _chequeLeafLabels = labels;
    notifyListeners();
  }

  void _clearChequeLeaves() {
    _chequeLeafIds = const [];
    _chequeLeafLabels = const {};
  }

  /// The number printed on the page the [index]th cheque of the payment is
  /// written on, or null while no page is chosen for it. Pages are handed out
  /// in the book's order, so the lowest goes to the first cheque.
  String? chequePageNumber(int index) {
    final id = _chequeLeafId(index);
    return id == null ? null : _chequeLeafLabels[id];
  }

  String? _chequeLeafId(int index) {
    final ordered = [
      for (final id in _chequeLeafLabels.keys)
        if (_chequeLeafIds.contains(id)) id,
    ];
    return index < ordered.length ? ordered[index] : null;
  }

  /// The page half of the [index]th cheque of the payment. It goes on that
  /// cheque's own object: on the batch's it would put everyone on one page.
  Map<String, dynamic> chequePageFields(int index) => {
    'cheque_number': chequePageNumber(index) ?? '',
    'cheque_leaf_id': ?_chequeLeafId(index),
  };

  void setPostDated(bool value) {
    _isPostDated = value;
    notifyListeners();
  }

  void setDisbursementDate(DateTime date) {
    _disbursementDate = date;
    disbursementDateController.text = _formatDate(date);
    notifyListeners();
  }

  void setChequeDate(DateTime date) {
    _chequeDate = date;
    chequeDateController.text = _formatDate(date);
    notifyListeners();
  }

  /// A message for the first thing missing, or null when the form is complete.
  /// [cheques] is how many this payment writes: each needs a page of its own.
  String? validate({int cheques = 1}) {
    if (disbursementDateController.text.trim().isEmpty) {
      return 'Please select a disbursement date';
    }
    if (isCheque) {
      if (_chequeBookId == null) return 'Please select a cheque book';
      final pages = cheques == 1
          ? (_chequeLeafIds.length == 1 ? null : 'Please select a cheque page')
          : payrollLeafSelectionError(_chequeLeafIds, cheques);
      if (pages != null) return pages;
      if (chequeDateController.text.trim().isEmpty) {
        return 'Please select a cheque date';
      }
    }
    return null;
  }

  /// The request fields both disbursement endpoints share. Cheque fields are
  /// not included: both endpoints read them from a nested `cheque` object, and
  /// the batch also carries one per item.
  Map<String, dynamic> baseFields() {
    final isCash = _method == SalaryAdvancePaymentMethod.cash;
    return {
      'disbursement_date': disbursementDateController.text.trim(),
      'reference_no': referenceNoController.text.trim(),
      'remarks': remarksController.text.trim(),
      'payment_method': _method.apiValue,
      'erp_bank_account_id': isCash ? null : _bankAccountId,
      'erp_cash_account_id': isCash ? _cashAccountId : null,
      'erp_cost_center_id': null,
    };
  }

  @override
  void dispose() {
    referenceNoController.dispose();
    remarksController.dispose();
    disbursementDateController.dispose();
    chequeDateController.dispose();
    payeeNameController.dispose();
    bankSearchController.dispose();
    cashSearchController.dispose();
    chequeBookSearchController.dispose();
    super.dispose();
  }
}

/// Date, reference, payment-method chips, the method's ERP pickers and the
/// remarks box. Reads the ERP lists from [pickers] (a provider mixing in
/// `SalaryAdvanceErpPickersMixin`), fetching each when its dropdown opens.
class SalaryAdvancePaymentSection extends StatelessWidget {
  final SalaryAdvancePaymentController controller;
  final SalaryAdvanceErpPickersMixin pickers;
  final int companyId;

  /// How many cheques the payment writes (one per person in a batch).
  final int chequeCount;

  /// Shown at the end of the cheque fields (the payee, or the list of
  /// employees a batch will write cheques to).
  final Widget? chequeExtras;

  const SalaryAdvancePaymentSection({
    super.key,
    required this.controller,
    required this.pickers,
    required this.companyId,
    this.chequeCount = 1,
    this.chequeExtras,
  });

  Future<DateTime?> _pickDate(BuildContext context, DateTime initial) {
    return showAppDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
  }

  /// Surfaces a failed on-open fetch — the open dropdown panel itself only
  /// shows a spinner or "No options found".
  void _toastLoadError(String? error) {
    if (error == null) return;
    CustomToast.showToast(error, type: ToastType.error);
  }

  Future<void> _loadBankAccounts() async {
    await pickers.loadErpBankAccounts(companyId: companyId);
    _toastLoadError(pickers.erpBankAccountsError);
  }

  Future<void> _loadCashAccounts() async {
    await pickers.loadErpCashAccounts(companyId: companyId);
    _toastLoadError(pickers.erpCashAccountsError);
  }

  /// Scoped to the picked bank account when there is one, otherwise lists the
  /// cheque books of every bank account.
  Future<void> _loadChequeBooks() async {
    await pickers.loadErpChequeBooks(
      companyId: companyId,
      bankAccountId: controller.bankAccountId,
    );
    _toastLoadError(pickers.erpChequeBooksError);
  }

  void _onBankAccountChanged(String? id) {
    controller.setBankAccount(id);
    // The loaded cheque books belong to the previous bank account; they are
    // re-fetched, scoped to the new one, the next time the dropdown opens.
    pickers.clearErpChequeBooks();
  }

  void _onMethodChanged(SalaryAdvancePaymentMethod method) {
    controller.setMethod(method);
    pickers.clearErpChequeBooks();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([controller, pickers]),
      builder: (context, _) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CustomTextFormField(
              isRequired: true,
              controller: controller.disbursementDateController,
              label: 'Disbursement Date',
              hint: 'Select date',
              isReadOnly: true,
              suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
              onTap: () async {
                final picked = await _pickDate(
                  context,
                  controller.disbursementDate,
                );
                if (picked != null) controller.setDisbursementDate(picked);
              },
            ),
            const SizedBox(height: 16),

            CustomTextFormField(
              controller: controller.referenceNoController,
              label: 'Reference No',
              hint: 'Optional',
            ),
            const SizedBox(height: 16),

            Text(
              'Payment Method',
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: SalaryAdvancePaymentMethod.values.map((method) {
                final isSelected = controller.method == method;

                return ChoiceChip(
                  avatar: Icon(
                    isSelected ? Icons.check : method.icon,
                    size: isSelected ? 20 : 16,
                    color: isSelected
                        ? Theme.of(context).chipTheme.checkmarkColor
                        : null,
                  ),
                  label: Text(method.label),
                  selected: isSelected,
                  showCheckmark: false,
                  onSelected: (_) => _onMethodChanged(method),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),

            ..._methodFields(context),
            const SizedBox(height: 16),

            CustomTextFormField(
              controller: controller.remarksController,
              label: 'Remarks',
              hint: 'Optional',
              minLines: 2,
              maxLines: 4,
            ),
          ],
        );
      },
    );
  }

  List<Widget> _methodFields(BuildContext context) {
    switch (controller.method) {
      case SalaryAdvancePaymentMethod.bank:
        return [
          EntityFilterDropdown<SalaryAdvanceErpBankAccountModel>(
            label: 'Paid From',
            icon: Icons.account_balance_outlined,
            defaultValue: 'Company Default Payroll Account',
            searchController: controller.bankSearchController,
            filterLocally: true,
            onOpen: _loadBankAccounts,
            isLoading: pickers.erpBankAccountsStatus == DataUiStatus.loading,
            items: pickers.erpBankAccounts,
            displayText: (b) => b.displayName,
            idOf: (b) => b.id,
            selectedId: controller.bankAccountId,
            onChanged: (id) => _onBankAccountChanged(id as String?),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              "Which account the money leaves — this is what next month's bank "
              "reconciliation is done against. Leave blank to use the company default.",
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ),
        ];
      case SalaryAdvancePaymentMethod.cash:
        return [
          EntityFilterDropdown<SalaryAdvanceErpCashAccountModel>(
            label: 'Cash Account',
            icon: Icons.payments_outlined,
            defaultValue: 'Company Default Cash Account',
            searchController: controller.cashSearchController,
            filterLocally: true,
            onOpen: _loadCashAccounts,
            isLoading: pickers.erpCashAccountsStatus == DataUiStatus.loading,
            items: pickers.erpCashAccounts,
            displayText: (c) => c.displayName,
            idOf: (c) => c.id,
            selectedId: controller.cashAccountId,
            onChanged: (id) => controller.setCashAccount(id as String?),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              "Which float the money comes out of. A site office's cash is not head "
              "office's, and posting both to one account makes neither countable.",
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ),
        ];
      case SalaryAdvancePaymentMethod.cheque:
        return [
          EntityFilterDropdown<SalaryAdvanceErpBankAccountModel>(
            label: 'Drawn On',
            icon: Icons.account_balance_outlined,
            defaultValue: 'Any Bank Account',
            searchController: controller.bankSearchController,
            filterLocally: true,
            onOpen: _loadBankAccounts,
            isLoading: pickers.erpBankAccountsStatus == DataUiStatus.loading,
            items: pickers.erpBankAccounts,
            displayText: (b) => b.displayName,
            idOf: (b) => b.id,
            selectedId: controller.bankAccountId,
            onChanged: (id) => _onBankAccountChanged(id as String?),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'Optional. Pick an account to list only its cheque books.',
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ),
          const SizedBox(height: 16),
          EntityFilterDropdown<SalaryAdvanceErpChequeBookModel>(
            isRequired: true,
            label: 'Cheque Book',
            icon: Icons.receipt_long_outlined,
            defaultValue: 'Select Cheque Book',
            searchController: controller.chequeBookSearchController,
            filterLocally: true,
            onOpen: _loadChequeBooks,
            isLoading: pickers.erpChequeBooksStatus == DataUiStatus.loading,
            items: pickers.erpChequeBooks,
            displayText: (c) => c.displayName,
            idOf: (c) => c.id,
            selectedId: controller.chequeBookId,
            onChanged: (id) => controller.setChequeBook(id as String?),
          ),

          if (controller.chequeBookId == null) ...[
            const SizedBox(height: 12),
            InfoCard(
              info:
                  'Choose a cheque book, then the page${chequeCount == 1 ? '' : 's'} to write on.',
              color: Colors.amber,
              fontSize: Theme.of(context).textTheme.labelLarge?.fontSize,
            ),
          ] else ...[
            const SizedBox(height: 16),
            PayrollChequeLeafPicker(
              chequeBookId: controller.chequeBookId,
              multiple: chequeCount > 1,
              count: chequeCount,
              value: controller.chequeLeafIds,
              onChanged: controller.setChequeLeaves,
              loadLeaves: (chequeBookId) =>
                  pickers.erpRepository.fetchErpChequeLeaves(
                    companyId: companyId,
                    chequeBookId: chequeBookId,
                  ),
            ),
          ],

          const SizedBox(height: 16),

          CustomTextFormField(
            isRequired: true,
            controller: controller.chequeDateController,
            label: 'Cheque Date',
            hint: 'Select date',
            isReadOnly: true,
            suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
            onTap: () async {
              final picked = await _pickDate(context, controller.chequeDate);
              if (picked != null) controller.setChequeDate(picked);
            },
          ),
          const SizedBox(height: 8),
          SwitchListTile.adaptive(
            dense: true,
            contentPadding: EdgeInsets.zero,
            value: controller.isPostDated,
            onChanged: controller.setPostDated,
            title: const Text('Post-dated Cheque'),
          ),
          Text(
            'A post-dated cheque is recorded now and posts to the ledger on its due date, not today.',
            style: Theme.of(context).textTheme.labelLarge,
          ),
          if (chequeExtras != null) ...[
            const SizedBox(height: 16),
            chequeExtras!,
          ],
        ];
    }
  }
}

/// Who a CHEQUE batch writes cheques to, each with the page chosen for them.
/// The payee is the employee's own name, so there is nothing to edit per row.
class SalaryAdvanceChequeRecipients extends StatelessWidget {
  final SalaryAdvancePaymentController controller;
  final List<String> names;

  const SalaryAdvanceChequeRecipients({
    super.key,
    required this.controller,
    required this.names,
  });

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
      // Its own listener: the section rebuilds around this very widget
      // instance, which on its own would not rebuild it.
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 6,
          children: [
            Text(
              'Each employee below will receive their own cheque, payee-named automatically:',
              style: Theme.of(context).textTheme.labelLarge,
            ),
            Wrap(
              spacing: 8,
              children: [
                for (final (i, name) in names.indexed)
                  Chip(
                    visualDensity: VisualDensity.compact,
                    backgroundColor: Colors.teal.withAlpha(80),
                    shape: RoundedSuperellipseBorder(
                      side: BorderSide.none,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    label: Text(
                      controller.chequePageNumber(i) == null
                          ? name
                          : '$name  •  page ${controller.chequePageNumber(i)}',
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
