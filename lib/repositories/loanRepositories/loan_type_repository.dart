import 'package:dio/dio.dart';

import '../../models/audit_history_models.dart';
import '../../models/loan/loan_type_models.dart';
import '../../models/salary/salary_type_common_models.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import '../../utils/pagination_utils.dart';

/// Loan Types (`loan-types`): the kinds of loan a company offers. The list, the
/// details, create, edit, delete and both audit trails, each guarded by its own
/// action of the `loan-types` feature.
class LoanTypeRepository {
  final ApiService _apiService;
  final BackendSource backend;

  LoanTypeRepository({
    required ApiService apiService,
    this.backend = BackendSource.hrm,
  }) : _apiService = apiService;

  /// The decoded body of a 2xx [response] (an empty map for no body); throws
  /// the backend's own message otherwise — every refusal here is
  /// `{"error": …}`. A delete's success answers `{"detail": …}`, which nothing
  /// reads, so its toast is a fixed string.
  Map<String, dynamic> _decode(Response<dynamic> response, String failure) {
    final decoded = _apiService.safeDecode(response.data);
    final status = response.statusCode;
    if (status != null && status >= 200 && status < 300) {
      return decoded is Map<String, dynamic> ? decoded : const {};
    }
    throw ApiException(
      statusCode: status,
      message: _apiService.extractMessage(decoded) ?? failure,
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  /// `GET loan-types/utils/?static=true` — the companies the user may use and
  /// the repayment types, limit types and interest methods.
  Future<LoanTypeUtilsResponse> fetchUtils() async {
    final response = await _apiService.get(
      ApiEndpoints.loanTypeUtils,
      queryParams: {'static': true},
      requiresAuth: true,
      backend: backend,
    );
    return LoanTypeUtilsResponse.fromJson(
      _decode(response, 'Failed to fetch loan type filters'),
    );
  }

  /// `GET loan-types/fetch-all/`. `company_id` is mandatory server-side; each
  /// filter takes the raw value (`MONTHLY`, `FIXED`, `FLAT`, `true`).
  Future<LoanTypesListResponseModel> fetchLoanTypes({
    required int companyId,
    String? repaymentType,
    String? limitType,
    String? interestMethod,
    bool? allowMultiple,
    bool? isActive,
    String? search,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    final response = await _apiService.get(
      ApiEndpoints.loanTypeFetch,
      queryParams: {
        'company_id': companyId,
        if (repaymentType != null && repaymentType.isNotEmpty)
          'repayment_type': repaymentType,
        if (limitType != null && limitType.isNotEmpty)
          'max_loan_calculation_type': limitType,
        if (interestMethod != null && interestMethod.isNotEmpty)
          'interest_method': interestMethod,
        if (allowMultiple != null) 'allow_multiple': allowMultiple,
        if (isActive != null) 'is_active': isActive,
        if (search != null && search.isNotEmpty) 'search': search,
        if (page != null) 'page': page,
        'page_size': pageSize,
      },
      requiresAuth: true,
      backend: backend,
      cancelToken: cancelToken,
    );
    return LoanTypesListResponseModel.fromJson(
      _decode(response, 'Failed to fetch loan types'),
    );
  }

  /// `GET loan-types/{pk}/details/`.
  Future<LoanTypeDetailModel> fetchDetails(int pk) async {
    final response = await _apiService.get(
      ApiEndpoints.loanTypeDetails(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );
    return LoanTypeDetailModel.fromJson(
      _decode(response, 'Failed to fetch loan type details'),
    );
  }

  /// `POST loan-types/create/` — `company`, `loan_name`,
  /// `max_loan_calculation_type`, the amount **or** percentage that type uses,
  /// `interest_rate`, `interest_method`, `max_repayment_period_months`,
  /// `repayment_type`, `allow_multiple`, `is_active`, `description`. The code is
  /// generated; sending one is refused.
  Future<LoanTypeDetailModel> createLoanType(Map<String, dynamic> data) async {
    final response = await _apiService.post(
      ApiEndpoints.loanTypeCreate,
      data: data,
      requiresAuth: true,
      backend: backend,
    );
    return LoanTypeDetailModel.fromJson(
      _decode(response, 'Failed to create loan type'),
    );
  }

  /// `PATCH loan-types/{pk}/update/`. Neither the company nor the code can be
  /// changed.
  Future<LoanTypeDetailModel> updateLoanType(
    int pk,
    Map<String, dynamic> data,
  ) async {
    final response = await _apiService.patch(
      ApiEndpoints.loanTypeUpdate(pk.toString()),
      data: data,
      requiresAuth: true,
      backend: backend,
    );
    return LoanTypeDetailModel.fromJson(
      _decode(response, 'Failed to update loan type'),
    );
  }

  /// `DELETE loan-types/{pk}/delete/`. Refused while any loan — settled or
  /// rejected ones included — was raised against the type: deactivate it
  /// instead.
  Future<void> deleteLoanType(int pk) async {
    final response = await _apiService.delete(
      ApiEndpoints.loanTypeDelete(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );
    _decode(response, 'Failed to delete loan type');
  }

  Future<AuditHistoryByIdResponse<SalaryTypeHistoryByIdData>> fetchHistoryById(
    int pk,
  ) async {
    final response = await _apiService.get(
      ApiEndpoints.loanTypeHistoryById(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );
    return AuditHistoryByIdResponse.fromJson(
      json: _decode(response, 'Failed to fetch loan type history'),
      moduleDataParser: SalaryTypeHistoryByIdData.fromJson,
    );
  }
}
