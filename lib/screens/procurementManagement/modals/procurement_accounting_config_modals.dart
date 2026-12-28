import 'package:material_ui/material_ui.dart';

import '../../../models/common/erp_utils_models.dart';
import '../../../models/procurementManagement/procurement_accounting_config_models.dart';
import '../../../providers/procurementManagementProviders/procurement_accounting_config_options.dart';
import '../../../providers/common/erp_pickers.dart';
import '../../../widgets/erp/erp_widgets.dart';
import '../../../widgets/filters/debounced_search_controller.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/purchase_order_widgets.dart';

bool _refuse(String problem) {
  CustomToast.showToast(problem, type: ToastType.warning);
  return false;
}

/// What each field is for, under it. The fields not listed need none.
const _help = {
  'default_ap_account':
      'Credited when a GRN is approved and cleared when the vendor bill is '
      'posted. Not your real Accounts Payable.',
  'grni_ap_account':
      'Credited when a vendor bill is posted and debited when you pay the '
      'supplier: the true supplier payable.',
  'employee_purchase_account':
      'The running balance the company settles with an employee who buys for '
      'cash at local shops: an advance debits it, the receipt credits it, a '
      'reimbursement debits it again. It **must carry an EMPLOYEE sub-ledger '
      'policy**: create that first, under Accounting Configuration, '
      'Sub-ledger Policies, or this account is refused. Required only once a '
      'Direct Purchase is settled with an employee.',
  'other_po_charges_account':
      'PO adjustments marked "not in item cost" (installation, admin fee) are '
      'debited here, or credited for a deduction, when the supplier bill '
      'posts.',
  'purchase_returns_account':
      'Supplier returns credit each item category\'s inventory account, so '
      'this account is ignored and can be cleared.',
};

/// [text] with its `**bold**` and `__italic__` parts styled, as the web's
/// notes are.
TextSpan _marked(String text, TextStyle? style) {
  final spans = <TextSpan>[];
  final marks = RegExp(r'\*\*(.+?)\*\*|__(.+?)__');
  var from = 0;
  for (final match in marks.allMatches(text)) {
    if (match.start > from) {
      spans.add(TextSpan(text: text.substring(from, match.start)));
    }
    final bold = match.group(1);
    spans.add(
      bold != null
          ? TextSpan(
              text: bold,
              style: const TextStyle(fontWeight: FontWeight.w700),
            )
          : TextSpan(
              text: match.group(2),
              style: const TextStyle(fontStyle: FontStyle.italic),
            ),
    );
    from = match.end;
  }
  if (from < text.length) spans.add(TextSpan(text: text.substring(from)));
  return TextSpan(style: style, children: spans);
}

const _apFields = [
  'default_ap_account',
  'grni_ap_account',
  'rejected_goods_loss_account',
  'purchase_price_variance_account',
  'landed_cost_clearing_account',
  'employee_purchase_account',
  'other_po_charges_account',
  'purchase_returns_account',
];
const _taxFields = ['input_vat_account', 'ait_payable_account'];
const _journalFields = [
  'default_grn_journal',
  'debit_note_journal',
  'vendor_bill_journal',
];

/// One dropdown of the form: its server-searched list and what is picked.
class _PickerState {
  final AccountingConfigField field;
  final ErpPicker<ErpOption> picker;
  final DebouncedSearchController search;
  String? selectedId;
  final ErpOption? known;

  _PickerState(
    this.field,
    this.picker,
    this.search,
    this.selectedId,
    this.known,
  );
}

/// Sets up the configuration, or changes it. [onSave] answers whether the
/// server took it.
class ProcurementAccountingConfigFormModal extends StatefulWidget {
  final ProcurementAccountingConfigOptions options;
  final AccountingConfigRecord? record;
  final Future<bool> Function(AccountingConfigDraft draft) onSave;

  const ProcurementAccountingConfigFormModal({
    super.key,
    required this.options,
    this.record,
    required this.onSave,
  });

  @override
  State<ProcurementAccountingConfigFormModal> createState() =>
      _ProcurementAccountingConfigFormModalState();
}

