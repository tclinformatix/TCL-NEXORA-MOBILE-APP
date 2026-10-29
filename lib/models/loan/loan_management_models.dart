import '../salaryAdvance/salary_advance_management_models.dart';
import '../utils_paginated_list_model.dart';

// Loan Management reuses the salary advance feature's option, ERP and
// disbursement models: the two modules share the utils builder, the company /
// employee / pay-period lists and the whole disbursement contract, so there is
// one shape for each and nothing here repeats them. What is loan-only is below.

int _asInt(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  return int.tryParse(v?.toString() ?? '') ?? fallback;
}

double _asDouble(dynamic v, [double fallback = 0]) {
  if (v is num) return v.toDouble();
  return double.tryParse(v?.toString() ?? '') ?? fallback;
}

DateTime? _asDate(dynamic v) => DateTime.tryParse(v?.toString() ?? '');

Map<String, String> _stringMap(dynamic raw) {
  if (raw is! Map) return const {};
  return raw.map(
    (key, value) => MapEntry(key.toString(), value?.toString() ?? ''),
  );
}

List<Map<String, dynamic>> _maps(dynamic raw) =>
    raw is List ? raw.whereType<Map<String, dynamic>>().toList() : const [];

// ── Loan type (the create form's reference parameters) ────────────────────────

/// A company's loan type from `utils?loan_type=true`. The form reads the
/// ceilings off the *selected* option to warn before the server would refuse.
class LoanTypeOptionModel {
  final int id;
  final String code;
  final String name;

  /// `null` for a percentage-of-salary type: the ceiling is a multiple of the
  /// employee's salary then, which only the server can work out.
  final double? maxLoanAmount;
  final double interestRate;
  final int maxRepaymentPeriodMonths;
  final String repaymentType;

  /// `FIXED` or `PERCENTAGE` (of salary). Utils sends it since the loan type
  /// rework; a missing key reads as `FIXED`, the old behaviour.
  final String maxLoanCalculationType;

  /// The share of salary of a `PERCENTAGE` type (`200` = twice the salary).
  final double? maxLoanPercentage;

  /// `FLAT` or `REDUCING_BALANCE`.
  final String interestMethod;

  const LoanTypeOptionModel({
    required this.id,
    required this.code,
    required this.name,
    required this.maxLoanAmount,
    required this.interestRate,
    required this.maxRepaymentPeriodMonths,
    required this.repaymentType,
    this.maxLoanCalculationType = 'FIXED',
    this.maxLoanPercentage,
    this.interestMethod = 'FLAT',
  });

  bool get isPercentage => maxLoanCalculationType == 'PERCENTAGE';

  /// "Car Loan (CAR)" — the label the web uses for the picker.
  String get displayName => code.isEmpty ? name : '$name ($code)';

  factory LoanTypeOptionModel.fromJson(Map<String, dynamic> json) {
    final max = json['max_loan_amount'];
    final percentage = json['max_loan_percentage'];
    final calculationType =
        json['max_loan_calculation_type']?.toString() ?? 'FIXED';
    return LoanTypeOptionModel(
      id: _asInt(json['id']),
      code: json['loan_code']?.toString() ?? '',
      name: json['loan_name']?.toString() ?? '',
      // A percentage type has no fixed ceiling, whatever amount a type that
      // used to be fixed may still carry.
      maxLoanAmount: max == null || calculationType == 'PERCENTAGE'
          ? null
          : _asDouble(max),
      interestRate: _asDouble(json['interest_rate']),
      maxRepaymentPeriodMonths: _asInt(json['max_repayment_period_months']),
      repaymentType: json['repayment_type']?.toString() ?? '',
      maxLoanCalculationType: calculationType,
      maxLoanPercentage: percentage == null ? null : _asDouble(percentage),
      interestMethod: json['interest_method']?.toString() ?? 'FLAT',
    );
  }
}

/// Response of `GET loan/utils/` (and its self-service twin). Each list is only
/// present when its flag was requested.
class LoanUtilsResponse {
  final List<SalaryAdvanceCompanyModel> companies;
  final Map<String, String> status;
  final UtilsPaginatedList<SalaryAdvanceEmployeeOptionModel>? employees;
  final UtilsPaginatedList<SalaryAdvancePayPeriodModel>? payPeriods;
  final UtilsPaginatedList<LoanTypeOptionModel>? loanTypes;

  const LoanUtilsResponse({
    required this.companies,
    required this.status,
    this.employees,
    this.payPeriods,
    this.loanTypes,
  });

