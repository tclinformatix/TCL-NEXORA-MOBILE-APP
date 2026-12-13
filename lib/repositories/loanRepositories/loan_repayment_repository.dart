import '../../models/loan/loan_repayment_models.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';

/// `loan-repayments/` (guarded by the `loan-repayments` feature).
class LoanRepaymentRepository {
  final ApiService _apiService;
  final BackendSource backend;

  LoanRepaymentRepository({
    required ApiService apiService,
    this.backend = BackendSource.hrm,
  }) : _apiService = apiService;

  /// Every repayment of the companies and locations the user may see, newest
  /// first. The endpoint has no paging or filters: it answers a bare list.
  Future<List<LoanRepayment>> fetchAll() async {
    final response = await _apiService.get(
      ApiEndpoints.loanRepaymentsFetchAll,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    final status = response.statusCode;
    if (status == null || status < 200 || status >= 300) {
      throw ApiException(
        statusCode: status,
        message:
            _apiService.extractMessage(decoded) ??
            'Failed to load the loan repayments',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
    return [
      if (decoded is List)
        for (final item in decoded)
          if (item is Map<String, dynamic>) LoanRepayment.fromJson(item),
    ];
  }
}
