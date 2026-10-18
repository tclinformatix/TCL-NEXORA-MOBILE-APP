import 'package:nexora/models/loan/loan_calculator_models.dart';
import 'package:nexora/repositories/loanRepositories/loan_calculator_repository.dart';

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

/// Serves canned calculator responses and records what it was asked.
class FakeLoanCalculatorRepository implements LoanCalculatorRepository {
  Map<String, dynamic> installment = installmentJson();
  Map<String, dynamic> schedule = scheduleJson();
  Map<String, dynamic> eligibility = eligibilityJson();
  Map<String, dynamic> settlement = settlementJson();

  /// Thrown by every call when set.
  Object? error;

  final List<Map<String, Object?>> installmentCalls = [];
  final List<Map<String, Object?>> scheduleCalls = [];
  final List<Map<String, Object?>> eligibilityCalls = [];
  final List<Map<String, Object?>> settlementCalls = [];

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
