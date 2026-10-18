import '../../models/loan/loan_calculator_models.dart';
import '../../utils/api_endpoints.dart';
import '../salaryAdvanceRepositories/salary_advance_repository_base.dart';

/// Loan Calculator (`calculator/…`, guarded by `loan-calculator → calculate`).
///
/// Four POSTs that compute and save nothing. The company / employee / loan type
/// / active loan lookups behind the forms are Loan Management's, read through
/// `LoanManagementRepository`.
class LoanCalculatorRepository extends SalaryAdvanceRepositoryBase {
  LoanCalculatorRepository({
    required super.apiService,
    required super.downloadManager,
    super.backend,
  });

  Future<Map<String, dynamic>> _post(
    String endpoint,
    Map<String, dynamic> body,
    String failureMessage,
  ) async {
    final response = await apiService.post(
      endpoint,
      data: body,
      requiresAuth: true,
      backend: backend,
    );
    return decodeOrThrow(response, failureMessage);
  }

  Future<LoanInstallmentResult> calculateInstallment({
    required String loanAmount,
    required String interestRate,
    required int totalInstallments,
    required LoanCalculationMethod method,
  }) async {
    return LoanInstallmentResult.fromJson(
      await _post(ApiEndpoints.loanCalculatorInstallment, {
        'loan_amount': loanAmount,
        'interest_rate': interestRate,
        'total_installments': totalInstallments,
        'calculation_method': method.apiValue,
      }, 'The calculation could not be completed'),
    );
  }

  Future<LoanScheduleResult> generateSchedule({
    required String loanAmount,
    required String interestRate,
    required int totalInstallments,
    required String startDate,
    required LoanCalculationMethod method,
  }) async {
    return LoanScheduleResult.fromJson(
      await _post(ApiEndpoints.loanCalculatorSchedule, {
        'loan_amount': loanAmount,
        'interest_rate': interestRate,
        'total_installments': totalInstallments,
        'start_date': startDate,
        'calculation_method': method.apiValue,
      }, 'The schedule could not be generated'),
    );
  }

  Future<LoanEligibilityResult> checkEligibility({
    required String employeeId,
    required int loanTypeId,
    required String requestedAmount,
    int? totalInstallments,
  }) async {
    return LoanEligibilityResult.fromJson(
      await _post(ApiEndpoints.loanCalculatorEligibility, {
        'employee_id': employeeId,
        'loan_type_id': loanTypeId,
        'requested_amount': requestedAmount,
        // Optional: without it the estimate is priced at the type's maximum
        // tenure, which flatters the debt ratio.
        if (totalInstallments != null) 'total_installments': totalInstallments,
      }, 'The eligibility check could not be completed'),
    );
  }

  Future<LoanSettlementResult> calculateEarlySettlement({
    required int loanId,
    required String settlementDate,
    required String penaltyRate,
  }) async {
    return LoanSettlementResult.fromJson(
      await _post(
        ApiEndpoints.loanCalculatorEarlySettlement(loanId.toString()),
        {'settlement_date': settlementDate, 'penalty_rate': penaltyRate},
        'The settlement could not be calculated',
      ),
    );
  }
}
