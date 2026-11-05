int _asInt(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v?.toString() ?? '') ?? fallback;
}

/// Decimals arrive as strings (`"8.00"`) from the serializer; a plain number is
/// accepted too.
double _asDouble(dynamic v, [double fallback = 0]) {
  if (v is num) return v.toDouble();
  return double.tryParse(v?.toString() ?? '') ?? fallback;
}

DateTime? _asDate(dynamic v) {
  if (v == null) return null;
  return DateTime.tryParse(v.toString());
}

// ── Utils ───────────────────────────────────────────────────────────────────

/// A company as it appears in the utils `companies` list.
class PayrollSettingsCompanyModel {
  final int id;
  final String name;
  final String? shortName;

  const PayrollSettingsCompanyModel({
    required this.id,
    required this.name,
    this.shortName,
  });

  factory PayrollSettingsCompanyModel.fromJson(Map<String, dynamic> json) {
    return PayrollSettingsCompanyModel(
      id: _asInt(json['id']),
      name: json['name'] as String? ?? '',
      shortName: json['short_name']?.toString(),
    );
  }
}

/// Response of `GET payroll-settings/utils/?static=true`: the companies plus
/// three `{value: label}` choice maps (kept in the order the server sends).
class PayrollSettingsUtils {
  final List<PayrollSettingsCompanyModel> companies;
  final Map<String, String> frequencyChoices;
  final Map<String, String> currencyChoices;
  final Map<String, String> exemptionChoices;

  const PayrollSettingsUtils({
    this.companies = const [],
    this.frequencyChoices = const {},
    this.currencyChoices = const {},
    this.exemptionChoices = const {},
  });

  factory PayrollSettingsUtils.fromJson(Map<String, dynamic> json) {
    Map<String, String> choices(dynamic raw) => raw is Map
        ? raw.map((k, v) => MapEntry(k.toString(), v.toString()))
        : const {};

    final companiesRaw = json['companies'] as List<dynamic>? ?? const [];
    return PayrollSettingsUtils(
      companies: companiesRaw
          .whereType<Map<String, dynamic>>()
          .map(PayrollSettingsCompanyModel.fromJson)
          .toList(growable: false),
      frequencyChoices: choices(json['frequency_choices']),
      currencyChoices: choices(json['currency_choices']),
      exemptionChoices: choices(json['exemption_choices']),
    );
  }
}

// ── Settings ────────────────────────────────────────────────────────────────

