import '../common/erp_json.dart';
import '../common/erp_utils_models.dart';

/// What the accounts list answers when the company has no accounting
/// configuration yet: one row that is not an account.
const accountingConfigSentinelId = '-1';

/// One account or journal the configuration points at.
class AccountingConfigField {
  /// The API's field name.
  final String key;
  final String label;
  final bool required;
  final bool isJournal;

  const AccountingConfigField(
    this.key,
    this.label, {
    this.required = true,
    this.isJournal = false,
  });
}

/// Every account and journal of the configuration, as the API names them.
const accountingConfigFields = [
  AccountingConfigField(
    'default_ap_account',
    'GR-IR Clearing (Goods Received, Not Invoiced)',
  ),
  AccountingConfigField('grni_ap_account', 'Accounts Payable (real AP)'),
  AccountingConfigField(
    'rejected_goods_loss_account',
    'Rejected Goods Loss Account',
  ),
  AccountingConfigField(
    'purchase_price_variance_account',
    'Purchase Price Variance Account',
  ),
  AccountingConfigField(
    'landed_cost_clearing_account',
    'Landed Cost Clearing Account',
  ),
  AccountingConfigField(
    'employee_purchase_account',
    'Employee Purchase Account',
    required: false,
  ),
  AccountingConfigField(
    'other_po_charges_account',
    'PO Charges Not in Item Cost Account',
    required: false,
  ),
  AccountingConfigField(
    'purchase_returns_account',
    'Purchase Returns Account (not used)',
    required: false,
  ),
  AccountingConfigField('input_vat_account', 'Input VAT Account'),
  AccountingConfigField('ait_payable_account', 'AIT Payable Account'),
  AccountingConfigField(
    'default_grn_journal',
    'Default GRN Journal',
    isJournal: true,
  ),
  AccountingConfigField(
    'debit_note_journal',
    'Debit Note Journal',
    isJournal: true,
  ),
  AccountingConfigField(
    'vendor_bill_journal',
    'Vendor Bill Journal',
    isJournal: true,
  ),
];

AccountingConfigField accountingConfigField(String key) =>
    accountingConfigFields.firstWhere((field) => field.key == key);

/// The company's procurement accounting configuration: the accounts and
/// journals GRNs, debit notes and vendor bills post to, and the price
/// tolerance of the bill match.
class AccountingConfigRecord {
  final String id;
  final String companyId;
  final String companyName;

  /// What each field points at, by the API's field name; a field that is not
  /// set is absent.
  final Map<String, ErpOption> picks;
  final String? priceTolerance;

  /// Whether the Employee Purchase account carries the EMPLOYEE sub-ledger
  /// policy employee-settled purchases need; null while it is not set.
  final bool? employeeSubledgerReady;
  final String? employeeSubledgerStrictness;
  final String? createdAt;
  final String? updatedAt;

  const AccountingConfigRecord({
    required this.id,
    this.companyId = '',
    this.companyName = '',
    this.picks = const {},
    this.priceTolerance,
    this.employeeSubledgerReady,
    this.employeeSubledgerStrictness,
    this.createdAt,
    this.updatedAt,
  });

  factory AccountingConfigRecord.fromJson(Map<String, dynamic> json) {
    ErpOption? pick(AccountingConfigField field) {
      final id = erpOptionalText(json[field.key]);
      if (id == null) return null;
      final name = erpText(json['${field.key}_name']);
      if (field.isJournal) {
        final category = erpText(json['${field.key}_category']);
        return ErpOption(
          id: id,
          label: category.isEmpty ? name : '$name ($category)',
        );
      }
      final code = erpText(json['${field.key}_code']);
      return ErpOption(
        id: id,
        label: code.isEmpty ? name : '$code - $name'.trim(),
      );
    }

    return AccountingConfigRecord(
      id: erpText(json['id']),
      companyId: erpText(json['company']),
      companyName: erpText(json['company_name']),
      picks: {
        for (final field in accountingConfigFields) field.key: ?pick(field),
      },
      priceTolerance: erpOptionalText(json['price_tolerance_percentage']),
      employeeSubledgerReady:
          json['employee_purchase_account_subledger_ready'] as bool?,
      employeeSubledgerStrictness: erpOptionalText(
        json['employee_purchase_account_subledger_strictness'],
      ),
      createdAt: erpOptionalText(json['created_at']),
      updatedAt: erpOptionalText(json['updated_at']),
    );
  }
}

/// What the form sends: every account and journal, and the tolerance.
class AccountingConfigDraft {
  /// The id picked for each field, by the API's field name.
  final Map<String, String> picks;

  /// A percentage, 0 to 100.
  final double tolerance;

  const AccountingConfigDraft({required this.picks, required this.tolerance});

  /// The tolerance as the API stores it: three decimals, rounded up, as the web
  /// does. Done on whole thousandths so `0.057` stays `0.057`.
  static String formatTolerance(double percent) {
    final millionths = (percent * 1000000).round();
    final thousandths = (millionths + 999) ~/ 1000;
    return (thousandths / 1000).toStringAsFixed(3);
  }

  /// A field left empty goes as null, which clears an optional account.
  Map<String, dynamic> toBody(String companyId) => {
    'company': int.tryParse(companyId) ?? companyId,
    for (final field in accountingConfigFields)
      field.key: (picks[field.key]?.isEmpty ?? true) ? null : picks[field.key],
    'price_tolerance_percentage': formatTolerance(tolerance),
  };
}
