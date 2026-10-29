import 'package:nexora/models/loan/loan_calculator_models.dart';
import 'package:nexora/models/loan/loan_management_models.dart';
import 'package:nexora/models/salaryAdvance/salary_advance_management_models.dart';
import 'package:nexora/models/utils_paginated_list_model.dart';
import 'package:nexora/repositories/loanRepositories/loan_calculator_repository.dart';

import 'loan_fixtures.dart' show loanTypesJson;

// Canned Loan Calculator responses and the fake repository that serves them.
// The calculator returns raw Decimals, which the JSON encoder writes as
// strings, so every figure below is one.

/// `calculate-installment/` for 120,000 at 12% over 12 months, flat rate.
Map<String, dynamic> installmentJson({String method = 'simple'}) => {
  'loan_amount': '120000',
  'interest_rate': '12',
  'total_installments': 12,
  'calculation_method': method,
  'installment_amount': method == 'simple' ? '11200.00' : '10661.85',
  'total_interest': method == 'simple' ? '14400.00' : '7942.20',
  'total_payable': method == 'simple' ? '134400.00' : '127942.20',
  'effective_rate': method == 'simple' ? '12' : '6.6185',
};

/// `generate-schedule/` for a 3-installment loan.
Map<String, dynamic> scheduleJson() => {
  'loan_details': {
    'loan_amount': '30000',
    'interest_rate': '12',
    'total_installments': 3,
    'start_date': '2026-11-01',
    'calculation_method': 'simple',
  },
  'summary': {
    'total_interest': '900.00',
    'total_payable': '30900.00',
    'monthly_installment': '10300.00',
  },
  'schedule': [
    for (var i = 0; i < 3; i++)
      {
        'installment_number': i + 1,
        'due_date': const ['2026-11-01', '2026-12-01', '2027-01-01'][i],
        'installment_amount': '10300.00',
        'principal_amount': '10000.00',
        'interest_amount': '300.00',
        'balance_before': '${30000 - i * 10000}.00',
        'balance_after': '${20000 - i * 10000}.00',
      },
  ],
};

/// `check-eligibility/`.
Map<String, dynamic> eligibilityJson({bool eligible = true}) => {
  'eligible': eligible,
  'checks': [
    {
      'check': 'Employee Status',
      'passed': true,
      'message': 'Employee is active',
    },
    {
      'check': 'Debt-to-Income Ratio',
      'passed': eligible,
      'message': eligible
          ? 'Debt ratio 18.3% is acceptable'
          : 'Debt ratio 52.0% exceeds maximum 40%',
    },
  ],
  'recommended_amount': '50000.00',
  'estimated_installment': '4375.00',
  'total_monthly_obligations': '9100.00',
  'details': {
    'employee_id': 'TCL10125',
    'loan_type': 'Car Loan',
    'requested_amount': '50000.00',
    'max_loan_amount': '100000.00',
    'max_installments': 24,
    'total_installments': 12,
    'interest_rate': '5.00',
    'monthly_gross': '50000.00',
    'debt_to_income_ratio': '18.2',
    'active_loans_count': 1,
    'employment_days': 900,
  },
};

/// An unknown employee or loan type: a 200 with nothing but a reason.
Map<String, dynamic> eligibilityNotFoundJson() => {
  'eligible': false,
  'reason': 'Employee or loan type not found',
  'details': {},
};

/// `{pk}/early-settlement/`.
Map<String, dynamic> settlementJson() => {
  'remaining_principal': '40000.00',
  'accrued_interest': '166.67',
  'penalty_amount': '800.00',
  'total_settlement_amount': '40966.67',
  'settlement_date': '2026-10-18',
  'days_since_last_payment': 20,
};

/// A row of `utils/?loan=true`: only a loan with a balance to settle, trimmed to
/// what the picker names.
Map<String, dynamic> settleableLoanJson({
  int id = 41,
  String employeeId = 'TCL10125',
  String first = 'Ahsanul',
  String middle = '',
  String last = 'Amin Shanto',
  String type = 'Car Loan',
  String remaining = '40000.00',
  String status = 'ACTIVE',
}) => {
  'id': id,
  'employee__employee_id': employeeId,
  'employee__employee_first_name': first,
  'employee__employee_middle_name': middle,
  'employee__employee_last_name': last,
  'loan_type__loan_name': type,
  'remaining_balance': remaining,
  'status': status,
};

/// A row of `utils/?employee=true`.
Map<String, dynamic> calculatorEmployeeJson({
  String employeeId = 'TCL10125',
  String first = 'Ahsanul',
  String last = 'Amin Shanto',
}) => {
  'employee_id': employeeId,
  'employee_first_name': first,
  'employee_middle_name': '',
  'employee_last_name': last,
  'employee_department__name': 'SQA',
  'employee_designation__title': 'Engineer',
};