class _ProcurementAccountingConfigFormModalState
    extends State<ProcurementAccountingConfigFormModal> {
  late final Map<String, _PickerState> _pickers = {
    for (final field in accountingConfigFields) field.key: _make(field),
  };
  late final _tolerance = TextEditingController(
    text: poEditable(double.tryParse(widget.record?.priceTolerance ?? '') ?? 0),
  );

  bool get _isEditing => widget.record != null;

  /// A dropdown's list arrived, or its search did.
  void _listsChanged() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    widget.options.addListener(_listsChanged);
  }

  _PickerState _make(AccountingConfigField field) {
    final picker = widget.options.pickerFor(field);
    final known = widget.record?.picks[field.key];
    return _PickerState(
      field,
      picker,
      DebouncedSearchController(picker.search),
      known?.id,
      known,
    );
  }

  @override
  void dispose() {
    widget.options.removeListener(_listsChanged);
    for (final state in _pickers.values) {
      state.search.dispose();
    }
    _tolerance.dispose();
    super.dispose();
  }

  Future<bool> _submit() {
    // The web's refusals, in its words.
    if (widget.options.noAccountingConfig) {
      return Future.value(
        _refuse(
          'Company Accounting Configuration must be created before saving '
          'procurement accounts.',
        ),
      );
    }
    for (final field in accountingConfigFields) {
      if (field.required && (_pickers[field.key]!.selectedId ?? '').isEmpty) {
        return Future.value(_refuse('${_name(field)} is required.'));
      }
    }
    final tolerance = poNumber(_tolerance);
    if (_tolerance.text.trim().isEmpty) {
      return Future.value(_refuse('Price Tolerance Percentage is required.'));
    }
    if (!poIsPercentage(tolerance)) {
      return Future.value(
        _refuse('Price Tolerance Percentage must be between 0 and 100.'),
      );
    }
    return widget.onSave(
      AccountingConfigDraft(
        picks: {
          for (final state in _pickers.values)
            if (state.selectedId != null) state.field.key: state.selectedId!,
        },
        tolerance: tolerance!,
      ),
    );
  }

  /// The field as the web's refusals name it.
  static String _name(AccountingConfigField field) => switch (field.key) {
    'default_ap_account' => 'GR-IR Clearing Account',
    'grni_ap_account' => 'Accounts Payable Account',
    _ => field.label,
  };

  Widget _field(String key) {
    final state = _pickers[key]!;
    final field = state.field;
    final help = _help[key];
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        ErpPickerField(
          picker: state.picker,
          search: state.search,
          label: field.label,
          hint: field.required
              ? 'Select ${field.label.toLowerCase()}'
              : 'Not set',
          icon: field.isJournal
              ? Icons.menu_book_outlined
              : Icons.account_balance_outlined,
          selectedId: state.selectedId,
          known: state.known,
          isRequired: field.required,
          onOpen: () {
            if (state.picker.items.isEmpty) state.picker.load();
          },
          onChanged: (id) => setState(() => state.selectedId = id),
        ),
        if (help != null) Text.rich(_marked(help, theme.textTheme.labelLarge)),
      ],
    );
  }

  /// A band across the form that sets one section off from the next.
  Widget _heading(String text) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.blueGrey.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: theme.textTheme.bodySmall?.copyWith(
          fontWeight: FontWeight.w600,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  /// The note under the first section, as the web's info alert.
  Widget _info(String text) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.teal.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.teal.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          const Icon(Icons.info_outline_rounded, size: 18, color: Colors.teal),
          Expanded(child: Text.rich(_marked(text, theme.textTheme.bodySmall))),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ErpFormSheet(
      icon: Icons.account_balance_outlined,
      title: _isEditing ? 'Edit Configuration' : 'Initialize Configuration',
      submitLabel: _isEditing ? 'Save Changes' : 'Save Configuration',
      confirmSaveOf: _isEditing ? 'procurement accounting configuration' : null,
      onSubmit: _submit,
      children: [
        if (widget.options.noAccountingConfig)
          Text(
            'This company has no Accounting Configuration yet, so there are '
            'no accounts to choose from. Create it under Accounting '
            'Configuration first.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.error,
            ),
          ),
        _heading('AP & Purchase Accounts'),
        _info(
          'Two-account GR/IR flow: **GRN** credits the **GR-IR Clearing** → '
          '**Vendor Bill** moves it from clearing to **Accounts Payable** → '
          '**Payment** debits **Accounts Payable**. Pick the two accounts '
          'below by their __role__, not just their name.',
        ),
        for (final key in _apFields) _field(key),
        _heading('Tax & VAT Accounts'),
        for (final key in _taxFields) _field(key),
        _heading('Journals'),
        for (final key in _journalFields) _field(key),
        _heading('Controls & Tolerances'),
        poNumberField(
          'Price Tolerance Percentage (%)',
          _tolerance,
          isRequired: true,
          hint: '0 to 100',
        ),
        Text(
          'How far a vendor bill price may differ from the purchase order '
          'price; the difference posts to Purchase Price Variance.',
          style: theme.textTheme.labelLarge,
        ),
      ],
    );
  }
}
