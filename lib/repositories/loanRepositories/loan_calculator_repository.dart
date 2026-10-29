import '../../models/loan/loan_calculator_models.dart';
import '../../utils/api_endpoints.dart';
import '../salaryAdvanceRepositories/salary_advance_repository_base.dart';

/// Loan Calculator (`calculator/…`, guarded by `loan-calculator → calculate`).
///
/// Four POSTs that compute and save nothing, and the flag-based `utils/`
/// (`loan-calculator → view`) behind the forms: the companies, and a company's
/// employees, loan types and settleable loans, each only when its flag is asked
/// for. Nothing here needs Loan Management's permissions.
class LoanCalculatorRepository extends SalaryAdvanceRepositoryBase {
  LoanCalculatorRepository({
    required super.apiService,
    required super.downloadManager,
    super.backend,
  });

  /// The flags `utils/` reads. A "Load More" page's `next` URL carries every
  /// flag of the request that produced it, so the others are dropped there:
  /// a page of loans must not fetch the employees again.
  static const Set<String> _flags = {'static', 'employee', 'loan_type', 'loan'};

  /// `GET calculator/utils/`.
  ///
  /// - [static_] gives the companies.
  /// - With a [companyId], [employee], [loanType] and [loan] give that company's
  ///   paged lists — as many as are asked for in one call. Only active loan
  ///   types are listed, and only loans that still have a balance.
  /// - [employeeSearch] / [loanSearch] / [loanTypeSearch] search one list on the
  ///   server; a `*PageParams` is that list's previous page's
  ///   `nextPageQueryParams`.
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
    Map<String, dynamic> pageOf(Map<String, dynamic>? params, String flag) => {
      for (final entry in (params ?? const <String, dynamic>{}).entries)
        if (!_flags.contains(entry.key) || entry.key == flag)
          entry.key: entry.value,
    };

    final json = await getJson(
      ApiEndpoints.loanCalculatorUtils,
      queryParams: {
        if (static_) 'static': true,
        if (companyId != null) 'company_id': companyId,
        if (employee) 'employee': true,
        if (employeeSearch != null && employeeSearch.isNotEmpty)
          'employee_search': employeeSearch,
        if (loanType) 'loan_type': true,
        if (loanTypeSearch != null && loanTypeSearch.isNotEmpty)
          'loan_type_search': loanTypeSearch,
        if (loan) 'loan': true,
        if (loanSearch != null && loanSearch.isNotEmpty)
          'loan_search': loanSearch,
        ...pageOf(employeePageParams, 'employee'),
        ...pageOf(loanTypePageParams, 'loan_type'),
        ...pageOf(loanPageParams, 'loan'),
      },
      failureMessage: 'Failed to fetch loan calculator filters',
    );
    return LoanCalculatorUtilsResponse.fromJson(json);
  }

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