/// `YYYY-MM-DD`, the format the serializer reads and writes dates in.
String payrollSettingsDateParam(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

/// One company's payroll settings (`PayrollSettingsSerializer`).
class PayrollSettingsModel {
  final int id;
  final int company;
  final String companyName;

  final String payrollFrequency;
  final String currency;
  final int payPeriodStartDay;
  final int payPeriodEndDay;
  final int defaultPaymentDate;
  final bool useFixed30Days;

  final bool overtimeCalculationEnabled;
  final double standardWorkingHoursPerDay;
  final double overtimeMultiplier;

  final bool taxCalculationEnabled;
  final bool autoCalculateTax;
  final bool roundTax;
  final bool autoCalculateStatutoryDeductions;
  final DateTime? fiscalStart;
  final DateTime? fiscalEnd;
  final String exemptionType;
  final int exemptionAmount;
  final double companyTaxPercentage;
  final double rebatePercentage;

  final bool allowNegativePay;
  final bool roundToNearestCent;

  final bool allowLatePenalty;

  /// Days of wage one late penalty is worth (the column is called `_amount`,
  /// and the web prints it as money; the form labels it as days).
  final double lateDaysAmount;
  final int lateDaysThreshold;
  final double latePenaltyPercentage;

  final DateTime? createdAt;
  final DateTime? updatedAt;

  const PayrollSettingsModel({
    required this.id,
    required this.company,
    this.companyName = '',
    this.payrollFrequency = 'MONTHLY',
    this.currency = 'USD',
    this.payPeriodStartDay = 1,
    this.payPeriodEndDay = 31,
    this.defaultPaymentDate = 1,
    this.useFixed30Days = true,
    this.overtimeCalculationEnabled = true,
    this.standardWorkingHoursPerDay = 8,
    this.overtimeMultiplier = 1.5,
    this.taxCalculationEnabled = true,
    this.autoCalculateTax = true,
    this.roundTax = false,
    this.autoCalculateStatutoryDeductions = true,
    this.fiscalStart,
    this.fiscalEnd,
    this.exemptionType = 'FIXED',
    this.exemptionAmount = 450000,
    this.companyTaxPercentage = 100,
    this.rebatePercentage = 3,
    this.allowNegativePay = false,
    this.roundToNearestCent = true,
    this.allowLatePenalty = false,
    this.lateDaysAmount = 1,
    this.lateDaysThreshold = 3,
    this.latePenaltyPercentage = 80,
    this.createdAt,
    this.updatedAt,
  });

  factory PayrollSettingsModel.fromJson(Map<String, dynamic> json) {
    return PayrollSettingsModel(
      id: _asInt(json['id']),
      company: _asInt(json['company']),
      companyName: json['company_name'] as String? ?? '',
      payrollFrequency: json['payroll_frequency'] as String? ?? 'MONTHLY',
      currency: json['currency'] as String? ?? 'USD',
      payPeriodStartDay: _asInt(json['pay_period_start_day'], 1),
      payPeriodEndDay: _asInt(json['pay_period_end_day'], 31),
      defaultPaymentDate: _asInt(json['default_payment_date'], 1),
      useFixed30Days: json['use_fixed_30_days'] as bool? ?? true,
      overtimeCalculationEnabled:
          json['overtime_calculation_enabled'] as bool? ?? false,
      standardWorkingHoursPerDay: _asDouble(
        json['standard_working_hours_per_day'],
        8,
      ),
      overtimeMultiplier: _asDouble(json['overtime_multiplier'], 1.5),
      taxCalculationEnabled: json['tax_calculation_enabled'] as bool? ?? false,
      autoCalculateTax: json['auto_calculate_tax'] as bool? ?? false,
      roundTax: json['round_tax'] as bool? ?? false,
      autoCalculateStatutoryDeductions:
          json['auto_calculate_statutory_deductions'] as bool? ?? false,
      fiscalStart: _asDate(json['fiscal_start']),
      fiscalEnd: _asDate(json['fiscal_end']),
      exemptionType: json['exemption_type'] as String? ?? 'FIXED',
      exemptionAmount: _asInt(json['exemption_amount']),
      companyTaxPercentage: _asDouble(json['company_tax_percentage'], 100),
      rebatePercentage: _asDouble(json['rebate_percentage'], 3),
      allowNegativePay: json['allow_negative_pay'] as bool? ?? false,
      roundToNearestCent: json['round_to_nearest_cent'] as bool? ?? false,
      allowLatePenalty: json['allow_late_penalty'] as bool? ?? false,
      lateDaysAmount: _asDouble(json['late_days_amount'], 1),
      lateDaysThreshold: _asInt(json['late_days_threshold'], 3),
      latePenaltyPercentage: _asDouble(json['late_penalty_percentage'], 80),
      createdAt: _asDate(json['created_at']),
      updatedAt: _asDate(json['updated_at']),
    );
  }

  /// Tax details that only mean something when tax is calculated automatically.
  bool get hasAutoTax => taxCalculationEnabled && autoCalculateTax;

  bool get exemptionIsPercentage => exemptionType == 'PERCENTAGE';
}

/// Module data of `payroll-settings/{id}/history/`.
class PayrollSettingsHistoryByIdData {
  final String? modelName;
  final String? companyName;

  const PayrollSettingsHistoryByIdData({this.modelName, this.companyName});

  factory PayrollSettingsHistoryByIdData.fromJson(Map<String, dynamic> json) {
    return PayrollSettingsHistoryByIdData(
      modelName: json['model_name']?.toString(),
      companyName: json['company_name']?.toString(),
    );
  }
}