  factory LoanUtilsResponse.fromJson(Map<String, dynamic> json) {
    return LoanUtilsResponse(
      companies: _maps(
        json['companies'],
      ).map(SalaryAdvanceCompanyModel.fromJson).toList(growable: false),
      status: _stringMap(json['status']),
      employees: json['employees'] != null
          ? UtilsPaginatedList.fromJson(
              json['employees'],
              SalaryAdvanceEmployeeOptionModel.fromJson,
            )
          : null,
      payPeriods: json['payperiods'] != null
          ? UtilsPaginatedList.fromJson(
              json['payperiods'],
              SalaryAdvancePayPeriodModel.fromJson,
            )
          : null,
      loanTypes: json['loan_types'] != null
          ? UtilsPaginatedList.fromJson(
              json['loan_types'],
              LoanTypeOptionModel.fromJson,
            )
          : null,
    );
  }
}

/// `suggestive-recovery/`: when the repayment of a new loan of this type could
/// start. Both the management and the self-service route answer the same.
class LoanSuggestedStart {
  final DateTime? startDate;
  final bool allowMultiple;
  final int? referenceLoanId;

  const LoanSuggestedStart({
    required this.startDate,
    required this.allowMultiple,
    required this.referenceLoanId,
  });

  factory LoanSuggestedStart.fromJson(Map<String, dynamic> json) {
    return LoanSuggestedStart(
      startDate: _asDate(json['suggestive_recovery_start_date']),
      allowMultiple: json['allow_multiple'] as bool? ?? false,
      referenceLoanId: json['reference_loan_id'] == null
          ? null
          : _asInt(json['reference_loan_id']),
    );
  }
}

// ── List ──────────────────────────────────────────────────────────────────────

class LoanListItemModel {
  final int id;
  final String employeeId;
  final String employeeName;
  final int? companyId;
  final String loanTypeName;
  final String loanAmount;
  final String interestRate;
  final DateTime? loanDate;
  final DateTime? repaymentStartDate;
  final int totalInstallments;
  final String installmentAmount;
  final String totalPaid;
  final String remainingBalance;
  final String status;
  final bool canDelete;
  final DateTime? createdAt;

  const LoanListItemModel({
    required this.id,
    required this.employeeId,
    required this.employeeName,
    required this.companyId,
    required this.loanTypeName,
    required this.loanAmount,
    required this.interestRate,
    required this.loanDate,
    required this.repaymentStartDate,
    required this.totalInstallments,
    required this.installmentAmount,
    required this.totalPaid,
    required this.remainingBalance,
    required this.status,
    required this.canDelete,
    required this.createdAt,
  });

  /// Repaid fraction of the principal, clamped to `0..1`.
  double get repaidFraction {
    final total = _asDouble(loanAmount);
    if (total <= 0) return 0;
    return (_asDouble(totalPaid) / total).clamp(0, 1);
  }

  /// Approved or part-disbursed: money may still be owed to the borrower, which
  /// is what bulk disburse is for. The status arrives from two serializers that
  /// disagree on casing, so it is compared upper-cased.
  bool get isDisbursable => loanIsDisbursableStatus(status);

  factory LoanListItemModel.fromJson(Map<String, dynamic> json) {
    final employee = json['employee_details'] is Map<String, dynamic>
        ? json['employee_details'] as Map<String, dynamic>
        : const <String, dynamic>{};
    return LoanListItemModel(
      id: _asInt(json['id']),
      employeeId: employee['employee_id']?.toString() ?? '',
      employeeName: employee['employee_full_name']?.toString() ?? '',
      companyId: json['company_id'] == null ? null : _asInt(json['company_id']),
      loanTypeName: json['loan_type_name']?.toString() ?? '',
      loanAmount: json['loan_amount']?.toString() ?? '0',
      interestRate: json['interest_rate']?.toString() ?? '0',
      loanDate: _asDate(json['loan_date']),
      repaymentStartDate: _asDate(json['repayment_start_date']),
      totalInstallments: _asInt(json['total_installments']),
      installmentAmount: json['installment_amount']?.toString() ?? '0',
      totalPaid: json['total_paid']?.toString() ?? '0',
      remainingBalance: json['remaining_balance']?.toString() ?? '0',
      status: json['status']?.toString() ?? '',
      canDelete: json['can_delete'] as bool? ?? false,
      createdAt: _asDate(json['created_at']),
    );
  }
}

/// APPROVED, DISBURSED and ACTIVE loans can still be paid out (a part-disbursed
/// loan is ACTIVE and still owed money).
bool loanIsDisbursableStatus(String status) {
  final upper = status.toUpperCase();
  return upper == 'APPROVED' || upper == 'DISBURSED' || upper == 'ACTIVE';
}

