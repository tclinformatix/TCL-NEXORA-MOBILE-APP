import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/widgets/cards/info_cards.dart';
import 'package:provider/provider.dart';

import '../../../models/salaryAdvance/salary_advance_management_models.dart';
import '../../../providers/salaryAdvanceProviders/salary_advance_management_provider.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/salary_advance_utils.dart';

enum _PaymentMethod { bank, cash, cheque }

extension on _PaymentMethod {
  String get apiValue => switch (this) {
    _PaymentMethod.bank => 'BANK',
    _PaymentMethod.cash => 'CASH',
    _PaymentMethod.cheque => 'CHEQUE',
  };

  String get label => switch (this) {
    _PaymentMethod.bank => 'Bank Transfer',
    _PaymentMethod.cash => 'Cash',
    _PaymentMethod.cheque => 'Cheque',
  };

  IconData get icon => switch (this) {
    _PaymentMethod.bank => Icons.account_balance_outlined,
    _PaymentMethod.cash => Icons.payments_outlined,
    _PaymentMethod.cheque => Icons.receipt_long_outlined,
  };
}

/// Bulk-disburses the salary advances a list screen selected in selection
/// mode — `POST /salary-advances/disburse-batch/`. See
/// `SalaryAdvanceManagementProvider.disburseSelected`/`loadErpAccounts`/
/// `loadErpChequeBooks` for the request/ERP-lookup side.
///
/// Per the API doc, the modal always sends batch-wide values for every
/// field except a CHEQUE batch's per-item payee (derived from
/// `item.employeeName`, never user-entered) — `cheque_number` is left
/// empty so the backend consumes the next available leaf, and every item
/// carries the batch's user-chosen `cheque_date`.
///
/// The bank / cash / cheque-book options are fetched when their dropdown is
/// opened (none of the endpoints search or paginate, so each dropdown filters
/// its loaded list locally).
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
  final _referenceNoController = TextEditingController();
  final _remarksController = TextEditingController();
  final _disbursementDateController = TextEditingController();
  final _chequeDateController = TextEditingController();
  final _bankSearchController = TextEditingController();
  final _cashSearchController = TextEditingController();
  final _chequeBookSearchController = TextEditingController();

  _PaymentMethod _paymentMethod = _PaymentMethod.bank;
  DateTime _disbursementDate = DateTime.now();
  DateTime _chequeDate = DateTime.now();
  String? _selectedBankAccountId;
  String? _selectedCashAccountId;
  String? _selectedChequeBookId;
  bool _isPostDated = false;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _disbursementDateController.text = _formatDate(_disbursementDate);
    _chequeDateController.text = _formatDate(_chequeDate);
  }

  @override
  void dispose() {
    _referenceNoController.dispose();
    _remarksController.dispose();
    _disbursementDateController.dispose();
    _chequeDateController.dispose();
    _bankSearchController.dispose();
    _cashSearchController.dispose();
    _chequeBookSearchController.dispose();
    super.dispose();
  }

  static String _formatDate(DateTime date) =>
      DateFormat('yyyy-MM-dd').format(date);

  Future<DateTime?> _pickDate(DateTime initial) {
    return showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
  }

  Future<void> _pickDisbursementDate() async {
    final picked = await _pickDate(_disbursementDate);
    if (picked == null) return;
    setState(() {
      _disbursementDate = picked;
      _disbursementDateController.text = _formatDate(picked);
    });
  }

  Future<void> _pickChequeDate() async {
    final picked = await _pickDate(_chequeDate);
    if (picked == null) return;
    setState(() {
      _chequeDate = picked;
      _chequeDateController.text = _formatDate(picked);
    });
  }

  /// Surfaces a failed on-open fetch — the open dropdown panel itself only
  /// shows a spinner or "No options found".
  void _toastLoadError(String? error) {
    if (error == null || !mounted) return;
    CustomToast.showToast(error, type: ToastType.error);
  }

  Future<void> _loadBankAccounts() async {
    final provider = context.read<SalaryAdvanceManagementProvider>();
    await provider.loadErpBankAccounts(companyId: widget.companyId);
    _toastLoadError(provider.erpBankAccountsError);
  }

  Future<void> _loadCashAccounts() async {
    final provider = context.read<SalaryAdvanceManagementProvider>();
    await provider.loadErpCashAccounts(companyId: widget.companyId);
    _toastLoadError(provider.erpCashAccountsError);
  }

  /// Scoped to the picked bank account when there is one, otherwise lists
  /// the cheque books of every bank account.
  Future<void> _loadChequeBooks() async {
    final provider = context.read<SalaryAdvanceManagementProvider>();
    await provider.loadErpChequeBooks(
      companyId: widget.companyId,
      bankAccountId: _selectedBankAccountId,
    );
    _toastLoadError(provider.erpChequeBooksError);
  }

  void _onBankAccountChanged(String? id) {
    setState(() {
      _selectedBankAccountId = id;
      _selectedChequeBookId = null;
    });
    // The loaded cheque books belong to the previous bank account; they are
    // re-fetched, scoped to the new one, the next time the dropdown opens.
    context.read<SalaryAdvanceManagementProvider>().clearErpChequeBooks();
  }

  void _onPaymentMethodChanged(_PaymentMethod method) {
    setState(() {
      _paymentMethod = method;
      _selectedChequeBookId = null;
    });
    context.read<SalaryAdvanceManagementProvider>().clearErpChequeBooks();
  }

  Map<String, dynamic> _buildPayload() {
    return {
      'items': [
        for (final item in widget.items)
          if (_paymentMethod == _PaymentMethod.cheque)
            {
              'id': item.id,
              'cheque': {
                'cheque_number': '',
                'cheque_date': _chequeDateController.text.trim(),
                'payee_name': item.employeeName,
              },
            }
          else
            {'id': item.id},
      ],
      'disbursement_date': _disbursementDateController.text.trim(),
      'reference_no': _referenceNoController.text.trim(),
      'remarks': _remarksController.text.trim(),
      'payment_method': _paymentMethod.apiValue,
      'erp_bank_account_id': _paymentMethod == _PaymentMethod.cash
          ? null
          : _selectedBankAccountId,
      'erp_cash_account_id': _paymentMethod == _PaymentMethod.cash
          ? _selectedCashAccountId
          : null,
      'erp_cost_center_id': null,
      if (_paymentMethod == _PaymentMethod.cheque)
        'cheque': {
          'cheque_book_id': _selectedChequeBookId,
          'is_post_dated': _isPostDated,
        },
    };
  }

  Future<void> _submit() async {
    if (widget.items.isEmpty) return;

    if (_paymentMethod == _PaymentMethod.cheque) {
      if (_selectedChequeBookId == null) {
        CustomToast.showToast(
          'Please select a cheque book',
          type: ToastType.warning,
        );
        return;
      }
      if (_chequeDateController.text.trim().isEmpty) {
        CustomToast.showToast(
          'Please select a cheque date',
          type: ToastType.warning,
        );
        return;
      }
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
    final provider = context.watch<SalaryAdvanceManagementProvider>();
    final totalAmount = widget.items.fold<double>(
      0,
      (sum, item) => sum + (double.tryParse(item.advanceAmount) ?? 0),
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
              '${widget.items.length} advance(s) selected  •  Total ${formatAmount(totalAmount.toString())}',
              style: Theme.of(
                context,
              ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 16),

          CustomTextFormField(
            isRequired: true,
            controller: _disbursementDateController,
            label: 'Disbursement Date',
            hint: 'Select date',
            isReadOnly: true,
            suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
            onTap: _pickDisbursementDate,
          ),
          const SizedBox(height: 16),

          CustomTextFormField(
            controller: _referenceNoController,
            label: 'Reference No',
            hint: 'Optional',
          ),
          const SizedBox(height: 16),

          Text('Payment Method', style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _PaymentMethod.values.map((method) {
              final isSelected = _paymentMethod == method;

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
                onSelected: (_) => _onPaymentMethodChanged(method),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),

          ..._buildMethodFields(context, provider),
          const SizedBox(height: 16),

          CustomTextFormField(
            controller: _remarksController,
            label: 'Remarks',
            hint: 'Optional',
            minLines: 2,
            maxLines: 4,
          ),
          const SizedBox(height: 16),

          if (_paymentMethod == _PaymentMethod.cheque)...[
            InfoCard(
              info: "One cheque per employee, each on the next free leaf of the chosen book — ${widget.items.length} leaves in all. The payee is the employee's own name.",
              color: Colors.teal,
              fontSize: Theme.of(context).textTheme.labelLarge?.fontSize,
            ),
          ],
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

  List<Widget> _buildMethodFields(
    BuildContext context,
    SalaryAdvanceManagementProvider provider,
  ) {
    switch (_paymentMethod) {
      case _PaymentMethod.bank:
        return [
          EntityFilterDropdown<SalaryAdvanceErpBankAccountModel>(
            label: 'Paid From',
            icon: Icons.account_balance_outlined,
            defaultValue: 'Company Default Payroll Account',
            searchController: _bankSearchController,
            filterLocally: true,
            onOpen: _loadBankAccounts,
            isLoading: provider.erpBankAccountsStatus == DataUiStatus.loading,
            items: provider.erpBankAccounts,
            displayText: (b) => b.displayName,
            idOf: (b) => b.id,
            selectedId: _selectedBankAccountId,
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
      case _PaymentMethod.cash:
        return [
          EntityFilterDropdown<SalaryAdvanceErpCashAccountModel>(
            label: 'Cash Account',
            icon: Icons.payments_outlined,
            defaultValue: 'Company Default Cash Account',
            searchController: _cashSearchController,
            filterLocally: true,
            onOpen: _loadCashAccounts,
            isLoading: provider.erpCashAccountsStatus == DataUiStatus.loading,
            items: provider.erpCashAccounts,
            displayText: (c) => c.displayName,
            idOf: (c) => c.id,
            selectedId: _selectedCashAccountId,
            onChanged: (id) =>
                setState(() => _selectedCashAccountId = id as String?),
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
      case _PaymentMethod.cheque:
        return [
          EntityFilterDropdown<SalaryAdvanceErpBankAccountModel>(
            label: 'Drawn On',
            icon: Icons.account_balance_outlined,
            defaultValue: 'Any Bank Account',
            searchController: _bankSearchController,
            filterLocally: true,
            onOpen: _loadBankAccounts,
            isLoading: provider.erpBankAccountsStatus == DataUiStatus.loading,
            items: provider.erpBankAccounts,
            displayText: (b) => b.displayName,
            idOf: (b) => b.id,
            selectedId: _selectedBankAccountId,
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
            searchController: _chequeBookSearchController,
            filterLocally: true,
            onOpen: _loadChequeBooks,
            isLoading: provider.erpChequeBooksStatus == DataUiStatus.loading,
            items: provider.erpChequeBooks,
            displayText: (c) => c.displayName,
            idOf: (c) => c.id,
            selectedId: _selectedChequeBookId,
            onChanged: (id) =>
                setState(() => _selectedChequeBookId = id as String?),
          ),

          if (_selectedChequeBookId == null)...[
            const SizedBox(height: 12),
            InfoCard(
              info: "Choose a cheque book. The cheque numbers come off its free leaves, so one has to be named before any cheque can be written.",
              color: Colors.amber,
              fontSize: Theme.of(context).textTheme.labelLarge?.fontSize,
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
            onTap: _pickChequeDate,
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            value: _isPostDated,
            onChanged: (value) => setState(() => _isPostDated = value),
            title: const Text('Post-dated Cheque'),
          ),
          Text(
            'A post-dated cheque is recorded now and posts to the ledger on its due date, not today.',
            style: Theme.of(context).textTheme.labelLarge,
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: ShapeDecoration(
              color: Colors.blueGrey.withAlpha(30),
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(8),
              )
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
                    for (final item in widget.items)...[
                      Chip(
                          visualDensity: VisualDensity.compact,
                          backgroundColor: Colors.teal.withAlpha(80),
                          shape: RoundedSuperellipseBorder(
                              side: BorderSide.none,
                              borderRadius: BorderRadius.circular(6)
                          ),
                          label: Text(item.employeeName)
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ];
    }
  }
}
