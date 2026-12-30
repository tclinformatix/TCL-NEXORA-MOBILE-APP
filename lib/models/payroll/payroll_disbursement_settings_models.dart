int? _asIntOrNull(dynamic v) {
  if (v == null) return null;
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v.toString());
}

/// How a batch is paid when nothing says otherwise. `PER_EMPLOYEE` is not a
/// payment method: it is the absence of a batch-wide one, meaning each person
/// is paid by whatever their own payment method records.
const String payrollDisbursementPerEmployee = 'PER_EMPLOYEE';

class PayrollDisbursementMethodOption {
  final String value;
  final String label;

  const PayrollDisbursementMethodOption(this.value, this.label);
}

const List<PayrollDisbursementMethodOption> payrollDisbursementMethods = [
  PayrollDisbursementMethodOption(
    payrollDisbursementPerEmployee,
    "Each employee's recorded method",
  ),
  PayrollDisbursementMethodOption('BANK', 'Bank Transfer'),
  PayrollDisbursementMethodOption('CASH', 'Cash'),
  PayrollDisbursementMethodOption('CHEQUE', 'Cheque'),
];

/// What the bank advice reference pattern can contain
/// (`BankAdviceTemplate` / `render_reference` on the backend).
const List<String> payrollBankAdviceRefPlaceholders = [
  'company_short',
  'bank_short',
  'fiscal_year',
  'year',
  'month',
  'serial',
];

String payrollDisbursementMethodLabel(String value) {
  for (final method in payrollDisbursementMethods) {
    if (method.value == value) return method.label;
  }
  return value;
}

/// The company's disbursement defaults. The read never 404s: a company that was
/// never configured comes back with the model defaults, `configured: false`
/// and no `id`, so "has a row" is exactly "has an [id]".
class PayrollDisbursementSettingsModel {
  final int? id;
  final int company;
  final bool configured;
  final String defaultPaymentMethod;

  /// ERP `BankAccount` uuid. Blank is not "unset": it means the ERP payroll
  /// accounting config decides.
  final String defaultErpBankAccountId;
  final String defaultCashAccountId;
  final bool allowMethodOverride;

  /// A bank advice covers only the people approved as bank-paid with the run,
  /// whatever bank details someone approved as cash gains later.
  final bool bankAdviceFollowsApproval;
  final String bankAdviceRefPattern;

  /// The last advice number issued (not the next one).
  final int bankAdviceSerial;
  final int? defaultAdviceTemplate;
  final String defaultAdviceTemplateName;

  const PayrollDisbursementSettingsModel({
    this.id,
    required this.company,
    this.configured = false,
    this.defaultPaymentMethod = payrollDisbursementPerEmployee,
    this.defaultErpBankAccountId = '',
    this.defaultCashAccountId = '',
    this.allowMethodOverride = true,
    this.bankAdviceFollowsApproval = false,
    this.bankAdviceRefPattern = '',
    this.bankAdviceSerial = 0,
    this.defaultAdviceTemplate,
    this.defaultAdviceTemplateName = '',
  });

  factory PayrollDisbursementSettingsModel.fromJson(Map<String, dynamic> json) {
    final method = json['default_payment_method']?.toString() ?? '';
    return PayrollDisbursementSettingsModel(
      id: _asIntOrNull(json['id']),
      company: _asIntOrNull(json['company']) ?? 0,
      configured: json['configured'] as bool? ?? json['id'] != null,
      defaultPaymentMethod: method.isEmpty
          ? payrollDisbursementPerEmployee
          : method,
      defaultErpBankAccountId:
          json['default_erp_bank_account_id']?.toString() ?? '',
      defaultCashAccountId: json['default_cash_account_id']?.toString() ?? '',
      allowMethodOverride: json['allow_method_override'] as bool? ?? true,
      bankAdviceFollowsApproval:
          json['bank_advice_follows_approval'] as bool? ?? false,
      bankAdviceRefPattern: json['bank_advice_ref_pattern']?.toString() ?? '',
      bankAdviceSerial: _asIntOrNull(json['bank_advice_serial']) ?? 0,
      defaultAdviceTemplate: _asIntOrNull(json['default_advice_template']),
      defaultAdviceTemplateName:
          json['default_advice_template_name']?.toString() ?? '',
    );
  }
}

/// One company bank advice layout, for the "default layout" picker.
class PayrollBankAdviceTemplateOption {
  final int id;
  final String name;
  final bool isDefault;

  const PayrollBankAdviceTemplateOption({
    required this.id,
    required this.name,
    this.isDefault = false,
  });

  factory PayrollBankAdviceTemplateOption.fromJson(Map<String, dynamic> json) {
    return PayrollBankAdviceTemplateOption(
      id: _asIntOrNull(json['id']) ?? 0,
      name: json['name'] as String? ?? '',
      isDefault: json['is_default'] as bool? ?? false,
    );
  }

  String get label => isDefault ? '$name (default)' : name;
}