class LoanListResponseModel {
  final int count;
  final int totalPages;
  final int currentPage;
  final int pageSize;
  final List<LoanListItemModel> results;

  const LoanListResponseModel({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.pageSize,
    required this.results,
  });

  factory LoanListResponseModel.fromJson(Map<String, dynamic> json) {
    return LoanListResponseModel(
      count: _asInt(json['count']),
      totalPages: _asInt(json['total_pages'], 1),
      currentPage: _asInt(json['current_page'], 1),
      pageSize: _asInt(json['page_size'], 20),
      results: _maps(
        json['results'],
      ).map(LoanListItemModel.fromJson).toList(growable: false),
    );
  }
}

// ── Pay Period Detail (company-statistics) ────────────────────────────────────

/// One loan's line in the Pay Period Detail table. Which pair of amounts is
/// filled depends on the period's `is_processed`: expected / remaining-after
/// before payroll is posted, paid / balance-after once it is.
class LoanPayPeriodStatEntry {
  final SalaryAdvanceStatsEmployeeModel employee;
  final int loanId;
  final String amount;
  final String balance;

  const LoanPayPeriodStatEntry({
    required this.employee,
    required this.loanId,
    required this.amount,
    required this.balance,
  });

  factory LoanPayPeriodStatEntry.fromJson(
    Map<String, dynamic> json, {
    required bool isProcessed,
  }) {
    final employee = json['employee'];
    // The backend names the posted figure `amount_paid`; the web reads
    // `amount_recovered`, which a loan never carries, so both are accepted.
    final posted = json['amount_paid'] ?? json['amount_recovered'];
    return LoanPayPeriodStatEntry(
      employee: SalaryAdvanceStatsEmployeeModel.fromJson(
        employee is Map<String, dynamic> ? employee : const {},
      ),
      loanId: _asInt(json['loan_id']),
      amount:
          (isProcessed ? posted : json['expected_amount'])?.toString() ?? '0',
      balance:
          (isProcessed ? json['balance_after'] : json['remaining_after'])
              ?.toString() ??
          '0',
    );
  }
}

/// A loan whose deduction payroll suspended for the period.
class LoanPayPeriodSkippedEntry {
  final SalaryAdvanceStatsEmployeeModel employee;
  final int loanId;
  final String wouldBeDue;
  final String remainingBalance;

  const LoanPayPeriodSkippedEntry({
    required this.employee,
    required this.loanId,
    required this.wouldBeDue,
    required this.remainingBalance,
  });

  factory LoanPayPeriodSkippedEntry.fromJson(Map<String, dynamic> json) {
    final employee = json['employee'];
    return LoanPayPeriodSkippedEntry(
      employee: SalaryAdvanceStatsEmployeeModel.fromJson(
        employee is Map<String, dynamic> ? employee : const {},
      ),
      loanId: _asInt(json['loan_id']),
      wouldBeDue: json['would_be_due']?.toString() ?? '0',
      remainingBalance: json['remaining_balance']?.toString() ?? '0',
    );
  }
}

class LoanPayPeriodStatistics {
  final int id;
  final String name;
  final DateTime? startDate;
  final DateTime? endDate;
  final bool isProcessed;
  final List<LoanPayPeriodStatEntry> entries;
  final String total;
  final String totalRemaining;
  final List<LoanPayPeriodSkippedEntry> skippedEntries;
  final String skippedTotal;

  const LoanPayPeriodStatistics({
    required this.id,
    required this.name,
    required this.startDate,
    required this.endDate,
    required this.isProcessed,
    required this.entries,
    required this.total,
    required this.totalRemaining,
    required this.skippedEntries,
    required this.skippedTotal,
  });

  /// `null` when the response has no `pay_period` (no pay period was sent).
  static LoanPayPeriodStatistics? tryParse(dynamic json) {
    if (json is! Map<String, dynamic>) return null;
    final isProcessed = json['is_processed'] as bool? ?? false;
    return LoanPayPeriodStatistics(
      id: _asInt(json['id']),
      name: json['name']?.toString() ?? '',
      startDate: _asDate(json['start_date']),
      endDate: _asDate(json['end_date']),
      isProcessed: isProcessed,
      entries: _maps(json['entries'])
          .map(
            (e) => LoanPayPeriodStatEntry.fromJson(e, isProcessed: isProcessed),
          )
          .toList(growable: false),
      total: json['total']?.toString() ?? '0',
      totalRemaining: json['total_remaining']?.toString() ?? '0',
      skippedEntries: _maps(
        json['skipped_entries'],
      ).map(LoanPayPeriodSkippedEntry.fromJson).toList(growable: false),
      skippedTotal: json['skipped_total']?.toString() ?? '0',
    );
  }
}
