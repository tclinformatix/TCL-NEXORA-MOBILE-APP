import '../../models/loan/loan_details_models.dart';
import '../../models/loan/loan_management_models.dart';
import '../../models/loan/my_loan_models.dart';
import '../../models/salaryAdvance/salary_advance_details_models.dart';
import '../../services/download_manager.dart';
import '../../utils/api_endpoints.dart';
import '../salaryAdvanceRepositories/salary_advance_repository_base.dart';

/// The signed-in employee's own loans (`loan/employee/…`).
///
/// These routes are guarded by `my-loans` (or `employee-loan-request`), which an
/// employee holds and `loan-management` (what [LoanManagementRepository]'s
/// routes need) they do not. Responses reuse the management shapes: a loan is
/// the same serializer as `detail/`, and the option lists are the same `utils`
/// response.
class MyLoanRepository extends SalaryAdvanceRepositoryBase {
  MyLoanRepository({
    required super.apiService,
    required super.downloadManager,
    super.backend,
  });

  /// `GET …/employee/my-portfolio/` — every loan the employee holds, their
  /// lifetime totals and the next deduction, in one call.
  Future<MyLoanPortfolio> fetchPortfolio() async {
    return MyLoanPortfolio.fromJson(
      await getJson(
        ApiEndpoints.myLoanPortfolio,
        failureMessage: 'Failed to fetch your loans',
      ),
    );
  }

  /// The loan types the employee's company offers (with the ceilings the form
  /// checks against). [companyId] is required by the backend — it is the
  /// employee's own, from the portfolio. [pageParams] is a previous page's
  /// `nextPageQueryParams`.
  Future<LoanUtilsResponse> fetchLoanTypes({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    return LoanUtilsResponse.fromJson(
      await getJson(
        ApiEndpoints.myLoanUtils,
        queryParams: {
          'company_id': companyId,
          'loan_type': true,
          if (search != null && search.isNotEmpty) 'loan_type_search': search,
          ...?pageParams,
        },
        failureMessage: 'Failed to fetch loan types',
      ),
    );
  }

  /// When repayment of a new loan of [loanTypeId] could start. Never throws:
  /// it only pre-fills a date the user can still change.
  Future<LoanSuggestedStart?> fetchSuggestedStart(int loanTypeId) async {
    try {
      return LoanSuggestedStart.fromJson(
        await getJson(
          ApiEndpoints.myLoanSuggestiveRecovery,
          queryParams: {'loan_type': loanTypeId},
          failureMessage: 'Could not suggest a repayment start date',
        ),
      );
    } catch (_) {
      return null;
    }
  }

  Future<LoanDetailModel> fetchDetails(int id) async {
    return LoanDetailModel.fromJson(
      await getJson(
        ApiEndpoints.myLoanDetails(id.toString()),
        failureMessage: 'Failed to fetch your loan',
      ),
    );
  }

  /// The amortization table of one of the caller's loans; empty unless the
  /// company charges interest.
  Future<LoanAmortization> fetchInstallmentSchedule(int id) async {
    return LoanAmortization.fromJson(
      await getJson(
        ApiEndpoints.myLoanInstallmentSchedule(id.toString()),
        failureMessage: 'Failed to fetch the interest breakdown',
      ),
    );
  }

  /// Creates a Draft. The employee is always the caller; the backend sets it.
  Future<LoanDetailModel> createLoan(Map<String, dynamic> data) async {
    final response = await apiService.post(
      ApiEndpoints.myLoanCreate,
      data: data,
      requiresAuth: true,
      backend: backend,
    );
    return LoanDetailModel.fromJson(
      decodeOrThrow(response, 'Failed to create the loan request'),
    );
  }

  /// `PATCH` (a partial update, Draft loans only).
  Future<LoanDetailModel> updateLoan(int id, Map<String, dynamic> data) async {
    final response = await apiService.patch(
      ApiEndpoints.myLoanUpdate(id.toString()),
      data: data,
      requiresAuth: true,
      backend: backend,
    );
    return LoanDetailModel.fromJson(
      decodeOrThrow(response, 'Failed to update the loan request'),
    );
  }

  Future<LoanDetailModel> submitLoan(int id) async {
    final response = await apiService.post(
      ApiEndpoints.myLoanSubmit(id.toString()),
      requiresAuth: true,
      backend: backend,
    );
    return LoanDetailModel.fromJson(
      decodeOrThrow(response, 'Failed to submit the loan request'),
    );
  }

  /// Success is HTTP 204 with an empty body.
  Future<void> deleteLoan(int id) async {
    final response = await apiService.delete(
      ApiEndpoints.myLoanDelete(id.toString()),
      requiresAuth: true,
      backend: backend,
    );
    decodeOrThrow(response, 'Failed to delete the loan request');
  }

  /// Never throws: the download still works without the picker, which is all a
  /// failed call here costs.
  Future<SalaryAdvanceApplicationTemplates?> fetchApplicationTemplates(
    int id,
  ) async {
    try {
      return SalaryAdvanceApplicationTemplates.fromJson(
        await getJson(
          ApiEndpoints.myLoanApplicationTemplates(id.toString()),
          failureMessage: 'Failed to fetch application templates',
        ),
      );
    } catch (_) {
      return null;
    }
  }

  Future<DownloadResult> downloadApplicationPdf(int id, {int? templateId}) {
    final endpoint = ApiEndpoints.myLoanApplicationPdf(id.toString());
    return download(
      endpoint: templateId == null
          ? endpoint
          : '$endpoint?template_id=$templateId',
      fileName: 'loan_application_$id',
      failureMessage: 'Failed to download your loan application',
    );
  }
}
