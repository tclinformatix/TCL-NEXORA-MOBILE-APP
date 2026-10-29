import '../salary/salary_type_common_models.dart';

// Loan Types (`service_payroll/loan-types/…`): what a company lends, how much,
// at what interest and over how long. Company, choice-list and history shapes
// are the salary types' (`salary_type_common_models.dart`): the utils builder
// and the audit serializer are the same.

int _asInt(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  return int.tryParse(v?.toString() ?? '') ?? fallback;
}

/// Money and percentages arrive as strings (`"100000.00"`); `null` stays `null`
/// because a fixed type has no percentage and a percentage one has no amount.
double? _asNullableDouble(dynamic v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString());
}

DateTime? _asDate(dynamic v) {
  if (v == null) return null;
  return DateTime.tryParse(v.toString());
}

// ── Choices ─────────────────────────────────────────────────────────────────

/// The lists a loan type picks from, used until (and unless) utils sends the
/// real ones. The values are the model's; the labels the server's own.
const List<SalaryTypeChoice> defaultLoanRepaymentTypes = [
  SalaryTypeChoice('MONTHLY', 'Monthly Installments'),
  SalaryTypeChoice('QUARTERLY', 'Quarterly Installments'),
  SalaryTypeChoice('LUMP_SUM', 'Lump Sum'),
  SalaryTypeChoice('DEDUCTION', 'Salary Deduction'),
];

const List<SalaryTypeChoice> defaultLoanLimitTypes = [
  SalaryTypeChoice('FIXED', 'Fixed Amount'),
  SalaryTypeChoice('PERCENTAGE', 'Percentage of Salary'),
];

const List<SalaryTypeChoice> defaultLoanInterestMethods = [
  SalaryTypeChoice('FLAT', 'Flat Rate'),
  SalaryTypeChoice('REDUCING_BALANCE', 'Reducing Balance'),
];

// ── Utils ───────────────────────────────────────────────────────────────────

/// Response of `GET loan-types/utils/?static=true`: the companies and the three
/// choice lists (each a `{VALUE: "Label"}` map).
class LoanTypeUtilsResponse {
  final List<SalaryTypeCompanyModel> companies;
  final List<SalaryTypeChoice> repaymentTypes;
  final List<SalaryTypeChoice> limitTypes;
  final List<SalaryTypeChoice> interestMethods;

  const LoanTypeUtilsResponse({
    required this.companies,
    this.repaymentTypes = const [],
    this.limitTypes = const [],
    this.interestMethods = const [],
  });

  factory LoanTypeUtilsResponse.fromJson(Map<String, dynamic> json) {
    final companiesRaw = json['companies'] as List<dynamic>? ?? const [];
    return LoanTypeUtilsResponse(
      companies: companiesRaw
          .whereType<Map<String, dynamic>>()
          .map(SalaryTypeCompanyModel.fromJson)
          .toList(growable: false),
      repaymentTypes: parseSalaryTypeChoices(json['repayment_types']),
      limitTypes: parseSalaryTypeChoices(json['max_loan_calculation_types']),
      interestMethods: parseSalaryTypeChoices(json['interest_methods']),
    );
  }
}

// ── Loan type ───────────────────────────────────────────────────────────────

/// A loan type as `fetch-all/` sends it. The details page has its own, richer
/// [LoanTypeDetailModel].
class LoanTypeModel {
  final int id;
  final String loanName;
  final String loanCode;

  /// `FIXED` (a cap in taka) or `PERCENTAGE` (of the employee's salary).
  final String limitType;
  final String limitTypeDisplay;

  /// The cap of a fixed type.
  final double? maxLoanAmount;

  /// The cap of a percentage type, as a share of salary (`200` = twice it).
  final double? maxLoanPercentage;

  /// Annual, in percent.
  final double interestRate;

  /// `FLAT` or `REDUCING_BALANCE`.
  final String interestMethod;
  final String interestMethodDisplay;
  final int maxRepaymentPeriodMonths;
  final String repaymentType;
  final String repaymentTypeDisplay;

  /// An employee may hold more than one loan of this type at once.
  final bool allowMultiple;
  final bool isActive;

  const LoanTypeModel({
    required this.id,
    required this.loanName,
    required this.loanCode,
    required this.limitType,
    required this.limitTypeDisplay,
    this.maxLoanAmount,
    this.maxLoanPercentage,
    required this.interestRate,
    required this.interestMethod,
    required this.interestMethodDisplay,
    required this.maxRepaymentPeriodMonths,
    required this.repaymentType,
    required this.repaymentTypeDisplay,
    required this.allowMultiple,
    required this.isActive,
  });

