import 'package:dio/dio.dart' show CancelToken;

import '../../models/loan/loan_repayment_models.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import '../../utils/json_read.dart';

/// `loan-repayments/` (guarded by the `loan-repayments` feature). Both calls
/// cover the companies and locations the user may see.
class LoanRepaymentRepository {
  final ApiService _apiService;
  final BackendSource backend;

  LoanRepaymentRepository({
    required ApiService apiService,
    this.backend = BackendSource.hrm,
  }) : _apiService = apiService;

  /// One page of repayments, newest first.
  Future<({List<LoanRepayment> items, int count, int totalPages})> fetchPage({
    required int page,
    required int pageSize,
    String search = '',
    CancelToken? cancelToken,
  }) async {
    final json = await _get(ApiEndpoints.loanRepaymentsBrowse, {
      'page': page,
      'page_size': pageSize,
      if (search.isNotEmpty) 'search': search,
    }, cancelToken);
    return (
      items: [
        for (final item in jsonMaps(json['results']))
          LoanRepayment.fromJson(item),
      ],
      count: jsonInt(json['count']),
      totalPages: jsonInt(json['total_pages'], 1),
    );
  }

  /// What the repayments matching [search] add up to.
  Future<double> fetchTotal({String search = ''}) async {
    final json = await _get(ApiEndpoints.loanRepaymentsSummary, {
      if (search.isNotEmpty) 'search': search,
    });
    return jsonDouble(jsonMap(json['repayments'])['amount']);
  }

  Future<Map<String, dynamic>> _get(
    String endpoint,
    Map<String, dynamic> queryParams, [
    CancelToken? cancelToken,
  ]) async {
    final response = await _apiService.get(
      endpoint,
      queryParams: queryParams,
      requiresAuth: true,
      backend: backend,
      cancelToken: cancelToken,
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
    return jsonMap(decoded);
  }
}
