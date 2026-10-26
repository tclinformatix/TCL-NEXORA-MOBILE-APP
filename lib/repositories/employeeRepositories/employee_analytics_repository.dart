import 'dart:convert';

import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';

/// HTTP client for the employee analytics report (`employee-newcomer/count/`,
/// HRM backend): who joined and who left in a period. Guarded by the
/// `employee-list` feature's `analysis` action.
class EmployeeAnalyticsRepository {
  final ApiService _apiService;
  final BackendSource backend;

  EmployeeAnalyticsRepository({
    required ApiService apiService,
    this.backend = BackendSource.hrm,
  }) : _apiService = apiService;

  Future<Map<String, dynamic>> fetchEmployeeNewcomerTerminationCount({
    required String startDate,
    required String endDate,
    int? companyId,
    int? locationId,
    List<String>? statusFilter,
    required bool includeNewcomers,
    required bool includeSeparations,
  }) async {
    final queryParameters = <String, String>{
      'start_date': startDate,
      'end_date': endDate,
      'include_newcomers': includeNewcomers.toString(),
      'include_separations': includeSeparations.toString(),
    };

    if (companyId != null) {
      queryParameters['company_id'] = companyId.toString();
    }
    if (locationId != null) {
      queryParameters['location_id'] = locationId.toString();
    }
    if (statusFilter != null && statusFilter.isNotEmpty) {
      queryParameters['status_filter'] = statusFilter.join(',');
    }

    final endpoint = Uri(
      path: ApiEndpoints.employeeNewcomerTerminationCount,
      queryParameters: queryParameters,
    ).toString();

    final response = await _apiService.get(
      endpoint,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _safeDecode(response.data);
    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) return decoded.cast<String, dynamic>();
      return <String, dynamic>{};
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _extractMessage(decoded) ?? 'Failed to generate report',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  dynamic _safeDecode(dynamic body) {
    if (body == null) return null;
    if (body is List) return body;
    if (body is Map<String, dynamic>) return body;
    if (body is Map) return body.cast<String, dynamic>();
    if (body is String) {
      if (body.isEmpty) return null;
      try {
        return jsonDecode(body);
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  String? _extractMessage(dynamic decoded) {
    if (decoded is Map<String, dynamic>) {
      final error = decoded['error'];
      if (error is String && error.isNotEmpty) return error;
      final message = decoded['message'];
      if (message is String && message.isNotEmpty) return message;
    }
    return null;
  }
}