  factory LoanTypeModel.fromJson(Map<String, dynamic> json) {
    return LoanTypeModel(
      id: _asInt(json['id']),
      loanName: json['loan_name'] as String? ?? '',
      loanCode: json['loan_code'] as String? ?? '',
      limitType: json['max_loan_calculation_type'] as String? ?? 'FIXED',
      limitTypeDisplay:
          json['max_loan_calculation_type_display'] as String? ?? '',
      maxLoanAmount: _asNullableDouble(json['max_loan_amount']),
      maxLoanPercentage: _asNullableDouble(json['max_loan_percentage']),
      interestRate: _asNullableDouble(json['interest_rate']) ?? 0,
      interestMethod: json['interest_method'] as String? ?? 'FLAT',
      interestMethodDisplay: json['interest_method_display'] as String? ?? '',
      maxRepaymentPeriodMonths: _asInt(json['max_repayment_period_months']),
      repaymentType: json['repayment_type'] as String? ?? '',
      repaymentTypeDisplay: json['repayment_type_display'] as String? ?? '',
      allowMultiple: json['allow_multiple'] as bool? ?? false,
      isActive: json['is_active'] as bool? ?? false,
    );
  }

  bool get isPercentage => limitType == 'PERCENTAGE';
}

/// A loan type as `{pk}/details/` (and create / update) sends it: the list row
/// plus its company, description and audit dates.
class LoanTypeDetailModel extends LoanTypeModel {
  final SalaryTypeCompanyModel? company;
  final String description;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const LoanTypeDetailModel({
    required super.id,
    required super.loanName,
    required super.loanCode,
    required super.limitType,
    required super.limitTypeDisplay,
    super.maxLoanAmount,
    super.maxLoanPercentage,
    required super.interestRate,
    required super.interestMethod,
    required super.interestMethodDisplay,
    required super.maxRepaymentPeriodMonths,
    required super.repaymentType,
    required super.repaymentTypeDisplay,
    required super.allowMultiple,
    required super.isActive,
    this.company,
    required this.description,
    this.createdAt,
    this.updatedAt,
  });

  factory LoanTypeDetailModel.fromJson(Map<String, dynamic> json) {
    final base = LoanTypeModel.fromJson(json);
    final companyRaw = json['company_details'];
    return LoanTypeDetailModel(
      id: base.id,
      loanName: base.loanName,
      loanCode: base.loanCode,
      limitType: base.limitType,
      limitTypeDisplay: base.limitTypeDisplay,
      maxLoanAmount: base.maxLoanAmount,
      maxLoanPercentage: base.maxLoanPercentage,
      interestRate: base.interestRate,
      interestMethod: base.interestMethod,
      interestMethodDisplay: base.interestMethodDisplay,
      maxRepaymentPeriodMonths: base.maxRepaymentPeriodMonths,
      repaymentType: base.repaymentType,
      repaymentTypeDisplay: base.repaymentTypeDisplay,
      allowMultiple: base.allowMultiple,
      isActive: base.isActive,
      // The serializer sends `{}` when there is no company.
      company: companyRaw is Map<String, dynamic> && companyRaw.isNotEmpty
          ? SalaryTypeCompanyModel.fromJson(companyRaw)
          : null,
      description: json['description'] as String? ?? '',
      createdAt: _asDate(json['created_at']),
      updatedAt: _asDate(json['updated_at']),
    );
  }
}

class LoanTypesListResponseModel {
  final int count;
  final int totalPages;
  final int currentPage;
  final int pageSize;
  final List<LoanTypeModel> results;

  const LoanTypesListResponseModel({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.pageSize,
    required this.results,
  });

  factory LoanTypesListResponseModel.fromJson(Map<String, dynamic> json) {
    final resultsRaw = json['results'] as List<dynamic>? ?? const [];
    return LoanTypesListResponseModel(
      count: _asInt(json['count']),
      totalPages: _asInt(json['total_pages'], 1),
      currentPage: _asInt(json['current_page'], 1),
      pageSize: _asInt(json['page_size'], 20),
      results: resultsRaw
          .whereType<Map<String, dynamic>>()
          .map(LoanTypeModel.fromJson)
          .toList(growable: false),
    );
  }
}