/// One page of a paged utils list, with a `next` URL when [next] is given.
Map<String, dynamic> utilsPageJson(
  List<Map<String, dynamic>> results, {
  String? next,
}) => {'count': results.length, 'next': next, 'results': results};

/// Serves canned calculator responses and records what it was asked.
class FakeLoanCalculatorRepository implements LoanCalculatorRepository {
  Map<String, dynamic> installment = installmentJson();
  Map<String, dynamic> schedule = scheduleJson();
  Map<String, dynamic> eligibility = eligibilityJson();
  Map<String, dynamic> settlement = settlementJson();

  /// Thrown by every call when set.
  Object? error;

  /// Thrown by `utils/` calls that ask for a company's lists, when set.
  Object? scopedUtilsError;

  /// What `utils/` answers for each list.
  List<Map<String, dynamic>> employees = [calculatorEmployeeJson()];
  List<Map<String, dynamic>> loans = [settleableLoanJson()];

  /// The `next` URL of the first page of each list (null = no more).
  String? employeesNext;
  String? loansNext;

  /// Every `utils/` call, as the flags and params it carried.
  final List<Map<String, Object?>> utilsCalls = [];

  final List<Map<String, Object?>> installmentCalls = [];
  final List<Map<String, Object?>> scheduleCalls = [];
  final List<Map<String, Object?>> eligibilityCalls = [];
  final List<Map<String, Object?>> settlementCalls = [];

  @override
  Future<LoanCalculatorUtilsResponse> fetchUtils({
    bool static_ = false,
    int? companyId,
    bool employee = false,
    String? employeeSearch,
    Map<String, dynamic>? employeePageParams,
    bool loanType = false,
    String? loanTypeSearch,
    Map<String, dynamic>? loanTypePageParams,
    bool loan = false,
    String? loanSearch,
    Map<String, dynamic>? loanPageParams,
  }) async {
    utilsCalls.add({
      'static': static_,
      'company_id': companyId,
      'employee': employee,
      'employee_search': employeeSearch,
      'employee_page_params': employeePageParams,
      'loan_type': loanType,
      'loan_type_search': loanTypeSearch,
      'loan': loan,
      'loan_search': loanSearch,
      'loan_page_params': loanPageParams,
    });
    if (error != null) throw error!;
    if (companyId != null && scopedUtilsError != null) throw scopedUtilsError!;
    return LoanCalculatorUtilsResponse(
      companies: static_
          ? [SalaryAdvanceCompanyModel(id: 7, name: 'Tanvir Constructions')]
          : const [],
      employees: employee
          ? UtilsPaginatedList.fromJson(
              utilsPageJson(employees, next: employeesNext),
              SalaryAdvanceEmployeeOptionModel.fromJson,
            )
          : null,
      loanTypes: loanType
          ? UtilsPaginatedList.fromJson(
              loanTypesJson(),
              LoanTypeOptionModel.fromJson,
            )
          : null,
      loans: loan
          ? UtilsPaginatedList.fromJson(
              utilsPageJson(loans, next: loansNext),
              LoanSettlementOption.fromJson,
            )
          : null,
    );
  }

  @override
  Future<LoanInstallmentResult> calculateInstallment({
    required String loanAmount,
    required String interestRate,
    required int totalInstallments,
    required LoanCalculationMethod method,
  }) async {
    installmentCalls.add({
      'loan_amount': loanAmount,
      'interest_rate': interestRate,
      'total_installments': totalInstallments,
      'method': method.apiValue,
    });
    if (error != null) throw error!;
    return LoanInstallmentResult.fromJson(installment);
  }

  @override
  Future<LoanScheduleResult> generateSchedule({
    required String loanAmount,
    required String interestRate,
    required int totalInstallments,
    required String startDate,
    required LoanCalculationMethod method,
  }) async {
    scheduleCalls.add({
      'loan_amount': loanAmount,
      'interest_rate': interestRate,
      'total_installments': totalInstallments,
      'start_date': startDate,
      'method': method.apiValue,
    });
    if (error != null) throw error!;
    return LoanScheduleResult.fromJson(schedule);
  }

  @override
  Future<LoanEligibilityResult> checkEligibility({
    required String employeeId,
    required int loanTypeId,
    required String requestedAmount,
    int? totalInstallments,
  }) async {
    eligibilityCalls.add({
      'employee_id': employeeId,
      'loan_type_id': loanTypeId,
      'requested_amount': requestedAmount,
      'total_installments': totalInstallments,
    });
    if (error != null) throw error!;
    return LoanEligibilityResult.fromJson(eligibility);
  }

  @override
  Future<LoanSettlementResult> calculateEarlySettlement({
    required int loanId,
    required String settlementDate,
    required String penaltyRate,
  }) async {
    settlementCalls.add({
      'loan_id': loanId,
      'settlement_date': settlementDate,
      'penalty_rate': penaltyRate,
    });
    if (error != null) throw error!;
    return LoanSettlementResult.fromJson(settlement);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
