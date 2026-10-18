import '../../models/salaryAdvance/emergency_advance_payout_models.dart';
import '../../models/salaryAdvance/my_advance_models.dart';
import '../../models/salaryAdvance/salary_advance_details_models.dart';
import '../../models/salaryAdvance/salary_advance_management_models.dart';
import '../../services/download_manager.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import 'salary_advance_repository_base.dart';

/// The signed-in employee's own advances (`salary-advances/employee/…`).
///
/// These routes are guarded by `my-advances`, which an employee holds and
/// `salary-advance-management` (what the management repository's routes need)
/// they do not. Responses reuse the management shapes: the advance is the same
/// serializer as `fetch-advance`, and the pay-period options are the same
/// `utils` response.
class MyAdvanceRepository extends SalaryAdvanceRepositoryBase {
  MyAdvanceRepository({
    required super.apiService,
    required super.downloadManager,
    super.backend,
  });

  /// `GET …/employee/my-portfolio/` — every advance the employee holds, their
  /// lifetime totals and the next deduction, in one call.
  Future<MyAdvancePortfolio> fetchPortfolio() async {
    return MyAdvancePortfolio.fromJson(
      await getJson(
        ApiEndpoints.myAdvancePortfolio,
        failureMessage: 'Failed to fetch your salary advances',
      ),
    );
  }

  /// The pay periods an advance's recovery may start in, for the signed-in
  /// employee. [companyId] is required by the backend; a period whose payroll
  /// is already approved for the employee comes back carrying
  /// `approved_payroll_run_id`. [pageParams] is a previous page's
  /// `nextPageQueryParams`.
  Future<SalaryAdvanceUtilsResponse> fetchPayPeriods({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    return SalaryAdvanceUtilsResponse.fromJson(
      await getJson(
        ApiEndpoints.myAdvanceUtils,
        queryParams: {
          'company_id': companyId,
          'pay_period': true,
          if (search != null && search.isNotEmpty) 'pay_period_search': search,
          ...?pageParams,
        },
        failureMessage: 'Failed to fetch pay periods',
      ),
    );
  }

  /// `GET …/employee/advance-headroom/` — how much the caller may advance
  /// against [payPeriodId] (basic salary and projected net pay), the same
  /// answer the management form gets. [excludeAdvanceId] is the Draft being
  /// edited, so it doesn't count against itself. There are no loan installment
  /// choices here: the employee endpoint doesn't accept them.
  Future<EmergencyAdvanceHeadroomEvaluation> fetchAdvanceHeadroom({
    required int payPeriodId,
    int? excludeAdvanceId,
  }) async {
    final json = await getJson(
      ApiEndpoints.myAdvanceHeadroom,
      queryParams: {
        'recovery_start_period': payPeriodId,
        if (excludeAdvanceId != null) 'exclude_advance': excludeAdvanceId,
      },
      failureMessage: 'Could not work out the advance limit',
    );
    final evaluation = EmergencyAdvanceHeadroomEvaluation.tryParse(json);
    if (evaluation == null) {
      throw ApiException(message: 'Could not work out the advance limit');
    }
    return evaluation;
  }

  Future<SalaryAdvanceDetailModel> fetchDetails(int id) async {
    return SalaryAdvanceDetailModel.fromJson(
      await getJson(
        ApiEndpoints.myAdvanceDetails(id.toString()),
        failureMessage: 'Failed to fetch your salary advance',
      ),
    );
  }

  /// Creates a Draft. The employee is always the caller; the backend sets it.
  Future<SalaryAdvanceDetailModel> createAdvance(
    Map<String, dynamic> data,
  ) async {
    final response = await apiService.post(
      ApiEndpoints.myAdvanceCreate,
      data: data,
      requiresAuth: true,
      backend: backend,
    );
    return SalaryAdvanceDetailModel.fromJson(
      decodeOrThrow(response, 'Failed to create the advance request'),
    );
  }

  /// `PUT` (a partial update, Draft advances only).
  Future<SalaryAdvanceDetailModel> updateAdvance(
    int id,
    Map<String, dynamic> data,
  ) async {
    final response = await apiService.put(
      ApiEndpoints.myAdvanceUpdate(id.toString()),
      data,
      requiresAuth: true,
      backend: backend,
    );
    return SalaryAdvanceDetailModel.fromJson(
      decodeOrThrow(response, 'Failed to update the advance request'),
    );
  }

  Future<SalaryAdvanceDetailModel> submitAdvance(int id) async {
    final response = await apiService.post(
      ApiEndpoints.myAdvanceSubmit(id.toString()),
      requiresAuth: true,
      backend: backend,
    );
    return SalaryAdvanceDetailModel.fromJson(
      decodeOrThrow(response, 'Failed to submit the advance request'),
    );
  }

  /// Success is HTTP 204 with an empty body.
  Future<void> deleteAdvance(int id) async {
    final response = await apiService.delete(
      ApiEndpoints.myAdvanceDelete(id.toString()),
      requiresAuth: true,
      backend: backend,
    );
    decodeOrThrow(response, 'Failed to delete the advance request');
  }

  /// Never throws: the download still works without the picker, which is all a
  /// failed call here costs.
  Future<SalaryAdvanceApplicationTemplates?> fetchApplicationTemplates(
    int id,
  ) async {
    try {
      return SalaryAdvanceApplicationTemplates.fromJson(
        await getJson(
          ApiEndpoints.myAdvanceApplicationTemplates(id.toString()),
          failureMessage: 'Failed to fetch application templates',
        ),
      );
    } catch (_) {
      return null;
    }
  }

  Future<DownloadResult> downloadApplicationPdf(int id, {int? templateId}) {
    final endpoint = ApiEndpoints.myAdvanceApplicationPdf(id.toString());
    return download(
      endpoint: templateId == null
          ? endpoint
          : '$endpoint?template_id=$templateId',
      fileName: 'salary_advance_application_$id',
      failureMessage: 'Failed to download your advance application',
    );
  }
}
